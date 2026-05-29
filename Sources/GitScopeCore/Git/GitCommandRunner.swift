import Foundation

public protocol GitCommandRunning: Sendable {
    func runGit(arguments: [String], workingDirectory: String) async throws -> String
}

public struct GitCommandError: Error, CustomStringConvertible, Equatable, Sendable {
    public var command: String
    public var exitCode: Int32
    public var stderr: String

    public init(command: String, exitCode: Int32, stderr: String) {
        self.command = command
        self.exitCode = exitCode
        self.stderr = stderr
    }

    public var description: String {
        "git \(command) failed with exit code \(exitCode): \(stderr)"
    }
}

public struct ShellGitCommandRunner: GitCommandRunning {
    public init() {}

    public func runGit(arguments: [String], workingDirectory: String) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["git"] + arguments
            process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)

            let stdout = Pipe()
            let stderr = Pipe()
            process.standardOutput = stdout
            process.standardError = stderr

            try process.run()
            process.waitUntilExit()

            let stdoutData = stdout.fileHandleForReading.readDataToEndOfFile()
            let stderrData = stderr.fileHandleForReading.readDataToEndOfFile()
            let stdoutText = String(data: stdoutData, encoding: .utf8) ?? ""
            let stderrText = String(data: stderrData, encoding: .utf8) ?? ""

            guard process.terminationStatus == 0 else {
                throw GitCommandError(
                    command: arguments.joined(separator: " "),
                    exitCode: process.terminationStatus,
                    stderr: stderrText.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }

            return stdoutText
        }.value
    }
}

public struct GitCommandKey: Hashable, Sendable {
    public var workingDirectory: String
    public var arguments: [String]

    public init(workingDirectory: String, arguments: [String]) {
        self.workingDirectory = workingDirectory
        self.arguments = arguments
    }
}

public struct FakeGitCommandRunner: GitCommandRunning {
    private let outputs: [GitCommandKey: String]

    public init(outputs: [GitCommandKey: String]) {
        self.outputs = outputs
    }

    public func runGit(arguments: [String], workingDirectory: String) async throws -> String {
        let key = GitCommandKey(workingDirectory: workingDirectory, arguments: arguments)
        if let output = outputs[key] {
            return output
        }
        throw GitCommandError(
            command: arguments.joined(separator: " "),
            exitCode: 127,
            stderr: "No fake output for \(workingDirectory) \(arguments.joined(separator: " "))"
        )
    }
}
