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

        let branches = buildBranchStatuses(commits: commits, worktrees: worktrees)
        record.defaultBranch = branches.first(where: { $0.branchName == "main" })?.branchName
            ?? branches.first(where: { $0.branchName == "master" })?.branchName

        return RepositorySnapshot(
            record: record,
            worktrees: worktrees,
            commits: commits,
            branches: branches
        )
    }

    private func buildBranchStatuses(commits: [CommitNode], worktrees: [GitWorktree]) -> [BranchStatus] {
        let worktreeByBranch = Dictionary(uniqueKeysWithValues: worktrees.compactMap { worktree -> (String, GitWorktree)? in
            guard let branchName = worktree.branchName else { return nil }
            return (branchName, worktree)
        })

        let localRefs = commits.flatMap { commit in
            commit.refs.compactMap { ref -> (branchName: String, commit: CommitNode)? in
                guard ref.kind == .localBranch else { return nil }
                return (ref.name, commit)
            }
        }

        return localRefs
            .map { branchName, commit in
                let worktree = worktreeByBranch[branchName]
                let upstream = commit.refs.first(where: { $0.kind == .remoteBranch })?.name

                return BranchStatus(
                    branchName: branchName,
                    localRef: "refs/heads/\(branchName)",
                    upstreamRef: upstream,
                    headSHA: commit.sha,
                    aheadCount: worktree?.aheadCount ?? 0,
                    behindCount: worktree?.behindCount ?? 0,
                    hasWorktree: worktree != nil,
                    worktreePath: worktree?.path,
                    dirtyCount: worktree?.dirtyCount ?? 0,
                    isCurrent: commit.refs.contains { $0.kind == .head },
                    isRemoteOnly: false,
                    isLocalOnly: upstream == nil
                )
            }
            .sorted {
                $0.branchName.localizedStandardCompare($1.branchName) == .orderedAscending
            }
    }
}
