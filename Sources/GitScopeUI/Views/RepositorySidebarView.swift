import GitScopeCore
import SwiftUI

public struct RepositorySidebarView: View {
    private let repositories: [RepositoryRecord]
    private let selectedID: UUID?
    @Binding private var activeFilter: RepositoryQuickFilter?
    private let onSelect: (RepositoryRecord) -> Void
    private let onRemove: (RepositoryRecord) -> Void
    private let onAdd: () -> Void

    public init(
        repositories: [RepositoryRecord],
        selectedID: UUID?,
        activeFilter: Binding<RepositoryQuickFilter?>,
        onSelect: @escaping (RepositoryRecord) -> Void,
        onRemove: @escaping (RepositoryRecord) -> Void,
        onAdd: @escaping () -> Void
    ) {
        self.repositories = repositories
        self.selectedID = selectedID
        self._activeFilter = activeFilter
        self.onSelect = onSelect
        self.onRemove = onRemove
        self.onAdd = onAdd
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("Repositories")
                    .font(.headline)
                Spacer()
                Button(action: onAdd) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("Add repository")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Filters")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), spacing: 6)], spacing: 6) {
                    ForEach(RepositoryQuickFilter.allCases) { filter in
                        Button {
                            activeFilter = activeFilter == filter ? nil : filter
                        } label: {
                            Label(filter.title, systemImage: filter.iconName)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, minHeight: 26)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(activeFilter == filter ? .white : .secondary)
                        .background(
                            activeFilter == filter ? Color.white.opacity(0.18) : Color.white.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(activeFilter == filter ? Color.white.opacity(0.26) : Color.white.opacity(0.08), lineWidth: 1)
                        )
                    }
                }
            }

            VStack(spacing: 8) {
                ForEach(repositories) { repository in
                    Button {
                        onSelect(repository)
                    } label: {
                        repositoryRow(repository)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            onRemove(repository)
                        } label: {
                            Label("Remove from Sidebar", systemImage: "minus.circle")
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 6) {
                Text("Local Repositories")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("Add a repository to scan branches and worktrees.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func repositoryRow(_ repository: RepositoryRecord) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Circle()
                    .fill(selectedID == repository.id ? Color.green : Color.secondary.opacity(0.45))
                    .frame(width: 8, height: 8)
                Text(repository.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }

            Text(repository.rootPath)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .truncationMode(.middle)

            if let defaultBranch = repository.defaultBranch {
                StatusBadge(label: defaultBranch, style: .localBranch)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            selectedID == repository.id ? Color.white.opacity(0.14) : Color.white.opacity(0.04),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(selectedID == repository.id ? Color.white.opacity(0.18) : Color.clear, lineWidth: 1)
        )
    }
}
