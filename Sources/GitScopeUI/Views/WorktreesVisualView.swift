import GitScopeCore
import SwiftUI

public struct WorktreesVisualView: View {
    private let worktrees: [GitWorktree]
    private let selectedWorktreeID: String?
    private let onSelectWorktree: (GitWorktree) -> Void

    public init(
        worktrees: [GitWorktree],
        selectedWorktreeID: String?,
        onSelectWorktree: @escaping (GitWorktree) -> Void
    ) {
        self.worktrees = worktrees
        self.selectedWorktreeID = selectedWorktreeID
        self.onSelectWorktree = onSelectWorktree
    }

    public var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                ForEach(worktrees) { worktree in
                    Button {
                        onSelectWorktree(worktree)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: worktree.needsAttention ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                    .foregroundStyle(worktree.needsAttention ? .orange : .green)
                                    .font(.system(size: 16, weight: .semibold))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(title(for: worktree))
                                        .font(.headline)
                                        .lineLimit(1)
                                        .truncationMode(.middle)

                                    Text(worktree.path)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .truncationMode(.middle)
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                StatusBadge(label: worktree.statusSummary, style: worktree.statusStyle)
                                HStack(spacing: 6) {
                                    if worktree.aheadCount > 0 {
                                        StatusBadge(label: "ahead \(worktree.aheadCount)", style: .ahead)
                                    }
                                    if worktree.behindCount > 0 {
                                        StatusBadge(label: "behind \(worktree.behindCount)", style: .behind)
                                    }
                                }
                            }

                            Text(shortSHA(worktree.headSHA))
                                .font(.caption.monospaced().weight(.medium))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .background(backgroundColor(for: worktree), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(selectedWorktreeID == worktree.id ? Color.white.opacity(0.34) : Color.white.opacity(0.12), lineWidth: 1)
                    )
                }
            }
            .padding(2)
        }
    }

    private func title(for worktree: GitWorktree) -> String {
        if let branchName = worktree.branchName, !branchName.isEmpty {
            return branchName
        }
        return "Detached \(shortSHA(worktree.headSHA))"
    }

    private func backgroundColor(for worktree: GitWorktree) -> Color {
        selectedWorktreeID == worktree.id ? Color.white.opacity(0.13) : Color.white.opacity(0.07)
    }
}

private extension GitWorktree {
    var statusStyle: StatusBadge.Style {
        if isLocked {
            return .lockedWorktree
        }
        if isDetached {
            return .detachedWorktree
        }
        if dirtyCount > 0 {
            return .dirtyWorktree
        }
        return .cleanWorktree
    }
}
