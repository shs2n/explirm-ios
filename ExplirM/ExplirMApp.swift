import SwiftUI

@main
struct ExplirMApp: App {
    @StateObject private var player = PlayerManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(player)
                .preferredColorScheme(.light)
        }
    }
}
