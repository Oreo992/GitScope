import GitScopeCore
import SwiftUI

public struct StatusBadge: View {
    private let label: String
    private let tint: Color
    private let foreground: Color

    public init(label: String, tint: Color, foreground: Color = .white) {
        self.label = label
        self.tint = tint
        self.foreground = foreground
    }

    public var body: some View {
        Text(label)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .foregroundStyle(foreground)
            .background(tint.opacity(0.82), in: Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.24), lineWidth: 1)
            )
            .frame(maxWidth: 180)
    }
}

public extension StatusBadge {
    init(graphBadge: GraphBadge) {
        self.init(label: graphBadge.label, tint: graphBadge.kind.tint)
    }
}

private extension GraphBadge.Kind {
    var tint: Color {
        switch self {
        case .head:
            .indigo
        case .localBranch:
            .blue
        case .remoteBranch:
            .purple
        case .tag:
            .green
        case .otherRef:
            .cyan
        case .worktree:
            .teal
        case .dirtyWorktree:
            .orange
        case .lockedWorktree:
            .red
        case .detachedWorktree:
            .gray
        }
    }
}
