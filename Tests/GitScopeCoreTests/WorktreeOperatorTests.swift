import GitScopeCore
import XCTest

final class WorktreeOperatorTests: XCTestCase {
    func testRemoveDirtyWorktreeIsRejectedBeforeGitCommand() async {
        let worktreeOperator = WorktreeOperator(runner: FakeGitCommandRunner(outputs: [:]))
        let worktree = makeWorktree(dirtyCount: 1)

        do {
            try await worktreeOperator.remove(worktree: worktree, repositoryRoot: "/repo")
            XCTFail("Expected dirty worktree removal to be rejected")
        } catch let error as WorktreeOperationError {
            XCTAssertEqual(error, .dirtyWorktree(path: "/repo-wt", dirtyCount: 1))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testRemoveLockedWorktreeIsRejectedBeforeGitCommand() async {
        let worktreeOperator = WorktreeOperator(runner: FakeGitCommandRunner(outputs: [:]))
        let worktree = makeWorktree(isLocked: true, lockReason: "in use")

        do {
            try await worktreeOperator.remove(worktree: worktree, repositoryRoot: "/repo")
            XCTFail("Expected locked worktree removal to be rejected")
        } catch let error as WorktreeOperationError {
            XCTAssertEqual(error, .lockedWorktree(path: "/repo-wt", reason: "in use"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testCreateWorktreeRunsExpectedGitCommand() async throws {
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(
                workingDirectory: "/repo",
                arguments: ["worktree", "add", "--", "/repo-feature", "feature/demo"]
            ): ""
        ])
        let worktreeOperator = WorktreeOperator(runner: runner)

        try await worktreeOperator.create(
            repositoryRoot: "/repo",
            branchName: "feature/demo",
            path: "/repo-feature"
        )
    }

    func testCreateTrackingWorktreeRunsExpectedGitCommand() async throws {
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(
                workingDirectory: "/repo",
                arguments: ["worktree", "add", "--track", "-b", "remote-only", "--", "/repo-remote-only", "origin/remote-only"]
            ): ""
        ])
        let worktreeOperator = WorktreeOperator(runner: runner)

        try await worktreeOperator.createTracking(
            repositoryRoot: "/repo",
            localBranchName: "remote-only",
            remoteRefName: "origin/remote-only",
            path: "/repo-remote-only"
        )
    }

    func testRemoveCleanWorktreeRunsExpectedGitCommand() async throws {
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(
                workingDirectory: "/repo",
                arguments: ["worktree", "remove", "--", "/repo-wt"]
            ): ""
        ])
        let worktreeOperator = WorktreeOperator(runner: runner)
        let worktree = makeWorktree()

        try await worktreeOperator.remove(worktree: worktree, repositoryRoot: "/repo")
    }

    private func makeWorktree(
        dirtyCount: Int = 0,
        isLocked: Bool = false,
        lockReason: String? = nil
    ) -> GitWorktree {
        GitWorktree(
            id: "wt",
            path: "/repo-wt",
            headSHA: "abc",
            branchName: "feature",
            isBare: false,
            isDetached: false,
            isLocked: isLocked,
            lockReason: lockReason,
            dirtyCount: dirtyCount,
            aheadCount: 0,
            behindCount: 0,
            statusSummary: dirtyCount > 0 ? "Dirty \(dirtyCount)" : "Clean"
        )
    }
}
