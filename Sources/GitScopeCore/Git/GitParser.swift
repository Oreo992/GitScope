import Foundation

public struct GitStatusSummary: Equatable, Sendable {
    public var branchName: String?
    public var upstream: String?
    public var aheadCount: Int
    public var behindCount: Int
    public var dirtyCount: Int

    public init(
        branchName: String?,
        upstream: String?,
        aheadCount: Int,
        behindCount: Int,
        dirtyCount: Int
    ) {
        self.branchName = branchName
        self.upstream = upstream
        self.aheadCount = aheadCount
        self.behindCount = behindCount
        self.dirtyCount = dirtyCount
    }
}

public enum GitParseError: Error, CustomStringConvertible, Equatable, Sendable {
    case malformedWorktree(String)
    case malformedCommit(String)

    public var description: String {
        switch self {
        case .malformedWorktree(let text):
            return "Malformed worktree block: \(text)"
        case .malformedCommit(let text):
            return "Malformed commit row: \(text)"
        }
    }
}

public enum GitParser {
    public static let fieldSeparator = "\u{1f}"

    public static func parseWorktrees(_ output: String) throws -> [GitWorktree] {
        try output
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { block in
                let lines = block
                    .split(separator: "\n", omittingEmptySubsequences: true)
                    .map(String.init)

                guard let pathLine = lines.first(where: { $0.hasPrefix("worktree ") }) else {
                    throw GitParseError.malformedWorktree(block)
                }

                guard let headLine = lines.first(where: { $0.hasPrefix("HEAD ") }) else {
                    throw GitParseError.malformedWorktree(block)
                }

                let path = String(pathLine.dropFirst("worktree ".count))
                let headSHA = String(headLine.dropFirst("HEAD ".count))
                let branchName = lines
                    .first(where: { $0.hasPrefix("branch ") })
                    .map { normalizeRef(String($0.dropFirst("branch ".count))) }
                let isBare = lines.contains("bare")
                let isDetached = lines.contains("detached") || branchName == nil
                let lockedLine = lines.first(where: { $0 == "locked" || $0.hasPrefix("locked ") })
                let prunableLine = lines.first(where: { $0 == "prunable" || $0.hasPrefix("prunable ") })
                let lockReason = lockedLine.flatMap { line -> String? in
                    guard line.hasPrefix("locked ") else { return nil }
                    return String(line.dropFirst("locked ".count))
                }

                return GitWorktree(
                    id: path,
                    path: path,
                    headSHA: headSHA,
                    branchName: branchName,
                    isBare: isBare,
                    isDetached: isDetached,
                    isLocked: lockedLine != nil,
                    isPrunable: prunableLine != nil,
                    lockReason: lockReason,
                    dirtyCount: 0,
                    aheadCount: 0,
                    behindCount: 0,
                    statusSummary: prunableLine == nil ? "未扫描" : "路径失效"
                )
            }
    }

    public static func parseStatus(_ output: String) throws -> GitStatusSummary {
        var branchName: String?
        var upstream: String?
        var aheadCount = 0
        var behindCount = 0
        var dirtyCount = 0

        for line in output.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            if line.hasPrefix("# branch.head ") {
                let value = String(line.dropFirst("# branch.head ".count))
                branchName = value == "(detached)" ? nil : value
            } else if line.hasPrefix("# branch.upstream ") {
                upstream = String(line.dropFirst("# branch.upstream ".count))
            } else if line.hasPrefix("# branch.ab ") {
                let parts = line.dropFirst("# branch.ab ".count).split(separator: " ")
                for part in parts {
                    if part.hasPrefix("+") {
                        aheadCount = Int(part.dropFirst()) ?? 0
                    } else if part.hasPrefix("-") {
                        behindCount = Int(part.dropFirst()) ?? 0
                    }
                }
            } else if isDirtyStatusLine(line) {
                dirtyCount += 1
            }
        }

        return GitStatusSummary(
            branchName: branchName,
            upstream: upstream,
            aheadCount: aheadCount,
            behindCount: behindCount,
            dirtyCount: dirtyCount
        )
    }

    public static func parseCommits(_ output: String) throws -> [CommitNode] {
        try output
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
            .map { row in
                let fields = row.components(separatedBy: fieldSeparator)
                guard fields.count == 7 else {
                    throw GitParseError.malformedCommit(row)
                }
                guard let authoredTimestamp = TimeInterval(fields[4]), authoredTimestamp.isFinite else {
                    throw GitParseError.malformedCommit(row)
                }

                return CommitNode(
                    sha: fields[0],
                    parentSHAs: fields[1].split(separator: " ").map(String.init),
                    authorName: fields[2],
                    authorEmail: fields[3],
                    authoredDate: Date(timeIntervalSince1970: authoredTimestamp),
                    subject: fields[6],
                    refs: parseRefs(fields[5])
                )
            }
    }

    public static func parseRefs(_ text: String) -> [GitRef] {
        text
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .flatMap { raw -> [GitRef] in
                if raw.hasPrefix("HEAD -> ") {
                    let target = String(raw.dropFirst("HEAD -> ".count))
                    return [GitRef(name: "HEAD", kind: .head)] + parseDecoration(target)
                }
                return parseDecoration(raw)
            }
    }

    public static func normalizeRef(_ ref: String) -> String {
        for prefix in ["refs/heads/", "refs/remotes/", "refs/tags/"] {
            if ref.hasPrefix(prefix) {
                return String(ref.dropFirst(prefix.count))
            }
        }
        return ref
    }

    private static func isDirtyStatusLine(_ line: String) -> Bool {
        line.hasPrefix("1 ")
            || line.hasPrefix("2 ")
            || line.hasPrefix("u ")
            || line.hasPrefix("? ")
    }

    private static func parseDecoration(_ raw: String) -> [GitRef] {
        if raw == "HEAD" {
            return [GitRef(name: "HEAD", kind: .head)]
        }

        if raw.hasPrefix("tag: ") {
            let tag = String(raw.dropFirst("tag: ".count))
            return [GitRef(name: normalizeRef(tag), kind: .tag)]
        }

        if raw.hasPrefix("refs/heads/") {
            return [GitRef(name: normalizeRef(raw), kind: .localBranch)]
        }

        if raw.hasPrefix("refs/remotes/") {
            return [GitRef(name: normalizeRef(raw), kind: .remoteBranch)]
        }

        if raw.hasPrefix("refs/tags/") {
            return [GitRef(name: normalizeRef(raw), kind: .tag)]
        }

        if raw.hasPrefix("refs/") {
            return [GitRef(name: normalizeRef(raw), kind: .other)]
        }

        if raw.hasPrefix("origin/") {
            return [GitRef(name: raw, kind: .remoteBranch)]
        }

        return [GitRef(name: raw, kind: .localBranch)]
    }
}
