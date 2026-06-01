import Foundation

public protocol GitCommandRunning: Sendable {
    func runGit(arguments: [String], workingDirectory: String) async throws -> String
}

public struct GitCommandError: Error, CustomStringConvertible, Equatable, Sendable {
    public var command: String
    public var workingDirectory: String
    public var arguments: [String]
    public var exitCode: Int32
    public var stderr: String

    public init(
        command: String,
        workingDirectory: String = "",
        arguments: [String] = [],
        exitCode: Int32,
        stderr: String
    ) {
        self.command = command
        self.workingDirectory = workingDirectory
        self.arguments = arguments
        self.exitCode = exitCode
        self.stderr = stderr
    }

    public var description: String {
        let directory = workingDirectory.isEmpty ? "" : " in \(workingDirectory)"
        return "git \(command) failed\(directory) with exit code \(exitCode): \(stderr)"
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

            // Redirect to files so large git output cannot block on full pipe buffers.
            let stdoutURL = temporaryOutputURL(named: "stdout")
            let stderrURL = temporaryOutputURL(named: "stderr")
            FileManager.default.createFile(atPath: stdoutURL.path, contents: nil)
            FileManager.default.createFile(atPath: stderrURL.path, contents: nil)
            defer {
                try? FileManager.default.removeItem(at: stdoutURL)
                try? FileManager.default.removeItem(at: stderrURL)
            }

            let stdout = try FileHandle(forWritingTo: stdoutURL)
            let stderr = try FileHandle(forWritingTo: stderrURL)
            defer {
                try? stdout.close()
                try? stderr.close()
            }

            process.standardOutput = stdout
            process.standardError = stderr

            do {
                try process.run()
            } catch {
                throw GitCommandError(
                    command: arguments.joined(separator: " "),
                    workingDirectory: workingDirectory,
                    arguments: arguments,
                    exitCode: 66,
                    stderr: "无法启动 git。请确认路径存在且有权限访问：\(workingDirectory)。\(error.localizedDescription)"
                )
            }
            process.waitUntilExit()

            try stdout.close()
            try stderr.close()

            let stdoutData = try Data(contentsOf: stdoutURL)
            let stderrData = try Data(contentsOf: stderrURL)
            let stdoutText = String(decoding: stdoutData, as: UTF8.self)
            let stderrText = String(decoding: stderrData, as: UTF8.self)

            guard process.terminationStatus == 0 else {
                throw GitCommandError(
                    command: arguments.joined(separator: " "),
                    workingDirectory: workingDirectory,
                    arguments: arguments,
                    exitCode: process.terminationStatus,
                    stderr: stderrText.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }

            return stdoutText
        }.value
    }
}

private func temporaryOutputURL(named name: String) -> URL {
    FileManager.default.temporaryDirectory
        .appendingPathComponent("GitScope-\(UUID().uuidString)-\(name)")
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
            workingDirectory: workingDirectory,
            arguments: arguments,
            exitCode: 127,
            stderr: "No fake output for \(workingDirectory) \(arguments.joined(separator: " "))"
        )
    }
}
