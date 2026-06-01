import GitScopeCore
import SwiftUI

public struct StatusBadge: View {
    public enum Style {
        case head
        case localBranch
        case remoteBranch
        case tag
        case otherRef
        case cleanWorktree
        case dirtyWorktree
        case lockedWorktree
        case detachedWorktree
        case prunableWorktree
        case ahead
        case behind
        case count
    }

    private let label: String
    private let background: Color
    private let foreground: Color
    private let stroke: Color

    public init(label: String, style: Style) {
        self.init(label: label, palette: style.palette)
    }

    private init(label: String, palette: BadgePalette) {
        self.label = label
        self.background = palette.background
        self.foreground = palette.foreground
        self.stroke = palette.stroke
    }

    public var body: some View {
        Text(label)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .foregroundStyle(foreground)
            .background(
                Capsule()
                    .fill(background)
                    .overlay(Capsule().fill(Color.black.opacity(0.18)))
            )
            .overlay(
                Capsule()
                    .stroke(stroke, lineWidth: 1)
            )
            .frame(maxWidth: 132)
    }
}

public extension StatusBadge {
    init(graphBadge: GraphBadge) {
        self.init(label: graphBadge.label, palette: graphBadge.kind.style.palette)
    }
}

private struct BadgePalette {
    var background: Color
    var foreground: Color = .white
    var stroke: Color = .white.opacity(0.26)
}

private extension StatusBadge.Style {
    var palette: BadgePalette {
        switch self {
        case .head:
            BadgePalette(background: Color(red: 0.20, green: 0.28, blue: 0.72))
        case .localBranch:
            BadgePalette(background: GitScopeTheme.branch)
        case .remoteBranch:
            BadgePalette(background: GitScopeTheme.remote)
        case .tag:
            BadgePalette(background: Color(red: 0.18, green: 0.48, blue: 0.26))
        case .otherRef:
            BadgePalette(background: Color(red: 0.12, green: 0.38, blue: 0.45))
        case .cleanWorktree:
            BadgePalette(background: GitScopeTheme.worktree)
        case .dirtyWorktree:
            BadgePalette(background: GitScopeTheme.warning)
        case .lockedWorktree:
            BadgePalette(background: GitScopeTheme.danger)
        case .detachedWorktree:
            BadgePalette(background: Color(red: 0.31, green: 0.35, blue: 0.42))
        case .prunableWorktree:
            BadgePalette(background: Color(red: 0.46, green: 0.31, blue: 0.20))
        case .ahead:
            BadgePalette(background: Color(red: 0.12, green: 0.42, blue: 0.82))
        case .behind:
            BadgePalette(background: Color(red: 0.47, green: 0.28, blue: 0.74))
        case .count:
            BadgePalette(background: Color(red: 0.22, green: 0.26, blue: 0.31))
        }
    }
}

private extension GraphBadge.Kind {
    var style: StatusBadge.Style {
        switch self {
        case .head:
            .head
        case .localBranch:
            .localBranch
        case .remoteBranch:
            .remoteBranch
        case .tag:
            .tag
        case .otherRef:
            .otherRef
        case .worktree:
            .cleanWorktree
        case .dirtyWorktree:
            .dirtyWorktree
        case .lockedWorktree:
            .lockedWorktree
        case .detachedWorktree:
            .detachedWorktree
        case .prunableWorktree:
            .prunableWorktree
        }
    }
}
