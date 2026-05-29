import GitScopeCore
import SwiftUI

public struct DetailPanelView: View {
    private let snapshot: RepositorySnapshot?
    private let selectedCommit: CommitNode?
    private let selectedWorktree: GitWorktree?
    private let selectedBranchContext: BranchDisplayContext?
    private let onOpenWorktree: (GitWorktree) -> Void
    private let onRevealWorktree: (GitWorktree) -> Void
    private let onOpenTerminal: (GitWorktree) -> Void
    private let onCopyWorktreePath: (GitWorktree) -> Void
    private let onCreateWorktree: (BranchStatus, String) -> Void
    private let onRemoveWorktree: (GitWorktree) -> Void

    @State private var createBranch: BranchStatus?
    @State private var createPath = ""
    @State private var pendingRemoval: GitWorktree?

    public init(
        snapshot: RepositorySnapshot?,
        selectedCommit: CommitNode?,
        selectedWorktree: GitWorktree?,
        selectedBranchContext: BranchDisplayContext?,
        onOpenWorktree: @escaping (GitWorktree) -> Void,
        onRevealWorktree: @escaping (GitWorktree) -> Void,
        onOpenTerminal: @escaping (GitWorktree) -> Void,
        onCopyWorktreePath: @escaping (GitWorktree) -> Void,
        onCreateWorktree: @escaping (BranchStatus, String) -> Void,
        onRemoveWorktree: @escaping (GitWorktree) -> Void
    ) {
        self.snapshot = snapshot
        self.selectedCommit = selectedCommit
        self.selectedWorktree = selectedWorktree
        self.selectedBranchContext = selectedBranchContext
        self.onOpenWorktree = onOpenWorktree
        self.onRevealWorktree = onRevealWorktree
        self.onOpenTerminal = onOpenTerminal
        self.onCopyWorktreePath = onCopyWorktreePath
        self.onCreateWorktree = onCreateWorktree
        self.onRemoveWorktree = onRemoveWorktree
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 9) {
                Image(systemName: "sidebar.right")
                    .foregroundStyle(GitScopeTheme.active)
                Text("Inspector")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(GitScopeTheme.ink)
                Spacer()
            }

            if let worktree = selectedWorktree {
                worktreeDetails(worktree)
                Divider().opacity(0.18)
            }

