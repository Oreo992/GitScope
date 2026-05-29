import GitScopeCore
import SwiftUI

public struct CommitGraphView: View {
    private let graphWidth: CGFloat = 126
    private let rowHeight: CGFloat = 70
    private let layout: GraphLayout
    private let selectedWorktreeID: String?
    private let selectedBranchContext: BranchDisplayContext?
    private let onSelectWorktreeID: (String) -> Void
    private let onSelectRefBadge: (GraphBadge) -> Void
    private let onSelectCommit: (CommitNode) -> Void

    public init(
        layout: GraphLayout,
        selectedWorktreeID: String?,
        selectedBranchContext: BranchDisplayContext?,
        onSelectWorktreeID: @escaping (String) -> Void,
        onSelectRefBadge: @escaping (GraphBadge) -> Void,
        onSelectCommit: @escaping (CommitNode) -> Void
    ) {
        self.layout = layout
        self.selectedWorktreeID = selectedWorktreeID
        self.selectedBranchContext = selectedBranchContext
        self.onSelectWorktreeID = onSelectWorktreeID
        self.onSelectRefBadge = onSelectRefBadge
        self.onSelectCommit = onSelectCommit
    }

    public var body: some View {
        ScrollView {
            ZStack(alignment: .topLeading) {
                graphCanvas
                    .frame(width: graphWidth, height: canvasHeight)
                    .padding(.leading, 14)
                    .allowsHitTesting(false)

                VStack(spacing: 0) {
                    ForEach(layout.rows) { row in
                        rowContent(row)
                            .frame(height: rowHeight)
                            .contentShape(Rectangle())
                            .background(
                                rowBackground(for: row),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .onTapGesture {
                                onSelectCommit(row.commit)
                            }

                        Divider()
                            .background(GitScopeTheme.stroke.opacity(0.32))
                            .padding(.leading, graphWidth + 16)
                    }
                }
            }
            .padding(.vertical, 8)
            .padding(.trailing, 10)
        }
    }

    private var graphCanvas: some View {
        Canvas { context, size in
            let laneWidth: CGFloat = 18
            let originX: CGFloat = 16
            let rowIndexBySHA = Dictionary(uniqueKeysWithValues: layout.rows.enumerated().map { index, row in
                (row.commit.sha, index)
            })

            for edge in layout.edges {
                guard let fromIndex = rowIndexBySHA[edge.fromSHA],
                      let toIndex = rowIndexBySHA[edge.toSHA] else {
                    continue
                }

                let from = CGPoint(
                    x: laneX(edge.fromLane, originX: originX, laneWidth: laneWidth, width: size.width),
                    y: rowY(fromIndex)
                )
                let to = CGPoint(
                    x: laneX(edge.toLane, originX: originX, laneWidth: laneWidth, width: size.width),
                    y: rowY(toIndex)
                )

                var path = Path()
                path.move(to: from)
                if from.x == to.x {
                    path.addLine(to: to)
                } else {
                    let bendOut = min(from.y + rowHeight * 0.42, to.y)
                    let bendIn = max(to.y - rowHeight * 0.42, from.y)
                    path.addLine(to: CGPoint(x: from.x, y: bendOut))
                    path.addCurve(
                        to: CGPoint(x: to.x, y: bendIn),
                        control1: CGPoint(x: from.x, y: bendOut + rowHeight * 0.18),
                        control2: CGPoint(x: to.x, y: bendIn - rowHeight * 0.18)
                    )
                    path.addLine(to: to)
                }
                context.stroke(path, with: .color(edgeColor(for: edge).opacity(edgeIsHighlighted(edge) ? 0.92 : 0.54)), lineWidth: edgeIsHighlighted(edge) ? 3 : 2)
            }

            for (index, row) in layout.rows.enumerated() {
                let x = laneX(row.lane, originX: originX, laneWidth: laneWidth, width: size.width)
                let y = rowY(index)
                let glow = Path(ellipseIn: CGRect(x: x - 10, y: y - 10, width: 20, height: 20))
                context.fill(glow, with: .color(nodeColor(for: row).opacity(rowIsHighlighted(row) ? 0.40 : 0.20)))

                let node = Path(ellipseIn: CGRect(x: x - 5.5, y: y - 5.5, width: 11, height: 11))
                context.fill(node, with: .color(nodeColor(for: row)))
                context.stroke(node, with: .color(GitScopeTheme.ink.opacity(0.72)), lineWidth: 1)
            }
        }
    }

    private func rowContent(_ row: GraphRow) -> some View {
        HStack(spacing: 12) {
            Color.clear
                .frame(width: graphWidth)

            VStack(alignment: .leading, spacing: 5) {
                Text(row.commit.subject)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(GitScopeTheme.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)

                HStack(spacing: 8) {
                    Text(shortSHA(row.commit.sha))
                        .font(.caption.monospaced().weight(.medium))
                    Text(row.commit.authorName)
                        .font(.caption)
                        .lineLimit(1)
                }
                .foregroundStyle(GitScopeTheme.muted)

                badgeStrip(worktreeBadges: row.worktreeBadges, refBadges: row.refBadges)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
        }
        .padding(.horizontal, 10)
    }

    private func badgeStrip(worktreeBadges: [GraphBadge], refBadges: [GraphBadge]) -> some View {
        let visibleRefLimit = max(0, 4 - worktreeBadges.count)
        let visibleRefs = Array(refBadges.prefix(visibleRefLimit))
        let hiddenCount = refBadges.count - visibleRefs.count

        return HStack(spacing: 6) {
            ForEach(worktreeBadges) { badge in
                Button {
                    if let sourceID = badge.sourceID {
                        onSelectWorktreeID(sourceID)
                    }
                } label: {
                    StatusBadge(graphBadge: badge)
                }
                .buttonStyle(.plain)
                .help("Show worktree details")
            }

            ForEach(visibleRefs) { badge in
                Button {
                    onSelectRefBadge(badge)
                } label: {
                    StatusBadge(graphBadge: badge)
                        .overlay {
                            if refIsHighlighted(badge) {
                                Capsule()
                                    .stroke(Color.white.opacity(0.75), lineWidth: 1.5)
                            }
                        }
                }
                .buttonStyle(.plain)
                .disabled(!badgeIsSelectableRef(badge))
            }

            if hiddenCount > 0 {
                StatusBadge(label: "+\(hiddenCount)", style: .count)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var canvasHeight: CGFloat {
        CGFloat(layout.rows.count) * rowHeight
    }

    private func rowY(_ index: Int) -> CGFloat {
        CGFloat(index) * rowHeight + rowHeight / 2
    }

    private func laneX(_ lane: Int, originX: CGFloat, laneWidth: CGFloat, width: CGFloat) -> CGFloat {
        min(originX + CGFloat(lane) * laneWidth, width - 16)
    }

    private func edgeColor(for edge: GraphEdge) -> Color {
        if edgeIsHighlighted(edge) {
            return GitScopeTheme.worktree
        }
        return edge.fromLane == edge.toLane ? GitScopeTheme.branch : GitScopeTheme.active
    }

    private func nodeColor(for row: GraphRow) -> Color {
        if rowHasSelectedWorktree(row) {
            return GitScopeTheme.ink
        }
        if selectedBranchContext?.highlightedCommitSHAs.contains(row.commit.sha) == true {
            return GitScopeTheme.worktree
        }
        if row.worktreeBadges.contains(where: { $0.kind == .lockedWorktree }) {
            return GitScopeTheme.danger
        }
        if row.worktreeBadges.contains(where: { $0.kind == .dirtyWorktree }) {
            return GitScopeTheme.warning
        }
        if row.worktreeBadges.isEmpty {
            return GitScopeTheme.branch
        }
        return GitScopeTheme.worktree
    }

    private func edgeIsHighlighted(_ edge: GraphEdge) -> Bool {
        guard let highlightedCommitSHAs = selectedBranchContext?.highlightedCommitSHAs else { return false }
        return highlightedCommitSHAs.contains(edge.fromSHA) && highlightedCommitSHAs.contains(edge.toSHA)
    }

    private func rowHasSelectedWorktree(_ row: GraphRow) -> Bool {
        guard let selectedWorktreeID else { return false }
        return row.worktreeBadges.contains { $0.sourceID == selectedWorktreeID }
    }

    private func rowIsHighlighted(_ row: GraphRow) -> Bool {
        rowHasSelectedWorktree(row)
            || selectedBranchContext?.highlightedCommitSHAs.contains(row.commit.sha) == true
    }

    private func rowBackground(for row: GraphRow) -> Color {
        if rowHasSelectedWorktree(row) {
            return GitScopeTheme.worktree.opacity(0.12)
        }
        if selectedBranchContext?.highlightedCommitSHAs.contains(row.commit.sha) == true {
            return GitScopeTheme.activeSoft.opacity(0.42)
        }
        return Color.clear
    }

    private func refIsHighlighted(_ badge: GraphBadge) -> Bool {
        selectedBranchContext?.highlightedRefNames.contains(badge.label) == true
    }

    private func badgeIsSelectableRef(_ badge: GraphBadge) -> Bool {
        switch badge.kind {
        case .localBranch, .remoteBranch:
            true
        case .head, .tag, .otherRef, .worktree, .dirtyWorktree, .lockedWorktree, .detachedWorktree:
            false
        }
    }
}
