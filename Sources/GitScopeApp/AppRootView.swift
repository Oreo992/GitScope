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
    private var scanTask: Task<Void, Never>?
    private var scanGeneration = 0

    init(
        store: RepositoryStore = RepositoryStore(),
        scanner: RepositoryScanner = RepositoryScanner(runner: ShellGitCommandRunner())
    ) {
        self.store = store
        self.scanner = scanner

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
        let generation = beginScan()
        selectedRepositoryID = nil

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
                    errorMessage = "Failed to save repository: \(error)"
                }
            } catch is CancellationError {
            } catch {
                guard isCurrentScan(generation) else { return }
                snapshot = nil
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
                    errorMessage = "Failed to save refreshed repository: \(error)"
                }
            } catch is CancellationError {
            } catch {
                guard isCurrentScan(generation, selectedID: selectedID, selectedPath: selectedPath),
                      let index = repositories.firstIndex(where: { $0.id == selectedID }) else { return }

                let message = String(describing: error)
                snapshot = nil
                errorMessage = message
                repositories[index].lastError = message
                do {
                    try store.save(repositories)
                } catch {
                    errorMessage = "\(message)\nFailed to save repository error state: \(error)"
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
            onAddRepositoryPath: { path in
                model.addRepository(path: path)
            },
            onRefresh: {
                model.refreshSelected()
            }
        )
    }
}
