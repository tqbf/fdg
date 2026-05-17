import SwiftUI

/// The ForceGraph developer harness — a single-window macOS app for tweaking
/// and perfecting the library control against the real corpus.
@main
struct ForceGraphLabApp: App {
    var body: some Scene {
        WindowGroup("ForceGraph Lab") {
            LabContentView()
                .frame(minWidth: 900, minHeight: 620)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
    }
}
