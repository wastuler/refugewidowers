import SwiftUI

// MARK: - Board

struct CommunityBoardView: View {
    @Environment(CommunityStore.self) private var store
    @State private var filter: PostCategory? = nil
    @State private var openPost: UUID?
    @State private var showComposer = false
    @State private var showProfileEditor = false

    private var posts: [CommunityPost] {
        store.visiblePosts.filter { filter == nil || $0.category == filter }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if !store.hasProfile {
                    profilePrompt
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(title: "All", isOn: filter == nil) { filter = nil }
                        ForEach(PostCategory.allCases) { cat in
                            Chip(title: cat.title, icon: cat.icon, isOn: filter == cat) { filter = cat }
                        }
                    }
                }

                if posts.isEmpty {
                    EmptyStateView(icon: "flame", title: "Quiet around the fire",
                                   message: "Be the first to post in this category.")
                }

                ForEach(posts) { post in
                    PostCard(post: post, linksAuthor: true)
                        .contentShape(Rectangle())
                        .onTapGesture { openPost = post.id }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { openPost = post.id }
                }
            }
            .padding()
        }
        .appScreen()
        .navigationTitle("Community")
        .navigationDestination(item: $openPost) { id in PostDetailView(postID: id) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if store.hasProfile { showComposer = true } else { showProfileEditor = true }
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("New post")
            }
        }
        .sheet(isPresented: $showComposer) { NewPostView() }
        .sheet(isPresented: $showProfileEditor) { ProfileEditorView() }
    }

    private var profilePrompt: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pull Up a Chair").font(Theme.heading(20))
            Text("Create a profile to post, reply and pray with your brothers. Reading is open to everyone.")
                .font(.subheadline).foregroundStyle(Theme.secondaryText)
            Button("Create Profile") { showProfileEditor = true }
                .buttonStyle(PrimaryButtonStyle())
        }
        .cardStyle(fill: Theme.highlight.opacity(0.5))
    }
}

// MARK: - Post card

struct PostCard: View {
    @Environment(CommunityStore.self) private var store
    let post: CommunityPost
    var compact: Bool = false
    /// Tapping the photo or name opens the author's profile. Off when the whole card is a link.
    var linksAuthor: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                MemberLink(uid: post.authorID, name: post.authorName, enabled: linksAuthor) {
                    HStack(alignment: .top, spacing: 10) {
                        AvatarView(name: post.authorName,
                                   imageData: store.avatarData(for: post.authorID),
                                   size: 36)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(post.authorName)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            AuthorTags(roles: store.roles(for: post.authorID), season: post.authorSeason)
                            Text([post.authorLocation, DateText.relative(post.date)].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.caption).foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                        }
                    }
                }
                .layoutPriority(1)
                Spacer(minLength: 4)
                PatchBadge(text: post.category.title, icon: post.category.icon)
            }

            Text(post.title).font(.headline)
            let shownBody = LinkDetector.removingFirstLink(post.body)
            if !shownBody.isEmpty {
                Text(shownBody)
                    .font(.subheadline)
                    .foregroundStyle(Theme.text.opacity(0.85))
                    .lineLimit(compact ? 2 : 4)
            }
            if let url = LinkDetector.firstURL(in: post.body) {
                LinkPreviewCard(url: url, interactive: false, compact: compact)
            }

            HStack(spacing: 18) {
                Label("\(post.prayingIDs.count) praying", systemImage: store.isPraying(post) ? "hands.sparkles.fill" : "hands.sparkles")
                Label("\(post.replies.count)", systemImage: "bubble.left")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.secondaryText)
        }
        .cardStyle(padding: 14)
    }
}

// MARK: - Post detail

