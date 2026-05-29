import AppKit
import Foundation

public enum WorktreeOperationError: Error, Equatable, CustomStringConvertible, Sendable {
    case dirtyWorktree(path: String, dirtyCount: Int)
    case lockedWorktree(path: String, reason: String?)

    public var description: String {
        switch self {
        case .dirtyWorktree(let path, let dirtyCount):
            return "Cannot remove dirty worktree at \(path): \(dirtyCount) changed files."
        case .lockedWorktree(let path, let reason):
            return "Cannot remove locked worktree at \(path): \(reason ?? "no reason provided")."
        }
    }
}

public struct WorktreeOperator: Sendable {
    private let runner: any GitCommandRunning

    public init(runner: any GitCommandRunning) {
        self.runner = runner
    }

    public func create(repositoryRoot: String, branchName: String, path: String) async throws {
        _ = try await runner.runGit(
            arguments: ["worktree", "add", "--", path, branchName],
            workingDirectory: repositoryRoot
        )
    }

    public func createTracking(
        repositoryRoot: String,
        localBranchName: String,
        remoteRefName: String,
        path: String
    ) async throws {
        _ = try await runner.runGit(
            arguments: ["worktree", "add", "--track", "-b", localBranchName, "--", path, remoteRefName],
            workingDirectory: repositoryRoot
        )
    }

    public func remove(worktree: GitWorktree, repositoryRoot: String) async throws {
        if worktree.dirtyCount > 0 {
            throw WorktreeOperationError.dirtyWorktree(
                path: worktree.path,
                dirtyCount: worktree.dirtyCount
            )
        }

        if worktree.isLocked {
            throw WorktreeOperationError.lockedWorktree(
                path: worktree.path,
                reason: worktree.lockReason
            )
        }

        _ = try await runner.runGit(
            arguments: ["worktree", "remove", "--", worktree.path],
            workingDirectory: repositoryRoot
        )
    }

    @MainActor
    public func revealInFinder(path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    @MainActor
    public func openPath(_ path: String) {
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    @MainActor
    public func openTerminal(path: String) {
        let terminalURL = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        let directoryURL = URL(fileURLWithPath: path, isDirectory: true)
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([directoryURL], withApplicationAt: terminalURL, configuration: configuration)
    }
}
