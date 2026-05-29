import SwiftUI

public struct GlassPanel<Content: View>: View {
    public enum Tone {
        case sidebar
        case canvas
        case inspector
        case floating
    }

    private let content: Content
    private let tone: Tone

    public init(_ tone: Tone = .floating, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.tone = tone
    }

    public var body: some View {
        content
            .background(panelBackground)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: 1)
            )
            .shadow(color: .black.opacity(shadowOpacity), radius: 24, x: 0, y: 18)
    }

    @ViewBuilder
    private var panelBackground: some View {
        if #available(macOS 26.0, *) {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(tint)
                .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(tint)
            }
        }
    }

    private var cornerRadius: CGFloat {
        switch tone {
        case .canvas:
            22
        case .sidebar, .inspector, .floating:
            18
        }
    }

    private var tint: Color {
        switch tone {
        case .sidebar:
            GitScopeTheme.panelBase.opacity(0.82)
        case .canvas:
            GitScopeTheme.field.opacity(0.92)
        case .inspector:
            GitScopeTheme.panelBase.opacity(0.86)
        case .floating:
            GitScopeTheme.panelRaised.opacity(0.78)
        }
    }

    private var strokeColor: Color {
        switch tone {
        case .canvas:
            GitScopeTheme.stroke.opacity(0.90)
        case .sidebar, .inspector:
            Color.white.opacity(0.105)
        case .floating:
            Color.white.opacity(0.14)
        }
    }

    private var shadowOpacity: Double {
        tone == .canvas ? 0.34 : 0.24
    }
}
