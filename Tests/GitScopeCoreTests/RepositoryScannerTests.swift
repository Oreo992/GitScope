import GitScopeCore
import XCTest

final class RepositoryScannerTests: XCTestCase {
    func testScanCombinesWorktreesStatusesCommitsAndBranchMetadata() async throws {
        let separator = GitParser.fieldSeparator
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["rev-parse", "--show-toplevel"]): "/repo\n",
            GitCommandKey(workingDirectory: "/repo", arguments: ["worktree", "list", "--porcelain"]): """
            worktree /repo
            HEAD abc123
            branch refs/heads/main

            worktree /repo-feature
            HEAD def456
            branch refs/heads/feature/demo

            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.logArguments): """
            abc123\(separator)def456\(separator)Jane\(separator)jane@example.com\(separator)1760000000\(separator)refs/heads/main, refs/remotes/origin/main\(separator)main commit
            def456\(separator)\(separator)Oreo\(separator)oreo@example.com\(separator)1759999900\(separator)refs/heads/feature/demo\(separator)feature commit
            """,
            GitCommandKey(workingDirectory: "/repo", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid abc123
            # branch.head main
            # branch.upstream origin/main
            # branch.ab +0 -0
            """,
            GitCommandKey(workingDirectory: "/repo-feature", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid def456
            # branch.head feature/demo
            # branch.upstream origin/feature/demo
            # branch.ab +2 -1
            ? changed.txt
            """
        ])

        let scanner = RepositoryScanner(runner: runner)
        let snapshot = try await scanner.scan(path: "/repo")

        XCTAssertEqual(snapshot.record.displayName, "repo")
        XCTAssertEqual(snapshot.record.rootPath, "/repo")
        XCTAssertEqual(snapshot.record.defaultBranch, "main")
        XCTAssertNotNil(snapshot.record.lastScannedAt)
        XCTAssertEqual(snapshot.worktrees.count, 2)
        XCTAssertEqual(snapshot.worktrees[1].dirtyCount, 1)
        XCTAssertEqual(snapshot.worktrees[1].aheadCount, 2)
        XCTAssertEqual(snapshot.worktrees[1].behindCount, 1)
        XCTAssertEqual(snapshot.worktrees[1].statusSummary, "1 changed")
        XCTAssertEqual(snapshot.commits.count, 2)

        XCTAssertTrue(snapshot.branches.contains { branch in
            branch.branchName == "feature/demo"
                && branch.headSHA == "def456"
                && branch.hasWorktree
                && branch.worktreePath == "/repo-feature"
                && branch.aheadCount == 2
                && branch.behindCount == 1
                && branch.dirtyCount == 1
                && branch.isLocalOnly
        })
    }

    func testScanUsesMasterAsDefaultWhenMainIsAbsent() async throws {
        let separator = GitParser.fieldSeparator
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["rev-parse", "--show-toplevel"]): "/repo\n",
            GitCommandKey(workingDirectory: "/repo", arguments: ["worktree", "list", "--porcelain"]): """
            worktree /repo
            HEAD abc123
            branch refs/heads/master

            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.logArguments): """
            abc123\(separator)\(separator)Jane\(separator)jane@example.com\(separator)1760000000\(separator)refs/heads/master\(separator)master commit
            """,
            GitCommandKey(workingDirectory: "/repo", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid abc123
            # branch.head master
            # branch.ab +0 -0
            """
        ])

        let scanner = RepositoryScanner(runner: runner)
        let snapshot = try await scanner.scan(path: "/repo")

        XCTAssertEqual(snapshot.record.defaultBranch, "master")
    }
}
