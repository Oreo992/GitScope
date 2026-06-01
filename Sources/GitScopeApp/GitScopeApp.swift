import AppKit
import SwiftUI

@main
struct GitScopeApp: App {
    @NSApplicationDelegateAdaptor(GitScopeAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup(id: "main") {
            AppRootView()
                .background(WindowChromeConfigurator())
                .background(WindowReopenBridge())
                .frame(minWidth: 920, maxWidth: .infinity, minHeight: 620, maxHeight: .infinity)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1240, height: 760)
    }
}

@MainActor
private final class GitScopeAppDelegate: NSObject, NSApplicationDelegate {
    static var openMainWindow: (() -> Void)?

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag else { return true }
        Self.openMainWindow?()
        return false
    }
}

private struct WindowReopenBridge: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Color.clear
            .onAppear {
                GitScopeAppDelegate.openMainWindow = {
                    openWindow(id: "main")
                }
            }
    }
}

private struct WindowChromeConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configure(window: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configure(window: nsView.window)
        }
    }

    private func configure(window: NSWindow?) {
        guard let window else { return }
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isOpaque = false
    }
}
