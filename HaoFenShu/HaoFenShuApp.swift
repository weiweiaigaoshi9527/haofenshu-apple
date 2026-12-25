import SwiftUI

@main
struct HaoFenShuApp: App {

    @StateObject private var app = AppState()

    var body: some Scene {
#if os(macOS)
        WindowGroup {
            RootView()
                .environmentObject(app)
                .frame(minWidth: 1000, minHeight: 660)
        }
        .defaultSize(width: 1220, height: 820)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
#else
        WindowGroup {
            RootView()
                .environmentObject(app)
        }
#endif
    }
}
