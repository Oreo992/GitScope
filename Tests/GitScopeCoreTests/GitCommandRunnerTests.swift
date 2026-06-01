import GitScopeCore
import XCTest

final class GitCommandRunnerTests: XCTestCase {
    func testFakeRunnerReturnsRegisteredOutput() async throws {
        let runner = FakeGitCommandRunner(outputs: [
            GitCommandKey(workingDirectory: "/repo", arguments: ["status"]): "clean"
        ])

        let output = try await runner.runGit(arguments: ["status"], workingDirectory: "/repo")

        XCTAssertEqual(output, "clean")
    }

    func testFakeRunnerThrowsForMissingCommand() async {
        let runner = FakeGitCommandRunner(outputs: [:])

        do {
            _ = try await runner.runGit(arguments: ["status"], workingDirectory: "/repo")
            XCTFail("Expected missing fake output to throw")
        } catch let error as GitCommandError {
            XCTAssertTrue(error.description.contains("No fake output"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testShellRunnerReturnsOutputForSuccessfulGitCommand() async throws {
        let workingDirectory = try makeTemporaryGitRepository()
        let runner = ShellGitCommandRunner()

        let output = try await runner.runGit(
            arguments: ["rev-parse", "--is-inside-work-tree"],
            workingDirectory: workingDirectory.path
        )

        XCTAssertEqual(output.trimmingCharacters(in: .whitespacesAndNewlines), "true")
    }

    func testShellRunnerThrowsGitCommandErrorForNonZeroCommand() async throws {
        let workingDirectory = try makeTemporaryDirectory()
        let arguments = ["rev-parse", "--show-toplevel"]
        let runner = ShellGitCommandRunner()

        do {
            _ = try await runner.runGit(arguments: arguments, workingDirectory: workingDirectory.path)
            XCTFail("Expected non-zero git command to throw")
        } catch let error as GitCommandError {
            XCTAssertEqual(error.workingDirectory, workingDirectory.path)
            XCTAssertEqual(error.arguments, arguments)
            XCTAssertNotEqual(error.exitCode, 0)
            XCTAssertFalse(error.stderr.isEmpty)
            XCTAssertTrue(error.description.contains(workingDirectory.path))
            XCTAssertTrue(error.description.contains("rev-parse --show-toplevel"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testShellRunnerThrowsGitCommandErrorForMissingWorkingDirectory() async throws {
        let workingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString)", isDirectory: true)
        let arguments = ["rev-parse", "--show-toplevel"]
        let runner = ShellGitCommandRunner()

        do {
            _ = try await runner.runGit(arguments: arguments, workingDirectory: workingDirectory.path)
            XCTFail("Expected missing working directory to throw GitCommandError")
        } catch let error as GitCommandError {
            XCTAssertEqual(error.workingDirectory, workingDirectory.path)
            XCTAssertEqual(error.arguments, arguments)
            XCTAssertNotEqual(error.exitCode, 0)
            XCTAssertTrue(error.stderr.contains("无法启动 git"))
            XCTAssertTrue(error.stderr.contains(workingDirectory.path))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    private func makeTemporaryGitRepository() throws -> URL {
        let url = try makeTemporaryDirectory()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["git", "init"]
        process.currentDirectoryURL = url

        let stderr = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = stderr

        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let stderrData = stderr.fileHandleForReading.readDataToEndOfFile()
            let stderrText = String(decoding: stderrData, as: UTF8.self)
            XCTFail("git init failed: \(stderrText)")
        }

        return url
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: url)
        }
        return url
    }
}
