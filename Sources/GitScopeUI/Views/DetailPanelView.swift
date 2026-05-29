import GitScopeCore
import SwiftUI

public struct DetailPanelView: View {
    private let snapshot: RepositorySnapshot?
    private let selectedCommit: CommitNode?
    private let selectedWorktree: GitWorktree?
    private let onOpenWorktree: (GitWorktree) -> Void
    private let onRevealWorktree: (GitWorktree) -> Void
    private let onCopyWorktreePath: (GitWorktree) -> Void
    private let onCreateWorktree: (String, String) -> Void
    private let onRemoveWorktree: (GitWorktree) -> Void

    @State private var createBranchName: String?
    @State private var createPath = ""
    @State private var pendingRemoval: GitWorktree?

    public init(
        snapshot: RepositorySnapshot?,
        selectedCommit: CommitNode?,
        selectedWorktree: GitWorktree?,
        onOpenWorktree: @escaping (GitWorktree) -> Void,
        onRevealWorktree: @escaping (GitWorktree) -> Void,
        onCopyWorktreePath: @escaping (GitWorktree) -> Void,
        onCreateWorktree: @escaping (String, String) -> Void,
        onRemoveWorktree: @escaping (GitWorktree) -> Void
    ) {
        self.snapshot = snapshot
        self.selectedCommit = selectedCommit
        self.selectedWorktree = selectedWorktree
        self.onOpenWorktree = onOpenWorktree
        self.onRevealWorktree = onRevealWorktree
        self.onCopyWorktreePath = onCopyWorktreePath
        self.onCreateWorktree = onCreateWorktree
        self.onRemoveWorktree = onRemoveWorktree
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Details")
                .font(.headline)

            if let worktree = selectedWorktree {
                worktreeDetails(worktree)
                Divider().opacity(0.18)
            }

            if let commit = selectedCommit {
                commitDetails(commit)
            } else if selectedWorktree == nil {
                emptyState
            }

            Spacer(minLength: 0)
        }
        .sheet(
            isPresented: Binding(
                get: { createBranchName != nil },
                set: { if !$0 { createBranchName = nil } }
            )
        ) {
            if let createBranchName {
                createWorktreeSheet(branchName: createBranchName)
            }
        }
        .confirmationDialog(
            "Remove this worktree?",
            isPresented: Binding(
                get: { pendingRemoval != nil },
                set: { if !$0 { pendingRemoval = nil } }
            ),
            presenting: pendingRemoval
        ) { worktree in
            Button("Remove Worktree", role: .destructive) {
                onRemoveWorktree(worktree)
                pendingRemoval = nil
            }
            Button("Cancel", role: .cancel) {
                pendingRemoval = nil
            }
        } message: { worktree in
            Text(worktree.path)
        }
    }

    private func worktreeDetails(_ worktree: GitWorktree) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(worktreeTitle(worktree))
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)
                    .truncationMode(.middle)

                Spacer(minLength: 8)

                StatusBadge(label: worktree.statusSummary, style: statusStyle(for: worktree))
            }

            VStack(alignment: .leading, spacing: 5) {
                detailRow("Path", worktree.path)
                detailRow("HEAD", shortSHA(worktree.headSHA))
                if let lockReason = worktree.lockReason {
                    detailRow("Locked", lockReason)
                }
            }

            HStack(spacing: 8) {
                Button {
                    onOpenWorktree(worktree)
                } label: {
                    Label("Open", systemImage: "arrow.up.forward.app")
                }

                Button {
                    onRevealWorktree(worktree)
                } label: {
                    Label("Reveal", systemImage: "finder")
                }
            }
            .buttonStyle(.bordered)

            HStack(spacing: 8) {
                Button {
                    onCopyWorktreePath(worktree)
                } label: {
                    Label("Copy Path", systemImage: "doc.on.doc")
                }

                Button(role: .destructive) {
                    pendingRemoval = worktree
                } label: {
                    Label("Remove", systemImage: "trash")
                }
                .disabled(worktree.dirtyCount > 0 || worktree.isLocked)
                .help(removeHelp(for: worktree))
            }
            .buttonStyle(.bordered)
        }
    }

    private func commitDetails(_ commit: CommitNode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(commit.subject)
                .font(selectedWorktree == nil ? .title3.weight(.semibold) : .subheadline.weight(.semibold))
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 5) {
                detailRow("SHA", shortSHA(commit.sha))
                detailRow("Author", commit.authorName)
                detailRow("Email", commit.authorEmail)
            }

            if !commit.refs.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Refs")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    FlowBadgeStack(refs: commit.refs)
                }
            }

            let creatableBranches = creatableBranchNames(for: commit)
            if !creatableBranches.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Create Worktree")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(creatableBranches, id: \.self) { branchName in
                        Button {
                            createPath = defaultWorktreePath(for: branchName)
                            createBranchName = branchName
                        } label: {
                            Label(branchName, systemImage: "plus.square.on.square")
                                .lineLimit(1)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Select a commit or worktree to inspect graph context and actions.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func createWorktreeSheet(branchName: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Create Worktree")
                .font(.headline)
            detailRow("Branch", branchName)
            TextField("Target path", text: $createPath)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Cancel") {
                    createBranchName = nil
                }
                Button("Create") {
                    onCreateWorktree(branchName, createPath)
                    createBranchName = nil
                }
                .keyboardShortcut(.defaultAction)
                .disabled(createPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(18)
        .frame(width: 420)
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
            Text(value)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .truncationMode(.middle)
        }
    }

    private func creatableBranchNames(for commit: CommitNode) -> [String] {
        guard let snapshot else { return [] }
        let worktreeBranches = Set(snapshot.worktrees.compactMap(\.branchName))

        return commit.refs
            .filter { $0.kind == .localBranch && !worktreeBranches.contains($0.name) }
            .map(\.name)
            .sorted()
    }

    private func defaultWorktreePath(for branchName: String) -> String {
        guard let rootPath = snapshot?.record.rootPath else { return "" }
        let rootURL = URL(fileURLWithPath: rootPath)
        let parent = rootURL.deletingLastPathComponent()
        let safeBranchName = branchName.replacingOccurrences(of: "/", with: "-")
        return parent.appendingPathComponent("\(rootURL.lastPathComponent)-\(safeBranchName)").path
    }

    private func worktreeTitle(_ worktree: GitWorktree) -> String {
        if let branchName = worktree.branchName, !branchName.isEmpty {
            return branchName
        }
        return "Detached \(shortSHA(worktree.headSHA))"
    }

    private func removeHelp(for worktree: GitWorktree) -> String {
        if worktree.isLocked {
            return "Unlock this worktree before removing it."
        }
        if worktree.dirtyCount > 0 {
            return "Clean this worktree before removing it."
        }
        return "Remove this clean worktree."
    }

    private func statusStyle(for worktree: GitWorktree) -> StatusBadge.Style {
        if worktree.isLocked {
            return .lockedWorktree
        }
        if worktree.isDetached {
            return .detachedWorktree
        }
        if worktree.dirtyCount > 0 {
            return .dirtyWorktree
        }
        return .cleanWorktree
    }
}

private struct FlowBadgeStack: View {
    let refs: [GitRef]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(refs) { ref in
                StatusBadge(label: ref.name, style: style(for: ref.kind))
            }
        }
    }

    private func style(for kind: GitRef.Kind) -> StatusBadge.Style {
        switch kind {
        case .head:
            .head
        case .localBranch:
            .localBranch
        case .remoteBranch:
            .remoteBranch
        case .tag:
            .tag
        case .other:
            .otherRef
        }
    }
}
