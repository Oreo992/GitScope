import SwiftUI

@main
struct GitScopeApp: App {
    var body: some Scene {
        WindowGroup {
            AppRootView()
                .frame(minWidth: 1120, minHeight: 720)
        }
        .windowStyle(.hiddenTitleBar)
    }
}
