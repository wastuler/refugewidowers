import SwiftUI

@main
struct RefugeWidowersApp: App {
    @State private var store = CommunityStore()

    init() {
        Theme.configureAppearance()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Theme.ember)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack { HomeView() }
                .tabItem { Label("Basecamp", systemImage: "tent.fill") }

            NavigationStack { EventsListView() }
                .tabItem { Label("Events", systemImage: "calendar") }

            NavigationStack { CommunityBoardView() }
                .tabItem { Label("Community", systemImage: "bubble.left.and.bubble.right.fill") }

            NavigationStack { GroupLocatorView() }
                .tabItem { Label("Groups", systemImage: "map.fill") }

            NavigationStack { ProfileView() }
                .tabItem { Label("Profile", systemImage: "person.crop.circle.fill") }
        }
    }
}
