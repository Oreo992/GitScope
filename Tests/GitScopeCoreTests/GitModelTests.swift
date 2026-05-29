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
            statusSummary: "3 changed"
        )

        XCTAssertEqual(worktree.badgeLabel, "WT feature/demo · dirty 3 · locked · detached")
        XCTAssertTrue(worktree.needsAttention)
    }
}
