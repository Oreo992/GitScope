import AppKit
import GitScopeCore
import SwiftUI

public struct AppShellView: View {
    @State private var selectedCommit: CommitNode?
    @State private var selectedWorktree: GitWorktree?
    @State private var selectedBranchName: String?
    @State private var selectedView = RepositoryContentView.graph
    @State private var activeFilter: RepositoryQuickFilter?

    private let repositories: [RepositoryRecord]
    private let selectedRepositoryID: UUID?
    private let snapshot: RepositorySnapshot?
    private let errorMessage: String?
    private let onSelectRepository: (RepositoryRecord) -> Void
    private let onRemoveRepository: (RepositoryRecord) -> Void
    private let onAddRepositoryPath: (String) -> Void
    private let onRefresh: () -> Void
    private let onOpenWorktree: (GitWorktree) -> Void
    private let onRevealWorktree: (GitWorktree) -> Void
    private let onOpenTerminal: (GitWorktree) -> Void
    private let onCopyWorktreePath: (GitWorktree) -> Void
    private let onCreateWorktree: (BranchStatus, String) -> Void
    private let onRemoveWorktree: (GitWorktree) -> Void

    private var layout: GraphLayout {
        GraphLayoutEngine().layout(
            commits: filteredCommits,
            worktrees: filteredWorktrees
        )
    }

    private var filteredCommits: [CommitNode] {
        guard let snapshot, let activeFilter else { return snapshot?.commits ?? [] }
        let matchingSHAs = matchingCommitSHAs(for: activeFilter, in: snapshot)
        return snapshot.commits.filter { matchingSHAs.contains($0.sha) }
    }

    private var filteredWorktrees: [GitWorktree] {
        guard let snapshot, let activeFilter else { return snapshot?.worktrees ?? [] }

        switch activeFilter {
        case .dirty:
            return snapshot.worktrees.filter { $0.dirtyCount > 0 || $0.isLocked || $0.isDetached }
        case .aheadBehind:
            return snapshot.worktrees.filter { $0.aheadCount > 0 || $0.behindCount > 0 }
        case .remoteBranches, .noWorktree:
            let matchingSHAs = matchingCommitSHAs(for: activeFilter, in: snapshot)
            return snapshot.worktrees.filter { matchingSHAs.contains($0.headSHA) }
        }
    }

    private var selectedBranchContext: BranchDisplayContext? {
        guard let snapshot,
              let selectedBranchName,
              let status = branchStatus(named: selectedBranchName, in: snapshot)
        else {
            return nil
        }

        return makeBranchContext(status: status, snapshot: snapshot)
    }

    public init(
        repositories: [RepositoryRecord],
        selectedRepositoryID: UUID?,
        snapshot: RepositorySnapshot?,
        errorMessage: String?,
        onSelectRepository: @escaping (RepositoryRecord) -> Void,
        onRemoveRepository: @escaping (RepositoryRecord) -> Void,
        onAddRepositoryPath: @escaping (String) -> Void,
        onRefresh: @escaping () -> Void,
        onOpenWorktree: @escaping (GitWorktree) -> Void,
        onRevealWorktree: @escaping (GitWorktree) -> Void,
        onOpenTerminal: @escaping (GitWorktree) -> Void,
        onCopyWorktreePath: @escaping (GitWorktree) -> Void,
        onCreateWorktree: @escaping (BranchStatus, String) -> Void,
        onRemoveWorktree: @escaping (GitWorktree) -> Void
    ) {
        self.repositories = repositories
        self.selectedRepositoryID = selectedRepositoryID
        self.snapshot = snapshot
        self.errorMessage = errorMessage
        self.onSelectRepository = onSelectRepository
        self.onRemoveRepository = onRemoveRepository
        self.onAddRepositoryPath = onAddRepositoryPath
        self.onRefresh = onRefresh
        self.onOpenWorktree = onOpenWorktree
        self.onRevealWorktree = onRevealWorktree
        self.onOpenTerminal = onOpenTerminal
        self.onCopyWorktreePath = onCopyWorktreePath
        self.onCreateWorktree = onCreateWorktree
        self.onRemoveWorktree = onRemoveWorktree
    }

