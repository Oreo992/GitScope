import GitScopeCore
import SwiftUI

public struct CommitGraphView: View {
    private let layout: GraphLayout
    private let onSelectCommit: (CommitNode) -> Void

    public init(layout: GraphLayout, onSelectCommit: @escaping (CommitNode) -> Void) {
        self.layout = layout
        self.onSelectCommit = onSelectCommit
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(layout.rows) { row in
                    Button {
                        onSelectCommit(row.commit)
                    } label: {
                        HStack(spacing: 12) {
                            graphCell(row: row)
                                .frame(width: 100, height: 42)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(row.commit.subject)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)

                                HStack(spacing: 8) {
                                    Text(shortSHA(row.commit.sha))
                                        .font(.caption.monospaced().weight(.medium))
                                    Text(row.commit.authorName)
                                        .font(.caption)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            badgeStrip(row.refBadges + row.worktreeBadges)
                        }
                        .padding(.horizontal, 10)
                        .frame(minHeight: 50)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider()
                        .opacity(0.18)
                        .padding(.leading, 120)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func graphCell(row: GraphRow) -> some View {
        Canvas { context, size in
            let laneWidth: CGFloat = 18
            let originX: CGFloat = 16
            let x = min(originX + CGFloat(row.lane) * laneWidth, size.width - 16)
            let midY = size.height / 2

            var vertical = Path()
            vertical.move(to: CGPoint(x: x, y: 0))
            vertical.addLine(to: CGPoint(x: x, y: size.height))
            context.stroke(vertical, with: .color(.blue.opacity(0.55)), lineWidth: 2)

            for edge in layout.edges where edge.fromSHA == row.commit.sha {
                let targetX = min(originX + CGFloat(edge.toLane) * laneWidth, size.width - 16)
                guard targetX != x else { continue }

                var curve = Path()
                curve.move(to: CGPoint(x: x, y: midY))
                curve.addCurve(
                    to: CGPoint(x: targetX, y: size.height),
                    control1: CGPoint(x: x, y: size.height * 0.72),
                    control2: CGPoint(x: targetX, y: size.height * 0.72)
                )
                context.stroke(curve, with: .color(.cyan.opacity(0.45)), lineWidth: 1.5)
            }

            let glow = Path(ellipseIn: CGRect(x: x - 8, y: midY - 8, width: 16, height: 16))
            context.fill(glow, with: .color(nodeColor(for: row).opacity(0.22)))

            let node = Path(ellipseIn: CGRect(x: x - 5, y: midY - 5, width: 10, height: 10))
            context.fill(node, with: .color(nodeColor(for: row)))
            context.stroke(node, with: .color(.white.opacity(0.7)), lineWidth: 1)
        }
    }

    private func badgeStrip(_ badges: [GraphBadge]) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(badges.prefix(4))) { badge in
                StatusBadge(graphBadge: badge)
            }

            if badges.count > 4 {
                StatusBadge(label: "+\(badges.count - 4)", tint: .secondary)
            }
        }
        .frame(maxWidth: 300, alignment: .trailing)
    }

    private func nodeColor(for row: GraphRow) -> Color {
        if row.worktreeBadges.contains(where: { $0.kind == .lockedWorktree }) {
            return .red
        }
        if row.worktreeBadges.contains(where: { $0.kind == .dirtyWorktree }) {
            return .orange
        }
        if row.worktreeBadges.isEmpty {
            return .blue
        }
        return .teal
    }
}
