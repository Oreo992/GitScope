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
        VStack(alignment: .leading, spacing: 18) {
            header
            filters
            repositoryList

            Spacer(minLength: 0)

            safeOperationsNote
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(GitScopeTheme.activeSoft)
                    Image(systemName: "point.3.filled.connected.trianglepath.dotted")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(GitScopeTheme.active)
                }
                .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 1) {
                    Text("GitScope")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(GitScopeTheme.ink)
                    Text("Worktree topology")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(GitScopeTheme.muted)
                }

                Spacer()

                Button(action: onAdd) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("Add repository")
            }

            HStack(spacing: 8) {
                SidebarStat(value: "\(repositories.count)", label: "repos")
                SidebarStat(value: activeFilter == nil ? "all" : activeFilter?.title ?? "all", label: "filter")
            }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Filters")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GitScopeTheme.muted)
                Spacer()
                if activeFilter != nil {
                    Button("Clear") {
                        activeFilter = nil
                    }
                    .font(.caption2.weight(.semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(GitScopeTheme.active)
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 7)], spacing: 7) {
                ForEach(RepositoryQuickFilter.allCases) { filter in
                    Button {
                        activeFilter = activeFilter == filter ? nil : filter
                    } label: {
                        Label(filter.title, systemImage: filter.iconName)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(activeFilter == filter ? GitScopeTheme.ink : GitScopeTheme.muted)
                    .background(
                        activeFilter == filter ? GitScopeTheme.activeSoft.opacity(0.92) : GitScopeTheme.panelRaised.opacity(0.46),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(activeFilter == filter ? GitScopeTheme.active.opacity(0.46) : Color.white.opacity(0.06), lineWidth: 1)
                    )
                }
            }
        }
    }

    private var repositoryList: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Repositories")
                .font(.caption.weight(.semibold))
                .foregroundStyle(GitScopeTheme.muted)

            if repositories.isEmpty {
                emptyRepositoryPrompt
            } else {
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
        }
    }

    private var safeOperationsNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "shield.lefthalf.filled")
                    .foregroundStyle(GitScopeTheme.worktree)
                Text("Safe local inspection")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GitScopeTheme.ink)
            }
            Text("No push, pull, merge, rebase, reset, or branch deletion controls.")
                .font(.caption2)
                .foregroundStyle(GitScopeTheme.muted)
                .lineLimit(3)
        }
        .padding(11)
        .background(GitScopeTheme.field.opacity(0.66), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func repositoryRow(_ repository: RepositoryRecord) -> some View {
        let isSelected = selectedID == repository.id

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isSelected ? GitScopeTheme.active : GitScopeTheme.faint)
                    .frame(width: 8, height: 18)

                VStack(alignment: .leading, spacing: 2) {
                    Text(repository.displayName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(GitScopeTheme.ink)
                        .lineLimit(1)

                    Text(repository.defaultBranch ?? "unscanned")
                        .font(.caption2.monospaced().weight(.medium))
                        .foregroundStyle(isSelected ? GitScopeTheme.active : GitScopeTheme.muted)
                        .lineLimit(1)
                }
            }

            Text(repository.rootPath)
                .font(.caption2)
                .foregroundStyle(GitScopeTheme.muted)
                .lineLimit(2)
                .truncationMode(.middle)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            isSelected ? GitScopeTheme.activeSoft.opacity(0.76) : GitScopeTheme.panelRaised.opacity(0.40),
            in: RoundedRectangle(cornerRadius: 13, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(isSelected ? GitScopeTheme.active.opacity(0.42) : Color.white.opacity(0.06), lineWidth: 1)
        )
    }

    private var emptyRepositoryPrompt: some View {
        Button(action: onAdd) {
            VStack(alignment: .leading, spacing: 9) {
                Image(systemName: "folder.badge.plus")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(GitScopeTheme.active)
                Text("Add a local repository")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(GitScopeTheme.ink)
                Text("Graph, branches, remotes, and worktrees will appear after the first scan.")
                    .font(.caption2)
                    .foregroundStyle(GitScopeTheme.muted)
                    .lineLimit(3)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GitScopeTheme.field.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

private struct SidebarStat: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.caption.monospacedDigit().weight(.bold))
                .foregroundStyle(GitScopeTheme.ink)
                .lineLimit(1)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(GitScopeTheme.muted)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GitScopeTheme.field.opacity(0.64), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }
}
