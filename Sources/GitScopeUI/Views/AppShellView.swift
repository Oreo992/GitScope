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
            ?? "未选择仓库"
    }

    private var repositorySubtitle: String {
        snapshot?.record.rootPath
            ?? repositories.first(where: { $0.id == selectedRepositoryID })?.rootPath
            ?? "添加本地仓库"
    }

    private var showsInspector: Bool {
        selectedCommit != nil || selectedWorktree != nil || selectedBranchContext != nil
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
        ZStack(alignment: .top) {
            AppBackdrop()

            HStack(spacing: 8) {
                GlassPanel(.sidebar) {
                    RepositorySidebarView(
                        repositories: repositories,
                        selectedID: selectedRepositoryID,
                        activeFilter: $activeFilter,
                        showsFilters: snapshot != nil,
                        onSelect: onSelectRepository,
                        onRemove: onRemoveRepository,
                        onAdd: chooseRepository
                    )
                    .padding(14)
                }
                .frame(width: 198)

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
                            .opacity(0.16)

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
            }
            .padding(.top, 42)
            .padding(.horizontal, 10)
            .padding(.bottom, 10)

            if showsInspector {
                floatingInspector
                    .padding(.top, 68)
                    .padding(.trailing, 18)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .frame(minWidth: 920, maxWidth: .infinity, minHeight: 620, maxHeight: .infinity)
        .ignoresSafeArea(.container, edges: .top)
        .foregroundStyle(GitScopeTheme.ink)
        .onChange(of: selectedRepositoryID) { _, _ in
            selectedCommit = nil
            selectedWorktree = nil
            selectedBranchName = nil
            activeFilter = nil
        }
    }

    private var floatingInspector: some View {
        HStack {
            Spacer(minLength: 0)
            GlassPanel(.inspector) {
                VStack(spacing: 10) {
                    HStack {
                        Spacer()
                        Button {
                            selectedCommit = nil
                            selectedWorktree = nil
                            selectedBranchName = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.borderless)
                        .help("关闭详情")
                    }
                    .frame(height: 8)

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
                }
                .padding(14)
            }
            .frame(width: 306)
            .shadow(color: Color.black.opacity(0.28), radius: 24, x: -10, y: 12)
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
                Text("\(snapshot.commits.count) 提交 · \(snapshot.branches.count) 分支 · \(snapshot.worktrees.count) 工作树")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(GitScopeTheme.muted)
                    .lineLimit(1)
            }

            Picker("视图", selection: $selectedView) {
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
            .help("刷新当前仓库")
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
        panel.title = "添加仓库"
        panel.prompt = "添加"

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
            "图谱"
        case .worktrees:
            "工作树"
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
            "变更"
        case .remoteBranches:
            "远端"
        case .noWorktree:
            "无工作树"
        case .aheadBehind:
            "分叉"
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
            Text(hasSnapshot ? "这个仓库还没有工作树" : "扫描仓库后查看工作树")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(GitScopeTheme.ink)
            Text(hasSnapshot ? "没有工作树的分支仍会显示在图谱里。" : "先添加一个本地 Git 仓库。")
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
            Image(systemName: "folder.badge.plus")
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(GitScopeTheme.active)
                .frame(width: 64, height: 64)
                .background(GitScopeTheme.activeSoft.opacity(0.44), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(spacing: 7) {
                Text(hasRepositories ? "刷新仓库" : "添加仓库")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(GitScopeTheme.ink)

                Text(hasRepositories ? "重新绘制分支、远端和工作树状态。" : "选择本地 Git 仓库后显示分支和工作树拓扑。")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(GitScopeTheme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 480)
            }

            HStack(spacing: 10) {
                Button(action: hasRepositories ? onRefresh : onAdd) {
                    Label(hasRepositories ? "刷新图谱" : "添加仓库", systemImage: hasRepositories ? "arrow.clockwise" : "folder.badge.plus")
                        .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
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
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .frame(maxWidth: 520, alignment: .leading)
                .background(GitScopeTheme.warning.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(GitScopeTheme.warning.opacity(0.26), lineWidth: 1)
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
