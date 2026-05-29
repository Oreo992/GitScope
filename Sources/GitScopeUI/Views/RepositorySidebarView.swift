import GitScopeCore
import SwiftUI

public struct RepositorySidebarView: View {
    private let repositories: [RepositoryRecord]
    private let selectedID: UUID?
    private let onSelect: (RepositoryRecord) -> Void
    private let onAdd: () -> Void

    public init(
        repositories: [RepositoryRecord],
        selectedID: UUID?,
        onSelect: @escaping (RepositoryRecord) -> Void,
        onAdd: @escaping () -> Void
    ) {
        self.repositories = repositories
        self.selectedID = selectedID
        self.onSelect = onSelect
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

            VStack(spacing: 8) {
                ForEach(repositories) { repository in
                    Button {
                        onSelect(repository)
                    } label: {
                        repositoryRow(repository)
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 6) {
                Text("Demo Mode")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("Local scanning and worktree operations are wired in later tasks.")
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