    public var body: some View {
        HStack(spacing: 12) {
            GlassPanel {
                RepositorySidebarView(
                    repositories: repositories,
                    selectedID: selectedRepositoryID,
                    activeFilter: $activeFilter,
                    onSelect: onSelectRepository,
                    onRemove: onRemoveRepository,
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
                DetailPanelView(
                    snapshot: snapshot,
                    selectedCommit: selectedCommit,
                    selectedWorktree: selectedWorktree,
                    selectedBranchContext: selectedBranchContext,
                    onOpenWorktree: onOpenWorktree,
                    onRevealWorktree: onRevealWorktree,
                    onOpenTerminal: onOpenTerminal,
                    onCopyWorktreePath: onCopyWorktreePath,
                    onCreateWorktree: onCreateWorktree,
                    onRemoveWorktree: onRemoveWorktree
                )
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
            selectedWorktree = nil
            selectedBranchName = nil
            activeFilter = nil
        }
    }

    private var graphContent: some View {
        Group {
            if layout.rows.isEmpty {
                EmptyGraphState(hasRepositories: !repositories.isEmpty)
            } else {
                CommitGraphView(
                    layout: layout,
                    selectedWorktreeID: selectedWorktree.map(worktreeSourceID),
                    selectedBranchContext: selectedBranchContext,
                    onSelectWorktreeID: { sourceID in
                        selectWorktree(sourceID: sourceID)
                    },
                    onSelectRefBadge: { badge in
                        selectBranch(from: badge)
                    }
                ) { commit in
                    selectedCommit = commit
                    selectedWorktree = nil
                    selectedBranchName = nil
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var worktreesContent: some View {
        Group {
            if let snapshot, !snapshot.worktrees.isEmpty {
                WorktreesVisualView(
                    worktrees: filteredWorktrees,
                    selectedWorktreeID: selectedWorktree?.id,
                    onSelectWorktree: selectWorktree
                )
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

    private func selectWorktree(_ worktree: GitWorktree) {
        selectedWorktree = worktree
        selectedCommit = snapshot?.commits.first { $0.sha == worktree.headSHA }
        selectedBranchName = worktree.branchName
    }

    private func selectWorktree(sourceID: String) {
        guard let worktree = snapshot?.worktrees.first(where: { worktreeSourceID($0) == sourceID }) else {
            return
        }
        selectWorktree(worktree)
    }

    private func worktreeSourceID(_ worktree: GitWorktree) -> String {
        "worktree:\(worktree.id):\(worktree.path)"
    }

    private func selectBranch(from badge: GraphBadge) {
        guard let snapshot,
              let status = branchStatus(named: badge.label, in: snapshot)
        else {
            return
        }

        selectedBranchName = status.branchName
        selectedCommit = snapshot.commits.first { $0.sha == status.headSHA }
        selectedWorktree = snapshot.worktrees.first { $0.branchName == status.branchName }
    }

    private func matchingCommitSHAs(for filter: RepositoryQuickFilter, in snapshot: RepositorySnapshot) -> Set<String> {
        switch filter {
        case .dirty:
            return Set(snapshot.worktrees.filter(\.needsAttention).map(\.headSHA))
        case .remoteBranches:
            return Set(snapshot.branches.filter(\.isRemoteOnly).map(\.headSHA))
        case .noWorktree:
            return Set(snapshot.branches.filter { !$0.hasWorktree }.map(\.headSHA))
        case .aheadBehind:
            return Set(snapshot.branches.filter { $0.aheadCount > 0 || $0.behindCount > 0 }.map(\.headSHA))
        }
    }

    private func branchStatus(named name: String, in snapshot: RepositorySnapshot) -> BranchStatus? {
        if let exact = snapshot.branches.first(where: { $0.branchName == name }) {
            return exact
        }

        return snapshot.branches.first { status in
            guard let upstreamRef = status.upstreamRef else { return false }
            return GitParser.normalizeRef(upstreamRef) == name || upstreamRef == name
        }
    }

    private func makeBranchContext(status: BranchStatus, snapshot: RepositorySnapshot) -> BranchDisplayContext {
        let upstreamName = status.upstreamRef.map(GitParser.normalizeRef)
        let upstreamHeadSHA = upstreamName.flatMap { name in
            snapshot.branches.first { $0.branchName == name }?.headSHA
                ?? snapshot.commits.first { commit in
                    commit.refs.contains { $0.kind == .remoteBranch && $0.name == name }
                }?.sha
        }

        let parentSHAsByCommit = Dictionary(uniqueKeysWithValues: snapshot.commits.map { ($0.sha, $0.parentSHAs) })
        let localAncestors = ancestorSHAs(from: status.headSHA, parentSHAsByCommit: parentSHAsByCommit)
        let upstreamAncestors = upstreamHeadSHA.map {
            ancestorSHAs(from: $0, parentSHAsByCommit: parentSHAsByCommit)
        } ?? []
        let divergence = localAncestors.symmetricDifference(upstreamAncestors)
        var highlightedCommitSHAs = Set([status.headSHA])
        if let upstreamHeadSHA {
            highlightedCommitSHAs.insert(upstreamHeadSHA)
        }
        highlightedCommitSHAs.formUnion(divergence)

        var highlightedRefNames = Set([status.branchName])
        if let upstreamName {
            highlightedRefNames.insert(upstreamName)
        }
        if let upstreamRef = status.upstreamRef {
            highlightedRefNames.insert(upstreamRef)
        }

        return BranchDisplayContext(
            status: status,
            upstreamHeadSHA: upstreamHeadSHA,
            highlightedCommitSHAs: highlightedCommitSHAs,
            highlightedRefNames: highlightedRefNames
        )
    }

    private func ancestorSHAs(
        from startSHA: String,
        parentSHAsByCommit: [String: [String]]
    ) -> Set<String> {
        var visited: Set<String> = []
        var stack = [startSHA]

        while let sha = stack.popLast() {
            guard visited.insert(sha).inserted else { continue }
            stack.append(contentsOf: parentSHAsByCommit[sha] ?? [])
        }

        return visited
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

public enum RepositoryQuickFilter: String, CaseIterable, Identifiable {
    case dirty
    case remoteBranches
    case noWorktree
    case aheadBehind

    public var id: String { rawValue }

    var title: String {
        switch self {
        case .dirty:
            "Dirty"
        case .remoteBranches:
            "Remote"
        case .noWorktree:
            "No WT"
        case .aheadBehind:
            "Ahead/Behind"
        }
    }

    var iconName: String {
        switch self {
        case .dirty:
            "exclamationmark.triangle"
        case .remoteBranches:
            "cloud"
        case .noWorktree:
            "square.dashed"
        case .aheadBehind:
            "arrow.left.arrow.right"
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
