import GitScopeCore
import XCTest

final class GraphLayoutEngineTests: XCTestCase {
    func testLayoutAttachesRefsAndWorktreeBadgesToCommitRows() {
        let date = Date(timeIntervalSince1970: 1)
        let commits = [
            CommitNode(
                sha: "c3",
                parentSHAs: ["c2", "c1"],
                authorName: "A",
                authorEmail: "a@example.com",
                authoredDate: date,
                subject: "merge",
                refs: [GitRef(name: "main", kind: .localBranch)]
            ),
            CommitNode(
                sha: "c2",
                parentSHAs: ["c1"],
                authorName: "A",
                authorEmail: "a@example.com",
                authoredDate: date,
                subject: "feature",
                refs: [GitRef(name: "feature/demo", kind: .localBranch)]
            ),
            CommitNode(
                sha: "c1",
                parentSHAs: [],
                authorName: "A",
                authorEmail: "a@example.com",
                authoredDate: date,
                subject: "root",
                refs: []
            )
        ]
        let worktree = GitWorktree(
            id: "wt",
            path: "/repo-feature",
            headSHA: "c2",
            branchName: "feature/demo",
            isBare: false,
            isDetached: false,
            isLocked: false,
            lockReason: nil,
            dirtyCount: 2,
            aheadCount: 1,
            behindCount: 0,
            statusSummary: "2 changed"
        )

        let layout = GraphLayoutEngine().layout(commits: commits, worktrees: [worktree])

        XCTAssertEqual(layout.rows.count, 3)
        XCTAssertEqual(layout.rows[1].worktreeBadges.map(\.label), ["WT feature/demo · dirty 2"])
        XCTAssertTrue(layout.edges.contains { $0.fromSHA == "c3" && $0.toSHA == "c2" })
        XCTAssertTrue(layout.edges.contains { $0.fromSHA == "c3" && $0.toSHA == "c1" })
    }

    func testOtherRefsUseNonBranchBadgeKind() {
        let commit = CommitNode(
            sha: "c1",
            parentSHAs: [],
            authorName: "A",
            authorEmail: "a@example.com",
            authoredDate: Date(timeIntervalSince1970: 1),
            subject: "root",
            refs: [GitRef(name: "refs/notes/review", kind: .other)]
        )

        let layout = GraphLayoutEngine().layout(commits: [commit], worktrees: [])

        XCTAssertEqual(layout.rows.first?.refBadges, [
            GraphBadge(label: "refs/notes/review", kind: .otherRef)
        ])
    }
}
