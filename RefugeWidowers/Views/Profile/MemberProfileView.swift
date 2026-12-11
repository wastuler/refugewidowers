import SwiftUI

/// Navigation value for opening a member's public profile.
struct MemberRoute: Hashable {
    let uid: String
    let name: String
}

/// Makes an author's photo or name open his profile. `enabled: false` where the view
/// already sits inside another button (e.g. a post card on the Refuge tab).
struct MemberLink<Label: View>: View {
    let uid: String
    let name: String
    var enabled = true
    @ViewBuilder let label: () -> Label

    var body: some View {
        if enabled && !uid.isEmpty {
            NavigationLink(value: MemberRoute(uid: uid, name: name)) { label() }
                .buttonStyle(.plain)
                .accessibilityHint("Opens \(name)'s profile")
        } else {
            label()
        }
    }
}

/// Another member's public profile: what he chose to share, his tags and his recent posts.
struct MemberProfileView: View {
    @Environment(CommunityStore.self) private var store
    let route: MemberRoute

    @State private var profile: UserProfile?
    @State private var loading = true
    @State private var confirmBlock = false

    private var isTeam: Bool { route.uid == SystemAuthor.id }
    private var isMe: Bool { store.isMine(route.uid) }
    private var posts: [CommunityPost] { store.visiblePosts.filter { $0.authorID == route.uid } }
    private var isBlocked: Bool { store.blockedAuthors.contains(route.uid) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isTeam {
                    teamCard
                } else if let profile {
                    card(profile)
                } else if loading {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
                } else {
                    VStack(spacing: 10) {
                        AvatarView(name: route.name, imageData: store.avatarData(for: route.uid), size: 90)
                        Text(route.name.themedCase).font(Theme.heading(26))
                        AuthorTags(roles: store.roles(for: route.uid), season: nil)
                        Text(store.isOnline ? "This member's profile isn't available."
                                            : "Profiles of other members appear once the app is connected to Firebase.")
                            .font(.subheadline).foregroundStyle(Theme.canvasDim)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .ruggedCard()
                }

                if !posts.isEmpty {
                    SectionHeader(isTeam ? "Posts" : "Recent Posts")
                    ForEach(posts.prefix(10)) { post in
                        NavigationLink { PostDetailView(postID: post.id) } label: {
                            PostCard(post: post, compact: true)
                        }
                        .buttonStyle(.plain)
                    }
                }

                actions
            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle(isMe ? "My Profile" : route.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .confirmationDialog("Block \(route.name)?", isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Block", role: .destructive) { store.block(route.uid) }
        } message: {
            Text("You won't see his posts anymore. He won't be told.")
        }
    }

    private func load() async {
        if isTeam { loading = false; return }
        profile = await store.loadMember(route.uid)
        loading = false
    }

    // MARK: Cards

    private func card(_ p: UserProfile) -> some View {
        VStack(spacing: 14) {
            AvatarView(name: p.fullName, imageData: store.avatarData(for: p.id), size: 104)
            VStack(spacing: 4) {
                Text(p.fullName.themedCase).font(Theme.heading(28)).multilineTextAlignment(.center)
                if !p.locationText.isEmpty {
                    Label(p.locationText, systemImage: "mappin.and.ellipse")
                        .font(.subheadline).foregroundStyle(Theme.canvasDim)
                }
                RoleTags(roles: store.roles(for: p.id), compact: false).padding(.top, 4)
                if p.retreatSeason != nil || p.isMilitaryOrFirstResponder {
                    HStack(spacing: 6) {
                        if let s = p.retreatSeason { PatchBadge(text: RetreatSeason.label(s), icon: RetreatSeason.icon) }
                        if p.isMilitaryOrFirstResponder { PatchBadge(text: "Military / First Responder", icon: "star.fill") }
                    }
                    .padding(.top, 4)
                }
            }

            if !p.occupation.isEmpty || !p.church.isEmpty || !p.socialMedia.isEmpty || p.isRemarried {
                VStack(alignment: .leading, spacing: 8) {
                    if let remarried = p.remarriageText { InfoRow(icon: "heart.fill", text: remarried) }
                    if !p.occupation.isEmpty { InfoRow(icon: "briefcase.fill", text: p.occupation) }
                    if !p.church.isEmpty { InfoRow(icon: "building.columns.fill", text: p.church) }
                    if !p.socialMedia.isEmpty,
                       let url = URL(string: p.socialMedia.hasPrefix("http") ? p.socialMedia : "https://\(p.socialMedia)") {
                        Link(destination: url) { InfoRow(icon: "link", text: p.socialMedia) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 10) {
                stat(p.yearWidowed.map(String.init) ?? "—", "Widowed")
                stat("\(p.childrenAtHome)", "Kids at home")
                stat("\(posts.count)", "Posts")
            }

            if !p.bio.isEmpty {
                Text(p.bio).font(Theme.reading).frame(maxWidth: .infinity, alignment: .leading)
            }

            Text("Member since \(p.joined.formatted(.dateTime.month(.wide).year()))")
                .font(.caption).foregroundStyle(Theme.stone)
        }
        .frame(maxWidth: .infinity)
        .ruggedCard()
    }

    private var teamCard: some View {
        VStack(spacing: 12) {
            AvatarView(name: SystemAuthor.name, imageData: store.avatarData(for: SystemAuthor.id), size: 104)
            Text(SystemAuthor.name.themedCase).font(Theme.heading(28))
            Text("Official announcements and encouragement from the Refuge Widowers ministry team.")
                .font(.subheadline).foregroundStyle(Theme.canvasDim)
                .multilineTextAlignment(.center)
            NavigationLink { WhoWeAreView() } label: {
                Label("Who We Are", systemImage: "info.circle.fill")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .ruggedCard()
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.heading(24)).foregroundStyle(Theme.ember)
            Text(label.themedCase).font(Theme.label(10)).foregroundStyle(Theme.canvasDim)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.pineDeep.opacity(0.7)))
    }

    // MARK: Actions

    @ViewBuilder
    private var actions: some View {
        if !isMe && !isTeam {
            if store.isAdmin, let profile {
                NavigationLink {
                    MemberAdminDetailView(member: profile,
                                          isAdmin: store.roles(for: profile.id).contains(.admin),
                                          isBanned: false, onChange: {})
                } label: {
                    Label("Manage Member", systemImage: "shield.lefthalf.filled")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            if isBlocked {
                Text("You've blocked this member.")
                    .font(.caption).foregroundStyle(Theme.canvasDim)
                    .frame(maxWidth: .infinity)
            } else {
                Button(role: .destructive) { confirmBlock = true } label: {
                    Label("Block \(route.name)", systemImage: "hand.raised")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }
}
