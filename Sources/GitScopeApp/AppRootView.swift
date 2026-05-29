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

        refreshSelected()
    }

    func selectRepository(_ repository: RepositoryRecord) {
        selectedRepositoryID = repository.id
        refreshSelected()
    }

    func addRepository(path: String) {
        Task {
            do {
                let scannedSnapshot = try await scanner.scan(path: path)
                repositories.removeAll { $0.rootPath == scannedSnapshot.record.rootPath }
                repositories.append(scannedSnapshot.record)
                selectedRepositoryID = scannedSnapshot.record.id
                snapshot = scannedSnapshot
                errorMessage = nil
                try store.save(repositories)
            } catch {
                errorMessage = String(describing: error)
            }
        }
    }

    func refreshSelected() {
        guard let selected = repositories.first(where: { $0.id == selectedRepositoryID }) else {
            snapshot = nil
            return
        }

        Task {
            do {
                var scannedSnapshot = try await scanner.scan(path: selected.rootPath)
                if let index = repositories.firstIndex(where: { $0.id == selected.id }) {
                    scannedSnapshot.record.id = selected.id
                    repositories[index] = scannedSnapshot.record
                }
                snapshot = scannedSnapshot
                errorMessage = nil
                do {
                    try store.save(repositories)
                } catch {
                    errorMessage = "Failed to save refreshed repository: \(error)"
                }
            } catch {
                let message = String(describing: error)
                errorMessage = message
                if let index = repositories.firstIndex(where: { $0.id == selected.id }) {
                    repositories[index].lastError = message
                    do {
                        try store.save(repositories)
                    } catch {
                        errorMessage = "\(message)\nFailed to save repository error state: \(error)"
                    }
                }
            }
        }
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
