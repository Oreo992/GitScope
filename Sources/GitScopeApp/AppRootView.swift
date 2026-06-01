import AppKit
import GitScopeCore
import GitScopeUI
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var repositories: [RepositoryRecord] = []
    @Published var selectedRepositoryID: UUID?
    @Published var snapshot: RepositorySnapshot?
    @Published var errorMessage: String?

    private let store: RepositoryStore
    private let scanner: RepositoryScanner
    private let worktreeOperator: WorktreeOperator
    private var scanTask: Task<Void, Never>?
    private var scanGeneration = 0

    init(
        store: RepositoryStore = RepositoryStore(),
        scanner: RepositoryScanner = RepositoryScanner(runner: ShellGitCommandRunner()),
        worktreeOperator: WorktreeOperator = WorktreeOperator(runner: ShellGitCommandRunner())
    ) {
        self.store = store
        self.scanner = scanner
        self.worktreeOperator = worktreeOperator

        do {
            repositories = try store.load()
            selectedRepositoryID = repositories.first?.id
        } catch {
            errorMessage = String(describing: error)
        }

        if selectedRepositoryID != nil {
            refreshSelected()
        }
    }

    deinit {
        scanTask?.cancel()
    }

    func selectRepository(_ repository: RepositoryRecord) {
        selectedRepositoryID = repository.id
        refreshSelected()
    }

    func addRepository(path: String) {
        cancelScan()
        scanGeneration += 1
        errorMessage = nil
        let generation = scanGeneration

        scanTask = Task {
            do {
                let scannedSnapshot = try await scanner.scan(path: path)
                try Task.checkCancellation()

                guard isCurrentScan(generation) else { return }

                repositories.removeAll { $0.rootPath == scannedSnapshot.record.rootPath }
                repositories.append(scannedSnapshot.record)
                selectedRepositoryID = scannedSnapshot.record.id
                snapshot = scannedSnapshot
                errorMessage = nil

                do {
                    try store.save(repositories)
                } catch {
                    errorMessage = "保存仓库失败：\(error)"
                }
            } catch is CancellationError {
            } catch {
                guard isCurrentScan(generation) else { return }
                errorMessage = "无法添加仓库：\(userFacingScanError(error, attemptedPath: path))"
            }
        }
    }

    func removeRepository(_ repository: RepositoryRecord) {
        let removedSelectedRepository = repository.id == selectedRepositoryID
        repositories.removeAll { $0.id == repository.id }

        if removedSelectedRepository {
            cancelScan()
            scanGeneration += 1
            selectedRepositoryID = repositories.first?.id
            snapshot = nil
        }

        do {
            try store.save(repositories)
        } catch {
            errorMessage = "保存仓库列表失败：\(error)"
        }

        if removedSelectedRepository, selectedRepositoryID != nil {
            refreshSelected()
        }
    }

    func openWorktree(_ worktree: GitWorktree) {
        worktreeOperator.openPath(worktree.path)
    }

    func revealWorktree(_ worktree: GitWorktree) {
        worktreeOperator.revealInFinder(path: worktree.path)
    }

    func openTerminal(_ worktree: GitWorktree) {
        worktreeOperator.openTerminal(path: worktree.path)
    }

    func copyWorktreePath(_ worktree: GitWorktree) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(worktree.path, forType: .string)
    }

    func createWorktree(branch: BranchStatus, path: String) {
        guard let root = snapshot?.record.rootPath else { return }
        let trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else {
            errorMessage = "请先选择工作树目标路径。"
            return
        }

        Task {
            do {
                if branch.isRemoteOnly {
                    try await worktreeOperator.createTracking(
                        repositoryRoot: root,
                        localBranchName: localBranchName(forRemoteBranch: branch.branchName),
                        remoteRefName: branch.branchName,
                        path: trimmedPath
                    )
                } else {
                    try await worktreeOperator.create(
                        repositoryRoot: root,
                        branchName: branch.branchName,
                        path: trimmedPath
                    )
                }
                refreshSelected()
            } catch {
                errorMessage = String(describing: error)
            }
        }
    }

    private func localBranchName(forRemoteBranch remoteBranch: String) -> String {
        let components = remoteBranch.split(separator: "/", maxSplits: 1).map(String.init)
        return components.count == 2 ? components[1] : remoteBranch
    }

    func removeWorktree(_ worktree: GitWorktree) {
        guard let root = snapshot?.record.rootPath else { return }

        Task {
            do {
                try await worktreeOperator.remove(worktree: worktree, repositoryRoot: root)
                refreshSelected()
            } catch {
                errorMessage = String(describing: error)
            }
        }
    }

    func refreshSelected() {
        guard let selected = repositories.first(where: { $0.id == selectedRepositoryID }) else {
            cancelScan()
            scanGeneration += 1
            snapshot = nil
            errorMessage = nil
            return
        }

        refresh(repository: selected)
    }

    private func refresh(repository selected: RepositoryRecord) {
        let generation = beginScan()
        let selectedID = selected.id
        let selectedPath = selected.rootPath

        scanTask = Task {
            do {
                var scannedSnapshot = try await scanner.scan(path: selectedPath)
                try Task.checkCancellation()

                guard isCurrentScan(generation, selectedID: selectedID, selectedPath: selectedPath),
                      let index = repositories.firstIndex(where: { $0.id == selectedID }) else { return }

                scannedSnapshot.record.id = selectedID
                repositories[index] = scannedSnapshot.record
                snapshot = scannedSnapshot
                errorMessage = nil

                do {
                    try store.save(repositories)
                } catch {
                    errorMessage = "保存刷新后的仓库失败：\(error)"
                }
            } catch is CancellationError {
            } catch {
                guard isCurrentScan(generation, selectedID: selectedID, selectedPath: selectedPath),
                      let index = repositories.firstIndex(where: { $0.id == selectedID }) else { return }

                let message = String(describing: error)
                snapshot = nil
                errorMessage = userFacingScanError(error, attemptedPath: selectedPath)
                repositories[index].lastError = message
                do {
                    try store.save(repositories)
                } catch {
                    errorMessage = "\(message)\n保存仓库错误状态失败：\(error)"
                }
            }
        }
    }

    private func beginScan() -> Int {
        cancelScan()
        scanGeneration += 1
        snapshot = nil
        errorMessage = nil
        return scanGeneration
    }

    private func cancelScan() {
        scanTask?.cancel()
        scanTask = nil
    }

    private func isCurrentScan(_ generation: Int) -> Bool {
        scanGeneration == generation
    }

    private func isCurrentScan(_ generation: Int, selectedID: UUID, selectedPath: String) -> Bool {
        scanGeneration == generation
            && selectedRepositoryID == selectedID
            && repositories.contains { $0.id == selectedID && $0.rootPath == selectedPath }
    }

    private func userFacingScanError(_ error: Error, attemptedPath: String) -> String {
        if let gitError = error as? GitCommandError,
           gitError.exitCode == 66 {
            return "路径无法访问：\(attemptedPath)"
        }

        if let gitError = error as? GitCommandError,
           gitError.arguments == ["rev-parse", "--show-toplevel"],
           gitError.stderr.localizedCaseInsensitiveContains("not a git repository") {
            let folderName = URL(fileURLWithPath: attemptedPath).lastPathComponent
            return "\(folderName) 不是 Git 仓库。请选择仓库根目录或某个工作树目录。"
        }

        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain, nsError.code == NSFileNoSuchFileError {
            return "路径无法访问：\(attemptedPath)"
        }

        return String(describing: error)
    }
}

struct AppRootView: View {
    @StateObject private var model = AppModel()

    var body: some View {
        AppShellView(
            repositories: model.repositories,
            selectedRepositoryID: model.selectedRepositoryID,
            snapshot: model.snapshot,
            errorMessage: model.errorMessage,
            onSelectRepository: { repository in
                model.selectRepository(repository)
            },
            onRemoveRepository: { repository in
                model.removeRepository(repository)
            },
            onAddRepositoryPath: { path in
                model.addRepository(path: path)
            },
            onRefresh: {
                model.refreshSelected()
            },
            onOpenWorktree: { worktree in
                model.openWorktree(worktree)
            },
            onRevealWorktree: { worktree in
                model.revealWorktree(worktree)
            },
            onOpenTerminal: { worktree in
                model.openTerminal(worktree)
            },
            onCopyWorktreePath: { worktree in
                model.copyWorktreePath(worktree)
            },
            onCreateWorktree: { branch, path in
                model.createWorktree(branch: branch, path: path)
            },
            onRemoveWorktree: { worktree in
                model.removeWorktree(worktree)
            }
        )
    }
}
