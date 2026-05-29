import AppKit
import GitScopeCore
import SwiftUI

public struct AppShellView: View {
    @State private var selectedCommit: CommitNode?
    @State private var selectedView = RepositoryContentView.graph

    private let repositories: [RepositoryRecord]
    private let selectedRepositoryID: UUID?
    private let snapshot: RepositorySnapshot?
    private let errorMessage: String?
    private let onSelectRepository: (RepositoryRecord) -> Void
    private let onAddRepositoryPath: (String) -> Void
    private let onRefresh: () -> Void

    private var layout: GraphLayout {
        GraphLayoutEngine().layout(
            commits: snapshot?.commits ?? [],
            worktrees: snapshot?.worktrees ?? []
        )
    }

    public init(
        repositories: [RepositoryRecord],
        selectedRepositoryID: UUID?,
        snapshot: RepositorySnapshot?,
        errorMessage: String?,
        onSelectRepository: @escaping (RepositoryRecord) -> Void,
        onAddRepositoryPath: @escaping (String) -> Void,
        onRefresh: @escaping () -> Void
    ) {
        self.repositories = repositories
        self.selectedRepositoryID = selectedRepositoryID
        self.snapshot = snapshot
        self.errorMessage = errorMessage
        self.onSelectRepository = onSelectRepository
        self.onAddRepositoryPath = onAddRepositoryPath
        self.onRefresh = onRefresh
    }

    public var body: some View {
        HStack(spacing: 12) {
            GlassPanel {
                RepositorySidebarView(
                    repositories: repositories,
                    selectedID: selectedRepositoryID,
                    onSelect: onSelectRepository,
                    onAdd: chooseRepository
                )
                .padding(14)
            }
            .frame(width: 220)

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Picker("View", selection: $selectedView) {
                            ForEach(RepositoryContentView.allCases) { view in
                                Text(view.title).tag(view)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        Button(action: onRefresh) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 28, height: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .disabled(selectedRepositoryID == nil)
                        .help("Refresh selected repository")
                    }

                    if let errorMessage {
                        ErrorBanner(message: errorMessage)
                    }

                    if selectedView == .graph {
                        graphContent
                    } else {
                        worktreesContent
                    }
                }
                .padding(14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            GlassPanel {
                DetailPanelView(selectedCommit: selectedCommit)
                .padding(14)
            }
            .frame(width: 280)
        }
        .padding(14)
        .frame(minWidth: 1120, minHeight: 680)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.08, blue: 0.13),
                    Color(red: 0.08, green: 0.12, blue: 0.20),
                    Color(red: 0.03, green: 0.05, blue: 0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .onChange(of: selectedRepositoryID) { _, _ in
            selectedCommit = nil
        }
    }

    private var graphContent: some View {
        Group {
            if layout.rows.isEmpty {
                EmptyGraphState(hasRepositories: !repositories.isEmpty)
            } else {
                CommitGraphView(layout: layout) { commit in
                    selectedCommit = commit
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var worktreesContent: some View {
        Group {
            if let snapshot, !snapshot.worktrees.isEmpty {
                WorktreesVisualView(worktrees: snapshot.worktrees)
            } else {
                EmptyWorktreesState(hasSnapshot: snapshot != nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func chooseRepository() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.title = "Add Repository"
        panel.prompt = "Add"

        if panel.runModal() == .OK, let path = panel.url?.path {
            onAddRepositoryPath(path)
        }
    }
}

private enum RepositoryContentView: String, CaseIterable, Identifiable {
    case graph
    case worktrees

    var id: String { rawValue }

    var title: String {
        switch self {
        case .graph:
            "Graph"
        case .worktrees:
            "Worktrees"
        }
    }
}

private struct EmptyWorktreesState: View {
    let hasSnapshot: Bool

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: hasSnapshot ? "square.stack.3d.up" : "arrow.clockwise")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.secondary)
            Text(hasSnapshot ? "No worktrees found for this repository." : "Scan a repository to view worktrees.")
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.caption)
                .foregroundStyle(.primary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.orange.opacity(0.28), lineWidth: 1)
        )
    }
}

private struct EmptyGraphState: View {
    let hasRepositories: Bool

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: hasRepositories ? "arrow.clockwise" : "folder.badge.plus")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.secondary)
            Text(hasRepositories ? "Refresh to scan the selected repository." : "Add a repository to scan local Git state.")
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
