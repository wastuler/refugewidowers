import SwiftUI

@main
struct RefugeWidowersApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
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
    enum Tab: String, CaseIterable { case refuge, events, community, profile }

    /// Kept in AppStorage so switching styles (which rebuilds the tree) stays on this tab.
    @AppStorage("selectedTab") private var selectedTab = Tab.refuge.rawValue
    @State private var push = PushManager.shared
    @State private var showInbox = false

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { HomeView().navigationBarTitleDisplayMode(.inline).memberProfileDestination() }
                .tabItem { Label("Refuge", image: "RefugeMark") }
                .badge(store.unreadCount)
                .tag(Tab.refuge.rawValue)

            NavigationStack { EventsListView().navigationBarTitleDisplayMode(.inline).memberProfileDestination() }
                .tabItem { Label("Events", systemImage: "calendar") }
                .tag(Tab.events.rawValue)

            NavigationStack { CommunityBoardView().navigationBarTitleDisplayMode(.inline).memberProfileDestination() }
                .tabItem { Label("Community", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(Tab.community.rawValue)

            NavigationStack { ProfileView().navigationBarTitleDisplayMode(.inline).memberProfileDestination() }
                .tabItem { Label("Profile", systemImage: "person.crop.circle.fill") }
                .tag(Tab.profile.rawValue)
        }
        .onAppear {
            if Tab(rawValue: selectedTab) == nil { selectedTab = Tab.refuge.rawValue }
            push.setBadge(store.unreadCount)
            if push.openInboxRequested { openInboxFromNotification() }
        }
        // App-icon badge follows the unread count.
        .onChange(of: store.unreadCount) { _, count in push.setBadge(count) }
        // Tapping a message notification opens the Inbox.
        .onChange(of: push.openInboxRequested) { _, requested in
            if requested { openInboxFromNotification() }
        }
        .sheet(isPresented: $showInbox) {
            NavigationStack {
                InboxView()
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Done") { showInbox = false } }
                    }
            }
        }
    }

    private func openInboxFromNotification() {
        push.openInboxRequested = false
        selectedTab = Tab.refuge.rawValue
        showInbox = true
    }
}

extension View {
    /// Lets any screen in this navigation stack open a member's profile (MemberRoute).
    func memberProfileDestination() -> some View {
        navigationDestination(for: MemberRoute.self) { route in MemberProfileView(route: route) }
    }
}
