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
}