            if let branchContext = selectedBranchContext {
                branchDetails(branchContext)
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
                get: { createBranch != nil },
                set: { if !$0 { createBranch = nil } }
            )
        ) {
            if let createBranch {
                createWorktreeSheet(branch: createBranch)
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
                    .foregroundStyle(GitScopeTheme.ink)
                    .lineLimit(2)
                    .truncationMode(.middle)

                Spacer(minLength: 8)

                StatusBadge(label: worktree.statusSummary, style: statusStyle(for: worktree))
            }

            VStack(alignment: .leading, spacing: 5) {
                detailRow("Path", worktree.path)
                detailRow("HEAD", shortSHA(worktree.headSHA))
                if let selectedBranchContext {
                    if let upstreamRef = selectedBranchContext.status.upstreamRef {
                        detailRow("Upstream", GitParser.normalizeRef(upstreamRef))
                    }
                    if selectedBranchContext.status.aheadCount > 0 || selectedBranchContext.status.behindCount > 0 {
                        aheadBehindBadges(selectedBranchContext.status)
                    }
                } else if worktree.aheadCount > 0 || worktree.behindCount > 0 {
                    aheadBehindBadges(
                        BranchStatus(
                            branchName: worktree.branchName ?? shortSHA(worktree.headSHA),
                            localRef: nil,
                            upstreamRef: nil,
                            headSHA: worktree.headSHA,
                            aheadCount: worktree.aheadCount,
                            behindCount: worktree.behindCount,
                            hasWorktree: true,
                            worktreePath: worktree.path,
                            dirtyCount: worktree.dirtyCount,
                            isCurrent: false,
                            isRemoteOnly: false,
                            isLocalOnly: true
                        )
                    )
                }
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

                Button {
                    onOpenTerminal(worktree)
                } label: {
                    Label("Terminal", systemImage: "terminal")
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
        .padding(12)
        .background(GitScopeTheme.field.opacity(0.56), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func branchDetails(_ context: BranchDisplayContext) -> some View {
        let status = context.status

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(status.branchName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GitScopeTheme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                StatusBadge(label: branchKindLabel(status), style: status.isRemoteOnly ? .remoteBranch : .localBranch)
            }

            VStack(alignment: .leading, spacing: 5) {
                if let upstreamRef = status.upstreamRef {
                    detailRow("Upstream", GitParser.normalizeRef(upstreamRef))
                }
                if let upstreamHeadSHA = context.upstreamHeadSHA {
                    detailRow("Upstream HEAD", shortSHA(upstreamHeadSHA))
                }
                aheadBehindBadges(status)
            }

            if !status.hasWorktree {
                Button {
                    createPath = defaultWorktreePath(for: status.branchName)
                    createBranch = status
                } label: {
                    Label("Create Worktree", systemImage: "plus.square.on.square")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(12)
        .background(GitScopeTheme.panelRaised.opacity(0.42), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func commitDetails(_ commit: CommitNode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(commit.subject)
                .font(selectedWorktree == nil ? .title3.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(GitScopeTheme.ink)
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
                    ForEach(creatableBranches) { branch in
                        Button {
                            createPath = defaultWorktreePath(for: branch.branchName)
                            createBranch = branch
                        } label: {
                            Label(branch.branchName, systemImage: "plus.square.on.square")
                                .lineLimit(1)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(12)
        .background(GitScopeTheme.field.opacity(0.38), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.055), lineWidth: 1))
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(GitScopeTheme.field.opacity(0.68))
                Image(systemName: "point.3.connected.trianglepath.dotted")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(GitScopeTheme.active)
            }
            .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: 5) {
                Text("Select graph context")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(GitScopeTheme.ink)
                Text("Commit rows, branch badges, and worktree badges reveal different actions here.")
                    .font(.caption)
                    .foregroundStyle(GitScopeTheme.muted)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(GitScopeTheme.panelRaised.opacity(0.42), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func createWorktreeSheet(branch: BranchStatus) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Create Worktree")
                .font(.headline)
            detailRow("Branch", branch.branchName)
            TextField("Target path", text: $createPath)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Cancel") {
                    createBranch = nil
                }
                Button("Create") {
                    onCreateWorktree(branch, createPath)
                    createBranch = nil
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
                .foregroundStyle(GitScopeTheme.faint)
            Text(value)
                .font(.caption)
                .foregroundStyle(GitScopeTheme.muted)
                .lineLimit(2)
                .truncationMode(.middle)
        }
    }

    private func creatableBranchNames(for commit: CommitNode) -> [BranchStatus] {
        guard let snapshot else { return [] }
        let worktreeBranches = Set(snapshot.worktrees.compactMap(\.branchName))
        let commitRefNames = Set(commit.refs.map(\.name))

        return snapshot.branches
            .filter { branch in
                !branch.hasWorktree
                    && !worktreeBranches.contains(branch.branchName)
                    && commitRefNames.contains(branch.branchName)
            }
            .sorted {
                $0.branchName.localizedStandardCompare($1.branchName) == .orderedAscending
            }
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

    @ViewBuilder
    private func aheadBehindBadges(_ status: BranchStatus) -> some View {
        HStack(spacing: 6) {
            if status.aheadCount > 0 {
                StatusBadge(label: "ahead \(status.aheadCount)", style: .ahead)
            }
            if status.behindCount > 0 {
                StatusBadge(label: "behind \(status.behindCount)", style: .behind)
            }
            if status.aheadCount == 0, status.behindCount == 0 {
                StatusBadge(label: "in sync", style: .cleanWorktree)
            }
        }
    }

    private func branchKindLabel(_ status: BranchStatus) -> String {
        if status.isRemoteOnly {
            return "remote-only"
        }
        if status.hasWorktree {
            return "worktree"
        }
        return "no worktree"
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
