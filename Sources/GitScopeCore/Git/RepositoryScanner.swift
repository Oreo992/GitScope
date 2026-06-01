import Foundation

public struct RepositoryScanner: Sendable {
    public static let logArguments = [
        "log",
        "--all",
        "--date-order",
        "--parents",
        "--decorate=full",
        "--format=%H%x1f%P%x1f%an%x1f%ae%x1f%at%x1f%D%x1f%s"
    ]
    public static let branchArguments = [
        "branch",
        "--format=%(refname)%00%(objectname)%00%(upstream)%00%(HEAD)"
    ]
    public static func aheadBehindArguments(localRef: String, upstreamRef: String) -> [String] {
        ["rev-list", "--left-right", "--count", "\(localRef)...\(upstreamRef)"]
    }

    private let runner: GitCommandRunning

    public init(runner: GitCommandRunning) {
        self.runner = runner
    }

    public func scan(path: String) async throws -> RepositorySnapshot {
        let root = try await runner
            .runGit(arguments: ["rev-parse", "--show-toplevel"], workingDirectory: path)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var record = RepositoryRecord(
            displayName: URL(fileURLWithPath: root).lastPathComponent,
            rootPath: root,
            lastScannedAt: Date()
        )

        var worktrees = try GitParser.parseWorktrees(
            try await runner.runGit(
                arguments: ["worktree", "list", "--porcelain"],
                workingDirectory: root
            )
        )

        for index in worktrees.indices {
            if worktrees[index].isPrunable {
                worktrees[index].statusSummary = "路径失效"
                continue
            }

            do {
                let status = try GitParser.parseStatus(
                    try await runner.runGit(
                        arguments: ["status", "--porcelain=v2", "--branch"],
                        workingDirectory: worktrees[index].path
                    )
                )
                worktrees[index].dirtyCount = status.dirtyCount
                worktrees[index].aheadCount = status.aheadCount
                worktrees[index].behindCount = status.behindCount
                worktrees[index].statusSummary = status.dirtyCount == 0 ? "干净" : "\(status.dirtyCount) 项变更"
            } catch let error as GitCommandError where error.exitCode == 66 {
                worktrees[index].isPrunable = true
                worktrees[index].statusSummary = "路径失效"
            }
        }

        let commits = try GitParser.parseCommits(
            try await runner.runGit(arguments: Self.logArguments, workingDirectory: root)
        )
        let branchRows = try parseBranchRows(
            try await runner.runGit(arguments: Self.branchArguments, workingDirectory: root)
        )
        let aheadBehindByBranch = await readAheadBehind(branchRows: branchRows, workingDirectory: root)

        let branches = buildBranchStatuses(
            branchRows: branchRows,
            worktrees: worktrees,
            commits: commits,
            aheadBehindByBranch: aheadBehindByBranch
        )
        record.defaultBranch = branches.first(where: { $0.branchName == "main" })?.branchName
            ?? branches.first(where: { $0.branchName == "master" })?.branchName

        return RepositorySnapshot(
            record: record,
            worktrees: worktrees,
            commits: commits,
            branches: branches
        )
    }

    private func readAheadBehind(
        branchRows: [BranchRow],
        workingDirectory: String
    ) async -> [String: AheadBehind] {
        var counts: [String: AheadBehind] = [:]

        for row in branchRows {
            guard let upstreamRef = row.upstreamRef else { continue }
            let arguments = Self.aheadBehindArguments(localRef: row.localRef, upstreamRef: upstreamRef)
            guard let output = try? await runner.runGit(arguments: arguments, workingDirectory: workingDirectory),
                  let aheadBehind = parseAheadBehind(output)
            else {
                continue
            }

            counts[row.branchName] = aheadBehind
        }

        return counts
    }

