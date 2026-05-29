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

    private var repositoryTitle: String {
        snapshot?.record.displayName
            ?? repositories.first(where: { $0.id == selectedRepositoryID })?.displayName
            ?? "No Repository"
    }

    private var repositorySubtitle: String {
        snapshot?.record.rootPath
            ?? repositories.first(where: { $0.id == selectedRepositoryID })?.rootPath
            ?? "Add a local Git repository to begin"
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
        HStack(spacing: 14) {
            GlassPanel(.sidebar) {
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
            .frame(width: 258)

            GlassPanel(.canvas) {
                VStack(alignment: .leading, spacing: 0) {
                    graphToolbar
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 12)

                    if let errorMessage, selectedRepositoryID != nil {
                        ErrorBanner(message: errorMessage)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 10)
                    }

                    Divider()
                        .opacity(0.20)

                    ZStack {
                        if selectedView == .graph {
                            graphContent
                        } else {
                            worktreesContent
                        }
                    }
                    .background(GraphSurfaceBackground())
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            GlassPanel(.inspector) {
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
                .padding(16)
            }
            .frame(width: 324)
        }
        .padding(16)
        .frame(minWidth: 1180, minHeight: 720)
        .foregroundStyle(GitScopeTheme.ink)
        .background(AppBackdrop())
        .onChange(of: selectedRepositoryID) { _, _ in
            selectedCommit = nil
            selectedWorktree = nil
            selectedBranchName = nil
            activeFilter = nil
        }
    }

    private var graphToolbar: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(GitScopeTheme.active)
                    Text(repositoryTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(1)
                }

                Text(repositorySubtitle)
                    .font(.caption)
                    .foregroundStyle(GitScopeTheme.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 10)

            if let snapshot {
                SummaryPill(value: "\(snapshot.commits.count)", label: "commits")
                SummaryPill(value: "\(snapshot.branches.count)", label: "branches")
                SummaryPill(value: "\(snapshot.worktrees.count)", label: "worktrees")
            }

            Picker("View", selection: $selectedView) {
                ForEach(RepositoryContentView.allCases) { view in
                    Text(view.title).tag(view)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 214)

            Button(action: onRefresh) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 30, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(selectedRepositoryID == nil)
            .help("Refresh selected repository")
        }
    }

    private var graphContent: some View {
        Group {
            if layout.rows.isEmpty {
                EmptyGraphState(
                    hasRepositories: !repositories.isEmpty,
                    errorMessage: selectedRepositoryID == nil ? errorMessage : nil,
                    onAdd: chooseRepository,
                    onRefresh: onRefresh
                )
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
        VStack(spacing: 14) {
            Image(systemName: hasSnapshot ? "square.stack.3d.up.slash" : "arrow.clockwise")
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(GitScopeTheme.muted)
            Text(hasSnapshot ? "No worktrees in this repository" : "Scan a repository to view worktrees")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(GitScopeTheme.ink)
            Text(hasSnapshot ? "Branches without worktrees still appear on the graph." : "The worktree view activates after the first repository scan.")
                .font(.caption)
                .foregroundStyle(GitScopeTheme.muted)
                .multilineTextAlignment(.center)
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
        .background(GitScopeTheme.warning.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(GitScopeTheme.warning.opacity(0.34), lineWidth: 1)
        )
    }
}

private struct EmptyGraphState: View {
    let hasRepositories: Bool
    let errorMessage: String?
    let onAdd: () -> Void
    let onRefresh: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            MiniTopologyPreview()
                .frame(width: 420, height: 210)

            VStack(spacing: 7) {
                Text(hasRepositories ? "Repository needs a fresh scan" : "Map a repository, not a file tree")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(GitScopeTheme.ink)

                Text(hasRepositories ? "Refresh to render branches, remotes, worktrees, and divergence." : "Add a local Git repository and GitScope will draw the branch/worktree topology directly on this canvas.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(GitScopeTheme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 480)
            }

            HStack(spacing: 10) {
                Button(action: hasRepositories ? onRefresh : onAdd) {
                    Label(hasRepositories ? "Refresh Graph" : "Add Repository", systemImage: hasRepositories ? "arrow.clockwise" : "folder.badge.plus")
                        .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)

                if !hasRepositories {
                    Text("Try the fixture repo from README for a dense graph.")
                        .font(.caption)
                        .foregroundStyle(GitScopeTheme.faint)
                }
            }

            if let errorMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(GitScopeTheme.warning)
                    Text(errorMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(GitScopeTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: 480, alignment: .leading)
                .background(GitScopeTheme.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(GitScopeTheme.warning.opacity(0.26), lineWidth: 1)
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct SummaryPill: View {
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(GitScopeTheme.ink)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(GitScopeTheme.muted)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(GitScopeTheme.panelRaised.opacity(0.72), in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
}

private struct AppBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    GitScopeTheme.pageTop,
                    Color(red: 0.035, green: 0.055, blue: 0.075),
                    GitScopeTheme.pageBottom
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                var path = Path()
                let step: CGFloat = 34
                var x: CGFloat = 0
                while x <= size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }

                var y: CGFloat = 0
                while y <= size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }

                context.stroke(path, with: .color(Color.white.opacity(0.025)), lineWidth: 1)
            }
        }
    }
}

private struct GraphSurfaceBackground: View {
    var body: some View {
        ZStack {
            GitScopeTheme.field
            LinearGradient(
                colors: [
                    GitScopeTheme.activeSoft.opacity(0.18),
                    Color.clear,
                    GitScopeTheme.remote.opacity(0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

private struct MiniTopologyPreview: View {
    var body: some View {
        Canvas { context, _ in
            let points = [
                CGPoint(x: 54, y: 32),
                CGPoint(x: 54, y: 82),
                CGPoint(x: 54, y: 132),
                CGPoint(x: 116, y: 66),
                CGPoint(x: 116, y: 116),
                CGPoint(x: 184, y: 92),
                CGPoint(x: 250, y: 54),
                CGPoint(x: 250, y: 142),
                CGPoint(x: 322, y: 98)
            ]

            let edges = [(0, 1), (1, 2), (1, 3), (3, 4), (4, 5), (5, 8), (3, 6), (5, 7), (7, 8)]
            for edge in edges {
                var path = Path()
                path.move(to: points[edge.0])
                path.addCurve(
                    to: points[edge.1],
                    control1: CGPoint(x: points[edge.0].x, y: points[edge.1].y),
                    control2: CGPoint(x: points[edge.1].x, y: points[edge.0].y)
                )
                context.stroke(path, with: .color(GitScopeTheme.active.opacity(0.55)), lineWidth: 2.4)
            }

            for (index, point) in points.enumerated() {
                let color: Color = index == 5 ? GitScopeTheme.worktree : index == 7 ? GitScopeTheme.warning : GitScopeTheme.branch
                let outer = Path(ellipseIn: CGRect(x: point.x - 9, y: point.y - 9, width: 18, height: 18))
                context.fill(outer, with: .color(color.opacity(0.20)))
                let node = Path(ellipseIn: CGRect(x: point.x - 4.5, y: point.y - 4.5, width: 9, height: 9))
                context.fill(node, with: .color(color))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(GitScopeTheme.panelBase.opacity(0.52))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }
}
