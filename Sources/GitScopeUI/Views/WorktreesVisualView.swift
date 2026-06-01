import GitScopeCore
import Foundation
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
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("工作树")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(GitScopeTheme.faint)
                        .frame(width: 180, alignment: .leading)
                    Text("分支")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(GitScopeTheme.faint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("状态")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(GitScopeTheme.faint)
                        .frame(width: 112, alignment: .leading)
                    Text("路径")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(GitScopeTheme.faint)
                        .frame(width: 260, alignment: .leading)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 8)

                ForEach(worktrees) { worktree in
                    Button {
                        onSelectWorktree(worktree)
                    } label: {
                        HStack(spacing: 14) {
                            HStack(spacing: 9) {
                                Circle()
                                    .fill(statusColor(for: worktree))
                                    .frame(width: 8, height: 8)
                                    .shadow(color: statusColor(for: worktree).opacity(0.35), radius: 5)

                                Text(worktreeName(for: worktree))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(GitScopeTheme.ink)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .frame(width: 180, alignment: .leading)

                            Text(title(for: worktree))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(GitScopeTheme.muted)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            statusText(for: worktree)
                                .frame(width: 112, alignment: .leading)

                            Text(shortPath(worktree.path))
                                .font(.caption2)
                                .foregroundStyle(GitScopeTheme.faint)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .frame(width: 260, alignment: .leading)
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .background(backgroundColor(for: worktree))

                    Divider()
                        .background(GitScopeTheme.stroke.opacity(0.24))
                        .padding(.leading, 20)
                }
            }
            .padding(.bottom, 18)
        }
    }

    private func title(for worktree: GitWorktree) -> String {
        if let branchName = worktree.branchName, !branchName.isEmpty {
            return branchName
        }
        return "游离 \(shortSHA(worktree.headSHA))"
    }

    private func worktreeName(for worktree: GitWorktree) -> String {
        let lastPath = URL(fileURLWithPath: worktree.path).lastPathComponent
        if !lastPath.isEmpty {
            return lastPath
        }
        return title(for: worktree)
    }

    private func shortPath(_ path: String) -> String {
        path
            .replacingOccurrences(of: NSHomeDirectory(), with: "~")
            .replacingOccurrences(of: "/.worktrees/", with: "/…/")
    }

    @ViewBuilder
    private func statusText(for worktree: GitWorktree) -> some View {
        if worktree.isPrunable {
            Label("路径失效", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(GitScopeTheme.warning)
        } else if worktree.dirtyCount > 0 {
            Label("\(worktree.dirtyCount) 变更", systemImage: "circle.fill")
                .foregroundStyle(GitScopeTheme.warning)
        } else if worktree.aheadCount > 0 {
            Label("领先 \(worktree.aheadCount)", systemImage: "arrow.up")
                .foregroundStyle(GitScopeTheme.active)
        } else if worktree.behindCount > 0 {
            Label("落后 \(worktree.behindCount)", systemImage: "arrow.down")
                .foregroundStyle(GitScopeTheme.remote)
        } else if worktree.isLocked {
            Label("锁定", systemImage: "lock.fill")
                .foregroundStyle(GitScopeTheme.danger)
        } else if worktree.isDetached {
            Label("游离", systemImage: "link")
                .foregroundStyle(GitScopeTheme.faint)
        } else {
            Label("干净", systemImage: "checkmark")
                .foregroundStyle(GitScopeTheme.worktree)
        }
    }

    private func statusColor(for worktree: GitWorktree) -> Color {
        if worktree.isPrunable || worktree.dirtyCount > 0 { return GitScopeTheme.warning }
        if worktree.isLocked { return GitScopeTheme.danger }
        if worktree.aheadCount > 0 { return GitScopeTheme.active }
        if worktree.behindCount > 0 { return GitScopeTheme.remote }
        if worktree.isDetached { return GitScopeTheme.faint }
        return GitScopeTheme.worktree
    }

    private func backgroundColor(for worktree: GitWorktree) -> Color {
        selectedWorktreeID == worktree.id ? GitScopeTheme.worktree.opacity(0.10) : Color.clear
    }
}

private extension GitWorktree {
    var statusStyle: StatusBadge.Style {
        if isPrunable {
            return .prunableWorktree
        }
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