struct PostDetailView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let postID: UUID

    @State private var replyText = ""
    @State private var showProfileEditor = false
    @State private var confirmBlock = false
    @FocusState private var replyFocused: Bool

    private var post: CommunityPost? { store.post(id: postID) }

    var body: some View {
        Group {
            if let post {
                content(post)
            } else {
                EmptyStateView(icon: "trash", title: "Post removed", message: "This post is no longer available.")
            }
        }
        .appScreen()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showProfileEditor) { ProfileEditorView() }
    }

    private func content(_ post: CommunityPost) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    MemberLink(uid: post.authorID, name: post.authorName) {
                        HStack(spacing: 12) {
                            AvatarView(name: post.authorName,
                                       imageData: store.avatarData(for: post.authorID),
                                       size: 48)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(post.authorName).font(.headline).lineLimit(1)
                                AuthorTags(roles: store.roles(for: post.authorID), season: post.authorSeason)
                                Text([post.authorLocation, post.date.formatted(date: .abbreviated, time: .shortened)]
                                        .filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .layoutPriority(1)
                    Spacer()
                    moderationMenu(post)
                }

                PatchBadge(text: post.category.title, icon: post.category.icon)
                Text(post.title).font(Theme.heading(26))
                let detailBody = LinkDetector.removingLinks(post.body)
                if !detailBody.isEmpty {
                    Text(detailBody)
                        .font(Theme.reading)
                        .textSelection(.enabled)
                }
                ForEach(LinkDetector.urls(in: post.body), id: \.self) { url in
                    LinkPreviewCard(url: url)
                }

                Button {
                    if store.hasProfile { store.togglePraying(post.id) } else { showProfileEditor = true }
                } label: {
                    Label(store.isPraying(post) ? "Praying · \(post.prayingIDs.count)" : "I'm Praying · \(post.prayingIDs.count)",
                          systemImage: store.isPraying(post) ? "hands.sparkles.fill" : "hands.sparkles")
                }
                .buttonStyle(SecondaryButtonStyle())

                SectionHeader("Replies (\(post.replies.count))")
                if post.replies.isEmpty {
                    Text("No replies yet. Be the brother who answers.")
                        .font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
                ForEach(post.replies) { reply in
                    HStack(alignment: .top, spacing: 10) {
                        MemberLink(uid: reply.authorID, name: reply.authorName) {
                            AvatarView(name: reply.authorName,
                                       imageData: store.avatarData(for: reply.authorID),
                                       size: 30)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                MemberLink(uid: reply.authorID, name: reply.authorName) {
                                    Text(reply.authorName).font(.subheadline.weight(.semibold)).lineLimit(1)
                                }
                                RoleTags(roles: store.roles(for: reply.authorID))
                                Spacer()
                                Text(DateText.relative(reply.date)).font(.caption2).foregroundStyle(Theme.secondaryText)
                            }
                            let replyText = LinkDetector.removingFirstLink(reply.body)
                            if !replyText.isEmpty {
                                Text(LinkDetector.linkified(replyText)).font(.subheadline)
                            }
                            if let url = LinkDetector.firstURL(in: reply.body) {
                                LinkPreviewCard(url: url, compact: true)
                            }
                        }
                    }
                    .cardStyle(padding: 12)
                    .contextMenu {
                        if store.canModerate(reply.authorID) {
                            Button("Delete Reply", systemImage: "trash", role: .destructive) {
                                store.deleteReply(reply.id, from: post.id)
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) { replyBar(post) }
    }

    @ViewBuilder
    private func replyBar(_ post: CommunityPost) -> some View {
        Group {
            if store.hasProfile {
                HStack(alignment: .bottom, spacing: 10) {
                    TextField("Write a reply…", text: $replyText, axis: .vertical)
                        .lineLimit(1...5)
                        .focused($replyFocused)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
                    Button {
                        store.reply(to: post.id, body: replyText)
                        replyText = ""
                        replyFocused = false
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .font(.title3)
                            .padding(10)
                            .background(Circle().fill(Theme.accent))
                            .foregroundStyle(Theme.onAccent)
                    }
                    .disabled(replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            } else {
                Button("Create a Profile to Reply") { showProfileEditor = true }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Theme.secondaryBackground)
    }

    private func moderationMenu(_ post: CommunityPost) -> some View {
        Menu {
            if store.canModerate(post.authorID) {
                Button(store.isMine(post.authorID) ? "Delete Post" : "Delete Post (Admin)",
                       systemImage: "trash", role: .destructive) {
                    store.deletePost(post.id)
                    dismiss()
                }
            }
            if !store.isMine(post.authorID) {
                Button("Report Post", systemImage: "flag") {
                    store.report(post.id)
                    dismiss()
                }
                if post.authorID != SystemAuthor.id {
                    Button("Block \(post.authorName)", systemImage: "hand.raised", role: .destructive) {
                        confirmBlock = true
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle").font(.title3)
        }
        .confirmationDialog("Block \(post.authorName)?", isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                store.block(post.authorID)
                dismiss()
            }
        } message: {
            Text("You won't see posts from this member anymore.")
        }
    }
}

// MARK: - Composer

struct NewPostView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var category: PostCategory = .encouragement
    @State private var title = ""
    @State private var bodyText = ""
    @State private var postAsTeam = false

    private var canPost: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty &&
        !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Category") {
                    Picker("Category", selection: $category) {
                        ForEach(PostCategory.allCases) { cat in
                            Label(cat.title, systemImage: cat.icon).tag(cat)
                        }
                    }
                }
                .listRowBackground(Theme.card)

                Section("Post") {
                    TextField("Title", text: $title)
                    TextField("What's on your heart?", text: $bodyText, axis: .vertical)
                        .lineLimit(6...14)
                }
                .listRowBackground(Theme.card)

                if store.isAdmin {
                    Section {
                        Toggle("Post as Refuge Team (announcement)", isOn: $postAsTeam)
                    }
                    .listRowBackground(Theme.card)
                }

                Section {
                    Text("Posting as \(postAsTeam ? SystemAuthor.name : (store.profile?.fullName ?? "")) · Keep it honest, kind and confidential.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
                .listRowBackground(Color.clear)
            }
            .appScreen()
            .navigationTitle("New Post")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") {
                        store.addPost(category: category, title: title, body: bodyText, asTeam: postAsTeam)
                        dismiss()
                    }
                    .bold()
                    .disabled(!canPost)
                }
            }
        }
    }
}

/// Small "S6" style tag shown next to a retreat alumnus's name (both styles).
struct SeasonTag: View {
    let season: Int

    var body: some View {
        Text("S\(season)")
            .lineLimit(1)
            .fixedSize()
            .font(Theme.label(10))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(Theme.onAccent)
            .background(Capsule().fill(Theme.accent))
            .accessibilityLabel(RetreatSeason.label(season))
    }
}

/// Role tags plus Season tag on one line under a name. Hidden when there are none.
struct AuthorTags: View {
    let roles: [MemberRole]
    let season: Int?

    var body: some View {
        if !roles.isEmpty || season != nil {
            HStack(spacing: 4) {
                RoleTags(roles: roles)
                if let season { SeasonTag(season: season) }
            }
            .fixedSize()
        }
    }
}
