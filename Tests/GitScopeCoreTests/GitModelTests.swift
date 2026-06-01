import GitScopeCore
import XCTest

final class GitModelTests: XCTestCase {
    func testWorktreeBadgeStateDistinguishesDirtyLockedAndDetached() {
        let worktree = GitWorktree(
            id: "wt-1",
            path: "/repo-wt",
            headSHA: "abc123",
            branchName: "feature/demo",
            isBare: false,
            isDetached: true,
            isLocked: true,
            lockReason: "manual lock",
            dirtyCount: 3,
            aheadCount: 2,
            behindCount: 1,
            statusSummary: "3 项变更"
        )

        XCTAssertEqual(worktree.badgeLabel, "工作树 feature/demo · 变更 3 · 锁定 · 游离")
        XCTAssertTrue(worktree.needsAttention)
    }
}