    private func buildBranchStatuses(
        branchRows: [BranchRow],
        worktrees: [GitWorktree],
        commits: [CommitNode],
        aheadBehindByBranch: [String: AheadBehind]
    ) -> [BranchStatus] {
        let worktreeByBranch = Dictionary(uniqueKeysWithValues: worktrees.compactMap { worktree -> (String, GitWorktree)? in
            guard let branchName = worktree.branchName else { return nil }
            return (branchName, worktree)
        })
        let localBranchNames = Set(branchRows.map(\.branchName))

        var statuses = branchRows
            .map { row -> BranchStatus in
                let worktree = worktreeByBranch[row.branchName]
                let aheadBehind = aheadBehindByBranch[row.branchName]

                return BranchStatus(
                    branchName: row.branchName,
                    localRef: row.localRef,
                    upstreamRef: row.upstreamRef,
                    headSHA: row.headSHA,
                    aheadCount: aheadBehind?.aheadCount ?? worktree?.aheadCount ?? 0,
                    behindCount: aheadBehind?.behindCount ?? worktree?.behindCount ?? 0,
                    hasWorktree: worktree != nil,
                    worktreePath: worktree?.path,
                    dirtyCount: worktree?.dirtyCount ?? 0,
                    isCurrent: row.isCurrent,
                    isRemoteOnly: false,
                    isLocalOnly: row.upstreamRef == nil
                )
            }

        for commit in commits {
            for remoteRef in commit.refs where remoteRef.kind == .remoteBranch {
                guard shouldIncludeRemoteOnlyBranch(remoteRef.name, localBranchNames: localBranchNames),
                      !statuses.contains(where: { $0.branchName == remoteRef.name })
                else {
                    continue
                }

                statuses.append(
                    BranchStatus(
                        branchName: remoteRef.name,
                        localRef: nil,
                        upstreamRef: remoteRef.name,
                        headSHA: commit.sha,
                        aheadCount: 0,
                        behindCount: 0,
                        hasWorktree: false,
                        worktreePath: nil,
                        dirtyCount: 0,
                        isCurrent: false,
                        isRemoteOnly: true,
                        isLocalOnly: false
                    )
                )
            }
        }

        return statuses.sorted {
            $0.branchName.localizedStandardCompare($1.branchName) == .orderedAscending
        }
    }

    private func parseBranchRows(_ output: String) throws -> [BranchRow] {
        try output
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
            .map { row in
                let fields = row.components(separatedBy: "\0")
                guard fields.count == 4 else {
                    throw RepositoryScannerError.malformedBranch(row)
                }

                let localRef = fields[0]
                return BranchRow(
                    branchName: GitParser.normalizeRef(localRef),
                    localRef: localRef,
                    headSHA: fields[1],
                    upstreamRef: fields[2].isEmpty ? nil : fields[2],
                    isCurrent: fields[3] == "*"
                )
            }
    }

    private func parseAheadBehind(_ output: String) -> AheadBehind? {
        let fields = output
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0 == "\t" || $0 == " " })

        guard fields.count == 2,
              let aheadCount = Int(fields[0]),
              let behindCount = Int(fields[1])
        else {
            return nil
        }

        return AheadBehind(aheadCount: aheadCount, behindCount: behindCount)
    }

    private func shouldIncludeRemoteOnlyBranch(_ remoteName: String, localBranchNames: Set<String>) -> Bool {
        guard !remoteName.contains(" -> "), !remoteName.hasSuffix("/HEAD") else { return false }

        let components = remoteName.split(separator: "/", maxSplits: 1).map(String.init)
        guard components.count == 2 else {
            return !localBranchNames.contains(remoteName)
        }

        return !localBranchNames.contains(components[1])
    }
}

private struct BranchRow: Sendable {
    var branchName: String
    var localRef: String
    var headSHA: String
    var upstreamRef: String?
    var isCurrent: Bool
}

private struct AheadBehind: Sendable {
    var aheadCount: Int
    var behindCount: Int
}

private enum RepositoryScannerError: Error, CustomStringConvertible, Equatable, Sendable {
    case malformedBranch(String)

    var description: String {
        switch self {
        case .malformedBranch(let row):
            return "Malformed branch row: \(row)"
        }
    }
}
