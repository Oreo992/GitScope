import GitScopeCore
import SwiftUI

public struct RepositorySidebarView: View {
    private let repositories: [RepositoryRecord]
    private let selectedID: UUID?
    @Binding private var activeFilter: RepositoryQuickFilter?
    private let showsFilters: Bool
    private let onSelect: (RepositoryRecord) -> Void
    private let onRemove: (RepositoryRecord) -> Void
    private let onAdd: () -> Void

    public init(
        repositories: [RepositoryRecord],
        selectedID: UUID?,
        activeFilter: Binding<RepositoryQuickFilter?>,
        showsFilters: Bool,
        onSelect: @escaping (RepositoryRecord) -> Void,
        onRemove: @escaping (RepositoryRecord) -> Void,
        onAdd: @escaping () -> Void
    ) {
        self.repositories = repositories
        self.selectedID = selectedID
        self._activeFilter = activeFilter
        self.showsFilters = showsFilters
        self.onSelect = onSelect
        self.onRemove = onRemove
        self.onAdd = onAdd
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            if showsFilters {
                filters
            }
            repositoryList

            Spacer(minLength: 0)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("仓库")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(GitScopeTheme.ink)

            Spacer()

            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("添加仓库")
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("筛选")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GitScopeTheme.muted)
                Spacer()
                if activeFilter != nil {
                    Button("清除") {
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
                            Label("从列表移除", systemImage: "minus.circle")
                        }
                    }
                }
            }
        }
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

                    Text(repository.defaultBranch ?? "未扫描")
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
            HStack(spacing: 10) {
                Image(systemName: "folder.badge.plus")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(GitScopeTheme.active)

                VStack(alignment: .leading, spacing: 2) {
                    Text("添加本地仓库")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(GitScopeTheme.ink)
                    Text("图谱和工作树会自动扫描")
                        .font(.caption2)
                        .foregroundStyle(GitScopeTheme.muted)
                        .lineLimit(1)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GitScopeTheme.field.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
