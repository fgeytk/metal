import SwiftUI

@main
struct SunsetParadiseApp: App {
    var body: some Scene {
        WindowGroup {
            MetalView()
                .ignoresSafeArea()
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}
