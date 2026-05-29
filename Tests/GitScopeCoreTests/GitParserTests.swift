import GitScopeCore
import XCTest

final class GitParserTests: XCTestCase {
    func testParseWorktreePorcelain() throws {
        let output = """
        worktree /repo
        HEAD abc123
        branch refs/heads/main

        worktree /repo-feature
        HEAD def456
        branch refs/heads/feature/demo
        locked manual lock

        worktree /repo-detached
        HEAD 987abc
        detached

        """

        let worktrees = try GitParser.parseWorktrees(output)

        XCTAssertEqual(worktrees.count, 3)
        XCTAssertEqual(worktrees[0].path, "/repo")
        XCTAssertEqual(worktrees[0].branchName, "main")
        XCTAssertFalse(worktrees[0].isDetached)
        XCTAssertEqual(worktrees[1].branchName, "feature/demo")
        XCTAssertTrue(worktrees[1].isLocked)
        XCTAssertEqual(worktrees[1].lockReason, "manual lock")
        XCTAssertTrue(worktrees[2].isDetached)
        XCTAssertNil(worktrees[2].branchName)
    }

    func testParseStatusPorcelainV2BranchAndDirtyCount() throws {
        let output = """
        # branch.oid abc123
        # branch.head feature/demo
        # branch.upstream origin/feature/demo
        # branch.ab +2 -1
        1 .M N... 100644 100644 100644 aaa bbb file.swift
        ? new-file.txt
        ! ignored.log
        """

        let status = try GitParser.parseStatus(output)

        XCTAssertEqual(status.branchName, "feature/demo")
        XCTAssertEqual(status.upstream, "origin/feature/demo")
        XCTAssertEqual(status.aheadCount, 2)
        XCTAssertEqual(status.behindCount, 1)
        XCTAssertEqual(status.dirtyCount, 2)
    }

    func testParseStableLogRows() throws {
        let separator = GitParser.fieldSeparator
        let output = """
        abc123\(separator)def456 ghi789\(separator)Jane\(separator)jane@example.com\(separator)1760000000\(separator)refs/heads/main, refs/remotes/origin/main\(separator)Merge branch feature
        def456\(separator)\(separator)Oreo\(separator)oreo@example.com\(separator)1759999900\(separator)refs/heads/feature/demo\(separator)feat: demo
        """

        let commits = try GitParser.parseCommits(output)

        XCTAssertEqual(commits.count, 2)
        XCTAssertEqual(commits[0].sha, "abc123")
        XCTAssertEqual(commits[0].parentSHAs, ["def456", "ghi789"])
        XCTAssertEqual(commits[0].authorName, "Jane")
        XCTAssertEqual(commits[0].authorEmail, "jane@example.com")
        XCTAssertEqual(commits[0].authoredDate.timeIntervalSince1970, 1_760_000_000)
        XCTAssertEqual(commits[0].refs.map(\.name), ["main", "origin/main"])
        XCTAssertEqual(commits[0].refs.map(\.kind), [.localBranch, .remoteBranch])
        XCTAssertEqual(commits[0].subject, "Merge branch feature")
        XCTAssertEqual(commits[1].refs.first?.kind, .localBranch)
    }

    func testParseRefsHandlesHeadArrowDecoration() {
        let refs = GitParser.parseRefs("HEAD -> refs/heads/main, refs/remotes/origin/main")

        XCTAssertEqual(refs.map(\.name), ["HEAD", "main", "origin/main"])
        XCTAssertEqual(refs.map(\.kind), [.head, .localBranch, .remoteBranch])
    }

    func testParseRefsHandlesTagPrefixDecoration() {
        let refs = GitParser.parseRefs("tag: refs/tags/v1")

        XCTAssertEqual(refs, [
            GitRef(name: "v1", kind: .tag)
        ])
    }

    func testParseRefsHandlesShortDecorations() {
        let refs = GitParser.parseRefs("HEAD -> main, tag: v1, origin/main, feature/demo")

        XCTAssertEqual(refs.map(\.name), ["HEAD", "main", "v1", "origin/main", "feature/demo"])
        XCTAssertEqual(refs.map(\.kind), [.head, .localBranch, .tag, .remoteBranch, .localBranch])
    }

    func testParseRefsTreatsUnknownFullRefsAsOther() {
        let refs = GitParser.parseRefs("refs/stash, refs/pull/1/head")

        XCTAssertEqual(refs.map(\.name), ["refs/stash", "refs/pull/1/head"])
        XCTAssertEqual(refs.map(\.kind), [.other, .other])
    }

    func testNormalizeRefOnlyStripsKnownPrefixesAtStart() {
        XCTAssertEqual(GitParser.normalizeRef("refs/heads/feature/demo"), "feature/demo")
        XCTAssertEqual(GitParser.normalizeRef("nested/refs/heads/main"), "nested/refs/heads/main")
    }

    func testParseCommitsThrowsForInvalidTimestamp() {
        let separator = GitParser.fieldSeparator
        let row = "abc123\(separator)\(separator)Jane\(separator)jane@example.com\(separator)not-a-timestamp\(separator)refs/heads/main\(separator)bad timestamp"

        XCTAssertThrowsError(try GitParser.parseCommits(row)) { error in
            XCTAssertEqual(error as? GitParseError, .malformedCommit(row))
        }
    }

    func testParseCommitsThrowsForNonFiniteTimestamp() {
        let separator = GitParser.fieldSeparator
        let row = "abc123\(separator)\(separator)Jane\(separator)jane@example.com\(separator)nan\(separator)refs/heads/main\(separator)bad timestamp"

        XCTAssertThrowsError(try GitParser.parseCommits(row)) { error in
            XCTAssertEqual(error as? GitParseError, .malformedCommit(row))
        }
    }

    func testParseWorktreesThrowsForMissingHead() {
        let block = """
        worktree /repo
        branch refs/heads/main
        """

        XCTAssertThrowsError(try GitParser.parseWorktrees(block)) { error in
            XCTAssertEqual(error as? GitParseError, .malformedWorktree(block))
        }
    }
}
