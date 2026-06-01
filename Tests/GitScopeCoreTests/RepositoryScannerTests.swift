import GitScopeCore
import XCTest

final class RepositoryScannerTests: XCTestCase {
    func testScanCombinesWorktreesStatusesCommitsAndBranchMetadata() async throws {
        let separator = GitParser.fieldSeparator
        let branchSeparator = "\0"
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
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.branchArguments): """
            refs/heads/main\(branchSeparator)abc123\(branchSeparator)refs/remotes/origin/main\(branchSeparator)*
            refs/heads/feature/demo\(branchSeparator)def456\(branchSeparator)\(branchSeparator)
            """,
            GitCommandKey(
                workingDirectory: "/repo",
                arguments: RepositoryScanner.aheadBehindArguments(
                    localRef: "refs/heads/main",
                    upstreamRef: "refs/remotes/origin/main"
                )
            ): "0\t0\n",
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
        XCTAssertEqual(snapshot.worktrees[1].statusSummary, "1 项变更")
        XCTAssertEqual(snapshot.commits.count, 2)

        XCTAssertTrue(snapshot.branches.contains { branch in
            branch.branchName == "feature/demo"
                && branch.headSHA == "def456"
                && branch.hasWorktree
                && branch.worktreePath == "/repo-feature"
                && branch.aheadCount == 2
                && branch.behindCount == 1
                && branch.dirtyCount == 1
                && branch.upstreamRef == nil
                && !branch.isCurrent
                && branch.isLocalOnly
        })
    }

    func testScanKeepsPrunableWorktreesWithoutFailingRepositoryScan() async throws {
        let separator = GitParser.fieldSeparator
        let branchSeparator = "\0"
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["rev-parse", "--show-toplevel"]): "/repo\n",
            GitCommandKey(workingDirectory: "/repo", arguments: ["worktree", "list", "--porcelain"]): """
            worktree /repo
            HEAD abc123
            branch refs/heads/main

            worktree /missing-worktree
            HEAD def456
            branch refs/heads/feature/stale
            prunable gitdir file points to non-existent location

            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.logArguments): """
            abc123\(separator)def456\(separator)Jane\(separator)jane@example.com\(separator)1760000000\(separator)refs/heads/main\(separator)main commit
            def456\(separator)\(separator)Oreo\(separator)oreo@example.com\(separator)1759999900\(separator)refs/heads/feature/stale\(separator)stale branch commit
            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.branchArguments): """
            refs/heads/main\(branchSeparator)abc123\(branchSeparator)\(branchSeparator)*
            refs/heads/feature/stale\(branchSeparator)def456\(branchSeparator)\(branchSeparator)
            """,
            GitCommandKey(workingDirectory: "/repo", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid abc123
            # branch.head main
            # branch.ab +0 -0
            """
        ])

        let scanner = RepositoryScanner(runner: runner)
        let snapshot = try await scanner.scan(path: "/repo")

        XCTAssertEqual(snapshot.worktrees.count, 2)
        let staleWorktree = try XCTUnwrap(snapshot.worktrees.first { $0.path == "/missing-worktree" })
        XCTAssertTrue(staleWorktree.isPrunable)
        XCTAssertEqual(staleWorktree.statusSummary, "路径失效")

        let staleBranch = try XCTUnwrap(snapshot.branches.first { $0.branchName == "feature/stale" })
        XCTAssertTrue(staleBranch.hasWorktree)
        XCTAssertEqual(staleBranch.worktreePath, "/missing-worktree")
    }

    func testScanUsesMasterAsDefaultWhenMainIsAbsent() async throws {
        let separator = GitParser.fieldSeparator
        let branchSeparator = "\0"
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
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.branchArguments): """
            refs/heads/master\(branchSeparator)abc123\(branchSeparator)\(branchSeparator)*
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

    func testScanUsesBranchRowsForUpstreamAndCurrentWhenLocalBranchesShareCommit() async throws {
        let separator = GitParser.fieldSeparator
        let branchSeparator = "\0"
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["rev-parse", "--show-toplevel"]): "/repo\n",
            GitCommandKey(workingDirectory: "/repo", arguments: ["worktree", "list", "--porcelain"]): """
            worktree /repo
            HEAD abc123
            branch refs/heads/main

            worktree /repo-feature
            HEAD abc123
            branch refs/heads/feature/demo

            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.logArguments): """
            abc123\(separator)\(separator)Jane\(separator)jane@example.com\(separator)1760000000\(separator)HEAD -> refs/heads/main, refs/heads/main, refs/heads/feature/demo, refs/remotes/origin/main, refs/remotes/origin/feature/demo\(separator)shared commit
            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.branchArguments): """
            refs/heads/main\(branchSeparator)abc123\(branchSeparator)refs/remotes/origin/main\(branchSeparator)*
            refs/heads/feature/demo\(branchSeparator)abc123\(branchSeparator)refs/remotes/origin/feature/demo\(branchSeparator)
            """,
            GitCommandKey(
                workingDirectory: "/repo",
                arguments: RepositoryScanner.aheadBehindArguments(
                    localRef: "refs/heads/main",
                    upstreamRef: "refs/remotes/origin/main"
                )
            ): "0\t0\n",
            GitCommandKey(
                workingDirectory: "/repo",
                arguments: RepositoryScanner.aheadBehindArguments(
                    localRef: "refs/heads/feature/demo",
                    upstreamRef: "refs/remotes/origin/feature/demo"
                )
            ): "1\t2\n",
            GitCommandKey(workingDirectory: "/repo", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid abc123
            # branch.head main
            # branch.upstream origin/main
            # branch.ab +0 -0
            """,
            GitCommandKey(workingDirectory: "/repo-feature", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid abc123
            # branch.head feature/demo
            # branch.upstream origin/feature/demo
            # branch.ab +1 -2
            """
        ])

        let scanner = RepositoryScanner(runner: runner)
        let snapshot = try await scanner.scan(path: "/repo")

        let main = try XCTUnwrap(snapshot.branches.first { $0.branchName == "main" })
        XCTAssertEqual(main.upstreamRef, "refs/remotes/origin/main")
        XCTAssertTrue(main.isCurrent)
        XCTAssertFalse(main.isLocalOnly)

        let feature = try XCTUnwrap(snapshot.branches.first { $0.branchName == "feature/demo" })
        XCTAssertEqual(feature.upstreamRef, "refs/remotes/origin/feature/demo")
        XCTAssertFalse(feature.isCurrent)
        XCTAssertFalse(feature.isLocalOnly)
        XCTAssertEqual(feature.aheadCount, 1)
        XCTAssertEqual(feature.behindCount, 2)
        XCTAssertEqual(feature.worktreePath, "/repo-feature")
    }

    func testScanAddsRemoteOnlyBranchesAndAheadBehindForBranchesWithoutWorktrees() async throws {
        let separator = GitParser.fieldSeparator
        let branchSeparator = "\0"
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["rev-parse", "--show-toplevel"]): "/repo\n",
            GitCommandKey(workingDirectory: "/repo", arguments: ["worktree", "list", "--porcelain"]): """
            worktree /repo
            HEAD main123
            branch refs/heads/main

            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.logArguments): """
            main123\(separator)feature123 remote123\(separator)Jane\(separator)jane@example.com\(separator)1760000000\(separator)refs/heads/main, refs/remotes/origin/main\(separator)main commit
            feature123\(separator)\(separator)Oreo\(separator)oreo@example.com\(separator)1759999900\(separator)refs/heads/feature/no-worktree, refs/remotes/origin/feature/no-worktree\(separator)local branch without worktree
            remote123\(separator)\(separator)Oreo\(separator)oreo@example.com\(separator)1759999800\(separator)refs/remotes/origin/remote-only\(separator)remote only branch
            """,
            GitCommandKey(workingDirectory: "/repo", arguments: RepositoryScanner.branchArguments): """
            refs/heads/main\(branchSeparator)main123\(branchSeparator)refs/remotes/origin/main\(branchSeparator)*
            refs/heads/feature/no-worktree\(branchSeparator)feature123\(branchSeparator)refs/remotes/origin/feature/no-worktree\(branchSeparator)
            """,
            GitCommandKey(
                workingDirectory: "/repo",
                arguments: RepositoryScanner.aheadBehindArguments(
                    localRef: "refs/heads/main",
                    upstreamRef: "refs/remotes/origin/main"
                )
            ): "0\t0\n",
            GitCommandKey(
                workingDirectory: "/repo",
                arguments: RepositoryScanner.aheadBehindArguments(
                    localRef: "refs/heads/feature/no-worktree",
                    upstreamRef: "refs/remotes/origin/feature/no-worktree"
                )
            ): "3\t2\n",
            GitCommandKey(workingDirectory: "/repo", arguments: ["status", "--porcelain=v2", "--branch"]): """
            # branch.oid main123
            # branch.head main
            # branch.upstream origin/main
            # branch.ab +0 -0
            """
        ])

        let scanner = RepositoryScanner(runner: runner)
        let snapshot = try await scanner.scan(path: "/repo")

        let noWorktree = try XCTUnwrap(snapshot.branches.first { $0.branchName == "feature/no-worktree" })
        XCTAssertFalse(noWorktree.hasWorktree)
        XCTAssertEqual(noWorktree.aheadCount, 3)
        XCTAssertEqual(noWorktree.behindCount, 2)
        XCTAssertFalse(noWorktree.isLocalOnly)
        XCTAssertFalse(noWorktree.isRemoteOnly)

        let remoteOnly = try XCTUnwrap(snapshot.branches.first { $0.branchName == "origin/remote-only" })
        XCTAssertTrue(remoteOnly.isRemoteOnly)
        XCTAssertFalse(remoteOnly.isLocalOnly)
        XCTAssertFalse(remoteOnly.hasWorktree)
        XCTAssertNil(remoteOnly.localRef)
        XCTAssertEqual(remoteOnly.upstreamRef, "origin/remote-only")
        XCTAssertEqual(remoteOnly.headSHA, "remote123")
    }

    func testBranchArgumentsProduceExpandedNulDelimiterWithLiveGit() async throws {
        let repository = try makeTemporaryGitRepository()
        let output = try await ShellGitCommandRunner().runGit(
            arguments: RepositoryScanner.branchArguments,
            workingDirectory: repository.path
        )

        XCTAssertTrue(output.contains("\0"))
        XCTAssertFalse(output.contains("%00"))

        let rows = output.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        XCTAssertEqual(rows.count, 2)
        for row in rows {
            XCTAssertEqual(row.components(separatedBy: "\0").count, 4)
        }
    }

    private func makeTemporaryGitRepository() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: url)
        }

        try runGit(["init"], in: url)
        try runGit(["config", "user.name", "GitScope Test"], in: url)
        try runGit(["config", "user.email", "gitscope@example.com"], in: url)
        try "initial\n".write(
            to: url.appendingPathComponent("README.md"),
            atomically: true,
            encoding: .utf8
        )
        try runGit(["add", "README.md"], in: url)
        try runGit(["commit", "-m", "initial"], in: url)
        try runGit(["branch", "feature/demo"], in: url)

        return url
    }

    private func runGit(_ arguments: [String], in directory: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["git"] + arguments
        process.currentDirectoryURL = directory

        let stderr = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = stderr

        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let stderrData = stderr.fileHandleForReading.readDataToEndOfFile()
            let stderrText = String(decoding: stderrData, as: UTF8.self)
            throw GitCommandError(
                command: arguments.joined(separator: " "),
                workingDirectory: directory.path,
                arguments: arguments,
                exitCode: process.terminationStatus,
                stderr: stderrText
            )
        }
    }
}
