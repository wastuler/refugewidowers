import SwiftUI

@main
struct RefugeWidowersApp: App {
    @State private var store = CommunityStore()
    @AppStorage(AppStyle.storageKey) private var styleRaw = AppStyle.refuge.rawValue

    var body: some Scene {
        WindowGroup {
            ThemedRoot(style: AppStyle(rawValue: styleRaw) ?? .refuge)
                .environment(store)
        }
    }
}

/// Applies the chosen style sheet, then rebuilds the whole view tree with `.id` so every
/// screen, nav bar and tab bar picks up the new colors and type.
struct ThemedRoot: View {
    let style: AppStyle

    init(style: AppStyle) {
        self.style = style
        Theme.apply(style)
    }

    var body: some View {
        RootView()
            .id(style)
            .preferredColorScheme(Theme.sheet.colorScheme)
            .tint(Theme.ember)
    }
}

struct RootView: View {
    @Environment(CommunityStore.self) private var store
    enum Tab: String, CaseIterable { case basecamp, events, media, community, profile }

    /// Kept in AppStorage so switching styles (which rebuilds the tree) stays on this tab.
    @AppStorage("selectedTab") private var selectedTab = Tab.basecamp.rawValue

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { HomeView() }
                .tabItem { Label("Basecamp", image: "RefugeMark") }
                .badge(store.unreadCount)
                .tag(Tab.basecamp.rawValue)

            NavigationStack { EventsListView() }
                .tabItem { Label("Events", systemImage: "calendar") }
                .tag(Tab.events.rawValue)

            NavigationStack { MediaView() }
                .tabItem { Label("Media", systemImage: "play.rectangle.on.rectangle.fill") }
                .tag(Tab.media.rawValue)

            NavigationStack { CommunityBoardView() }
                .tabItem { Label("Community", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(Tab.community.rawValue)

            NavigationStack { ProfileView() }
                .tabItem { Label("Profile", systemImage: "person.crop.circle.fill") }
                .tag(Tab.profile.rawValue)
        }
        .onAppear {
            if Tab(rawValue: selectedTab) == nil { selectedTab = Tab.basecamp.rawValue }
        }
    }
}
