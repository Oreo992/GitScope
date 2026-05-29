import GitScopeCore
import XCTest

final class GraphLayoutEngineTests: XCTestCase {
    func testLayoutAttachesRefsAndWorktreeBadgesToCommitRows() {
        let commits = mergeForkCommits()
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

    func testLayoutAssignsExpectedLanesAndEdgeCoordinatesForMergeFork() {
        let layout = GraphLayoutEngine().layout(commits: mergeForkCommits(), worktrees: [])

        XCTAssertEqual(layout.rows.map { "\($0.commit.sha):\($0.lane)" }, [
            "c3:0",
            "c2:0",
            "c1:1"
        ])
        XCTAssertEqual(layout.edges, [
            GraphEdge(fromSHA: "c3", toSHA: "c2", fromLane: 0, toLane: 0),
            GraphEdge(fromSHA: "c3", toSHA: "c1", fromLane: 0, toLane: 1),
            GraphEdge(fromSHA: "c2", toSHA: "c1", fromLane: 0, toLane: 1)
        ])
    }

    func testLayoutOutputIsDeterministicForSameInputs() {
        let worktrees = [
            worktree(
                id: "wt-1",
                path: "/repo-feature",
                headSHA: "c2",
                branchName: "feature/demo",
                dirtyCount: 1
            )
        ]
        let engine = GraphLayoutEngine()

        let first = engine.layout(commits: mergeForkCommits(), worktrees: worktrees)
        let second = engine.layout(commits: mergeForkCommits(), worktrees: worktrees)

        XCTAssertEqual(first, second)
    }

    func testWorktreeBadgeKindPriorityIsLockedDetachedDirtyThenClean() {
        let commits = [
            commit(sha: "c1", parentSHAs: [])
        ]
        let worktrees = [
            worktree(
                id: "locked",
                path: "/repo-locked",
                headSHA: "c1",
                branchName: "feature/locked",
                isDetached: true,
                isLocked: true,
                dirtyCount: 3
            ),
            worktree(
                id: "detached",
                path: "/repo-detached",
                headSHA: "c1",
                branchName: nil,
                isDetached: true,
                dirtyCount: 2
            ),
            worktree(
                id: "dirty",
                path: "/repo-dirty",
                headSHA: "c1",
                branchName: "feature/dirty",
                dirtyCount: 1
            ),
            worktree(
                id: "clean",
                path: "/repo-clean",
                headSHA: "c1",
                branchName: "feature/clean"
            )
        ]

        let layout = GraphLayoutEngine().layout(commits: commits, worktrees: worktrees)

        XCTAssertEqual(layout.rows.first?.worktreeBadges.map(\.kind), [
            .lockedWorktree,
            .detachedWorktree,
            .dirtyWorktree,
            .worktree
        ])
    }

    func testMultipleWorktreesOnOneCommitProduceUniqueBadgeIDs() {
        let commits = [
            commit(sha: "abc1234", parentSHAs: [])
        ]
        let worktrees = [
            worktree(id: "wt-1", path: "/repo-one", headSHA: "abc1234", branchName: nil, isDetached: true),
            worktree(id: "wt-2", path: "/repo-two", headSHA: "abc1234", branchName: nil, isDetached: true)
        ]

        let layout = GraphLayoutEngine().layout(commits: commits, worktrees: worktrees)
        let badgeIDs = layout.rows.first?.worktreeBadges.map(\.id) ?? []

        XCTAssertEqual(badgeIDs.count, 2)
        XCTAssertEqual(Set(badgeIDs).count, 2)
        XCTAssertTrue(badgeIDs[0].contains("wt-1"))
        XCTAssertTrue(badgeIDs[0].contains("/repo-one"))
        XCTAssertTrue(badgeIDs[1].contains("wt-2"))
        XCTAssertTrue(badgeIDs[1].contains("/repo-two"))
    }

    func testWorktreeBadgeIDRemainsStableWhenStatusChanges() {
        let commits = [
            commit(sha: "abc1234", parentSHAs: [])
        ]
        let cleanWorktree = worktree(
            id: "wt-1",
            path: "/repo-one",
            headSHA: "abc1234",
            branchName: "feature/demo"
        )
        let lockedDetachedDirtyWorktree = worktree(
            id: "wt-1",
            path: "/repo-one",
            headSHA: "abc1234",
            branchName: "feature/demo",
            isDetached: true,
            isLocked: true,
            dirtyCount: 4
        )

        let cleanBadge = GraphLayoutEngine()
            .layout(commits: commits, worktrees: [cleanWorktree])
            .rows
            .first?
            .worktreeBadges
            .first
        let changedBadge = GraphLayoutEngine()
            .layout(commits: commits, worktrees: [lockedDetachedDirtyWorktree])
            .rows
            .first?
            .worktreeBadges
            .first

        XCTAssertNotEqual(cleanBadge?.label, changedBadge?.label)
        XCTAssertNotEqual(cleanBadge?.kind, changedBadge?.kind)
        XCTAssertEqual(cleanBadge?.id, changedBadge?.id)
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

    private func mergeForkCommits() -> [CommitNode] {
        let date = Date(timeIntervalSince1970: 1)
        return [
            commit(
                sha: "c3",
                parentSHAs: ["c2", "c1"],
                authoredDate: date,
                subject: "merge",
                refs: [GitRef(name: "main", kind: .localBranch)]
            ),
            commit(
                sha: "c2",
                parentSHAs: ["c1"],
                authoredDate: date,
                subject: "feature",
                refs: [GitRef(name: "feature/demo", kind: .localBranch)]
            ),
            commit(sha: "c1", parentSHAs: [], authoredDate: date, subject: "root")
        ]
    }

    private func commit(
        sha: String,
        parentSHAs: [String],
        authoredDate: Date = Date(timeIntervalSince1970: 1),
        subject: String = "commit",
        refs: [GitRef] = []
    ) -> CommitNode {
        CommitNode(
            sha: sha,
            parentSHAs: parentSHAs,
            authorName: "A",
            authorEmail: "a@example.com",
            authoredDate: authoredDate,
            subject: subject,
            refs: refs
        )
    }

    private func worktree(
        id: String,
        path: String,
        headSHA: String,
        branchName: String?,
        isDetached: Bool = false,
        isLocked: Bool = false,
        dirtyCount: Int = 0
    ) -> GitWorktree {
        GitWorktree(
            id: id,
            path: path,
            headSHA: headSHA,
            branchName: branchName,
            isBare: false,
            isDetached: isDetached,
            isLocked: isLocked,
            lockReason: nil,
            dirtyCount: dirtyCount,
            aheadCount: 0,
            behindCount: 0,
            statusSummary: dirtyCount == 0 ? "Clean" : "\(dirtyCount) changed"
        )
    }
}
