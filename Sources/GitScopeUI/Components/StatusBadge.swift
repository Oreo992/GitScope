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
            BadgePalette(background: Color(red: 0.20, green: 0.26, blue: 0.78))
        case .localBranch:
            BadgePalette(background: Color(red: 0.06, green: 0.31, blue: 0.72))
        case .remoteBranch:
            BadgePalette(background: Color(red: 0.38, green: 0.17, blue: 0.67))
        case .tag:
            BadgePalette(background: Color(red: 0.03, green: 0.42, blue: 0.22))
        case .otherRef:
            BadgePalette(background: Color(red: 0.02, green: 0.38, blue: 0.45))
        case .cleanWorktree:
            BadgePalette(background: Color(red: 0.02, green: 0.43, blue: 0.39))
        case .dirtyWorktree:
            BadgePalette(background: Color(red: 0.70, green: 0.28, blue: 0.02))
        case .lockedWorktree:
            BadgePalette(background: Color(red: 0.62, green: 0.07, blue: 0.10))
        case .detachedWorktree:
            BadgePalette(background: Color(red: 0.26, green: 0.30, blue: 0.36))
        case .ahead:
            BadgePalette(background: Color(red: 0.05, green: 0.28, blue: 0.62))
        case .behind:
            BadgePalette(background: Color(red: 0.34, green: 0.15, blue: 0.58))
        case .count:
            BadgePalette(background: Color(red: 0.23, green: 0.26, blue: 0.32))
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
        }
    }
}
