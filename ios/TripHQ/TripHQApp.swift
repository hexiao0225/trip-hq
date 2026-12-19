import SwiftUI

@main
struct TripHQApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(.ink)
                .foregroundStyle(Color.ink)
        }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase

    var body: some View {
        if store.signedIn {
            TabView {
                TimelineScreen().tabItem { Label("Trip", systemImage: "map") }
                ReviewScreen().tabItem { Label("Review", systemImage: "tray") }
                    .badge(store.snapshot?.pending.count ?? 0)
            }
            .onChange(of: phase, initial: true) { _, now in
                if now == .active { Task { await store.refresh() } }
            }
        } else {
            LoginScreen()
        }
    }
}
