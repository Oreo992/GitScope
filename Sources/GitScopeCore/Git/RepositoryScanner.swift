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
        "--format=%(refname)%x1f%(objectname)%x1f%(upstream)%x1f%(HEAD)"
    ]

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
            let status = try GitParser.parseStatus(
                try await runner.runGit(
                    arguments: ["status", "--porcelain=v2", "--branch"],
                    workingDirectory: worktrees[index].path
                )
            )
            worktrees[index].dirtyCount = status.dirtyCount
            worktrees[index].aheadCount = status.aheadCount
            worktrees[index].behindCount = status.behindCount
            worktrees[index].statusSummary = status.dirtyCount == 0 ? "Clean" : "\(status.dirtyCount) changed"
        }

        let commits = try GitParser.parseCommits(
            try await runner.runGit(arguments: Self.logArguments, workingDirectory: root)
        )
        let branchRows = try parseBranchRows(
            try await runner.runGit(arguments: Self.branchArguments, workingDirectory: root)
        )

        let branches = buildBranchStatuses(branchRows: branchRows, worktrees: worktrees)
        record.defaultBranch = branches.first(where: { $0.branchName == "main" })?.branchName
            ?? branches.first(where: { $0.branchName == "master" })?.branchName

        return RepositorySnapshot(
            record: record,
            worktrees: worktrees,
            commits: commits,
            branches: branches
        )
    }

    private func buildBranchStatuses(branchRows: [BranchRow], worktrees: [GitWorktree]) -> [BranchStatus] {
        let worktreeByBranch = Dictionary(uniqueKeysWithValues: worktrees.compactMap { worktree -> (String, GitWorktree)? in
            guard let branchName = worktree.branchName else { return nil }
            return (branchName, worktree)
        })

        return branchRows
            .map { row in
                let worktree = worktreeByBranch[row.branchName]

                return BranchStatus(
                    branchName: row.branchName,
                    localRef: row.localRef,
                    upstreamRef: row.upstreamRef,
                    headSHA: row.headSHA,
                    aheadCount: worktree?.aheadCount ?? 0,
                    behindCount: worktree?.behindCount ?? 0,
                    hasWorktree: worktree != nil,
                    worktreePath: worktree?.path,
                    dirtyCount: worktree?.dirtyCount ?? 0,
                    isCurrent: row.isCurrent,
                    isRemoteOnly: false,
                    isLocalOnly: row.upstreamRef == nil
                )
            }
            .sorted {
                $0.branchName.localizedStandardCompare($1.branchName) == .orderedAscending
            }
    }

    private func parseBranchRows(_ output: String) throws -> [BranchRow] {
        try output
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
            .map { row in
                let fields = row.components(separatedBy: GitParser.fieldSeparator)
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
}

private struct BranchRow: Sendable {
    var branchName: String
    var localRef: String
    var headSHA: String
    var upstreamRef: String?
    var isCurrent: Bool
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
