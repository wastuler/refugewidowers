import SwiftUI
import PhotosUI

/// Private area for each retreat: photos, highlights and a group message thread.
struct RetreatSpaceView: View {
    @Environment(CommunityStore.self) private var store
    let retreat: Retreat

    enum Tab: String, CaseIterable, Identifiable {
        case photos = "Photos", highlights = "Highlights", messages = "Messages"
        var id: String { rawValue }
    }

    @State private var tab: Tab = .photos

    var body: some View {
        Group {
            if store.isUnlocked(retreat) {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(retreat.season) · \(retreat.venue)")
                                    .font(Theme.heading(20))
                                Text(DateText.range(retreat.start, retreat.end))
                                    .font(.caption).foregroundStyle(Theme.secondaryText)
                            }
                            Spacer()
                            if store.isAdmin && !store.unlockedRetreats.contains(retreat.id) {
                                PatchBadge(text: "Admin view", icon: "shield.lefthalf.filled")
                            } else {
                                PatchBadge(text: "Private", icon: "lock.fill")
                            }
                        }
                        Picker("Section", selection: $tab) {
                            ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding()
                    .background(Theme.secondaryBackground)

                    switch tab {
                    case .photos: RetreatPhotosView(retreat: retreat)
                    case .highlights: RetreatHighlightsView(retreat: retreat)
                    case .messages: RetreatMessagesView(retreat: retreat)
                    }
                }
            } else {
                RetreatUnlockView(retreat: retreat)
            }
        }
        .appScreen()
        .navigationTitle("Retreat Refuge")
        .onAppear { store.openSpace(retreat) }
        .onChange(of: store.isUnlocked(retreat)) { _, _ in store.openSpace(retreat) }
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Unlock

struct RetreatUnlockView: View {
    @Environment(CommunityStore.self) private var store
    let retreat: Retreat

    @State private var code = ""
    @State private var failed = false
    @State private var isChecking = false

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 30)
                Text("Private Refuge").font(Theme.heading(28))
                Text("This space is only for the men who attended the \(retreat.season) retreat. Enter the access code your guide shared at the retreat.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)

                TextField("Access code", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(Theme.heading(22))
                    .multilineTextAlignment(.center)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(failed ? Theme.destructive : Theme.text.opacity(0.2), lineWidth: 1.5))
                    .onSubmit(tryUnlock)

                if failed {
                    Text("That code didn't work. Check with your retreat guide.")
                        .font(.caption).foregroundStyle(Theme.destructive)
                }

                Button(isChecking ? "Checking…" : "Unlock Refuge", action: tryUnlock)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isChecking || code.trimmingCharacters(in: .whitespaces).isEmpty)

                if !store.hasProfile {
                    Text("Tip: create a profile too, so you can post photos and messages once you're in.")
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(24)
        }
    }

    private func tryUnlock() {
        guard !isChecking else { return }
        isChecking = true
        Task {
            let ok = await store.unlock(retreat, code: code)
            withAnimation { failed = !ok }
            isChecking = false
        }
    }
}

// MARK: - Profile gate

/// Shows the content if the member has a profile, otherwise a button to create one.
struct RequireProfile<Content: View>: View {
    @Environment(CommunityStore.self) private var store
    @State private var showEditor = false
    let message: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        Group {
            if store.hasProfile {
                content()
            } else {
                Button(message) { showEditor = true }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .sheet(isPresented: $showEditor) { ProfileEditorView() }
    }
}

// MARK: - Photos

struct RetreatPhotosView: View {
    @Environment(CommunityStore.self) private var store
    let retreat: Retreat

    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isImporting = false
    @State private var viewing: RetreatPhoto?

    private let columns = [GridItem(.adaptive(minimum: 108), spacing: 4)]
    private var photos: [RetreatPhoto] { store.space(for: retreat.id).photos }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                RequireProfile(message: "Create Profile to Add Photos") {
                    PhotosPicker(selection: $pickerItems, maxSelectionCount: 12, matching: .images) {
                        Label(isImporting ? "Uploading…" : "Add Photos", systemImage: "camera.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isImporting)
                }

                if photos.isEmpty {
                    EmptyStateView(icon: "photo.on.rectangle.angled", title: "No photos yet",
                                   message: "Share the moments from the weekend – the lake, the fire, the brothers.")
                } else {
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(photos) { photo in
                            Button { viewing = photo } label: { PhotoThumb(photo: photo) }
                                .buttonStyle(.plain)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    Text("\(photos.count) photo\(photos.count == 1 ? "" : "s")")
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding()
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await importItems(items) }
        }
        .fullScreenCover(item: $viewing) { photo in
            PhotoViewer(photo: photo, retreatID: retreat.id)
        }
    }

    @MainActor
    private func importItems(_ items: [PhotosPickerItem]) async {
        isImporting = true
        var datas: [Data] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self) {
                datas.append(data)
            }
        }
        await store.addPhotos(datas, caption: "", to: retreat.id)
        pickerItems = []
        isImporting = false
    }
}

struct PhotoThumb: View {
    @Environment(CommunityStore.self) private var store
    let photo: RetreatPhoto

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = store.image(for: photo) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Theme.card.overlay { Image(systemName: "photo").foregroundStyle(Theme.secondaryText) }
                }
            }
            .clipped()
    }
}

struct PhotoViewer: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let photo: RetreatPhoto
    let retreatID: String

    @State private var confirmDelete = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image = store.image(for: photo) {
                Image(uiImage: image).resizable().scaledToFit()
            }
            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.headline).padding(12)
                            .background(Circle().fill(.black.opacity(0.5)))
                    }
                    Spacer()
                    if let image = store.image(for: photo) {
                        ShareLink(item: Image(uiImage: image),
                                  preview: SharePreview("Retreat photo", image: Image(uiImage: image))) {
                            Image(systemName: "square.and.arrow.up").font(.headline).padding(12)
                                .background(Circle().fill(.black.opacity(0.5)))
                        }
                    }
                    if store.canModerate(photo.authorID) {
                        Button { confirmDelete = true } label: {
                            Image(systemName: "trash").font(.headline).padding(12)
                                .background(Circle().fill(.black.opacity(0.5)))
                        }
                    }
                }
                .foregroundStyle(.white)
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    if !photo.caption.isEmpty { Text(photo.caption).font(.subheadline) }
                    Text("Shared by \(photo.authorName) · \(photo.date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
            }
            .padding(.horizontal)
        }
        .confirmationDialog("Delete this photo?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Photo", role: .destructive) {
                store.deletePhoto(photo, from: retreatID)
                dismiss()
            }
        }
    }
}

// MARK: - Highlights

struct RetreatHighlightsView: View {
    @Environment(CommunityStore.self) private var store
    let retreat: Retreat
    @State private var showComposer = false

    private var highlights: [RetreatHighlight] { store.space(for: retreat.id).highlights }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                RequireProfile(message: "Create Profile to Share a Highlight") {
                    Button { showComposer = true } label: {
                        Label("Share a Highlight", systemImage: "star.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }

                if highlights.isEmpty {
                    EmptyStateView(icon: "star", title: "No highlights yet",
                                   message: "What did God do this weekend? Share a moment you don't want to forget.")
                }

                ForEach(highlights) { h in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "star.fill").foregroundStyle(Theme.accent)
                            Text(h.title).font(Theme.heading(18))
                            Spacer()
                            if store.canModerate(h.authorID) {
                                Menu {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        store.deleteHighlight(h.id, from: retreat.id)
                                    }
                                } label: {
                                    Image(systemName: "ellipsis").padding(6)
                                }
                            }
                        }
                        let highlightText = LinkDetector.removingLinks(h.body)
                        if !highlightText.isEmpty {
                            Text(highlightText).font(Theme.reading)
                        }
                        ForEach(LinkDetector.urls(in: h.body), id: \.self) { url in
                            LinkPreviewCard(url: url)
                        }
                        HStack(spacing: 4) {
                            MemberLink(uid: h.authorID, name: h.authorName) {
                                Text(h.authorName).fontWeight(.semibold)
                            }
                            Text("· \(DateText.relative(h.date))")
                        }
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                    .cardStyle(fill: h.authorID == SystemAuthor.id ? Theme.highlight.opacity(0.5) : Theme.card)
                }
            }
            .padding()
        }
        .sheet(isPresented: $showComposer) {
            HighlightComposer(retreatID: retreat.id)
        }
    }
}

struct HighlightComposer: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let retreatID: String

    @State private var title = ""
    @State private var bodyText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Highlight") {
                    TextField("Title (e.g. Sunrise on the dock)", text: $title)
                    TextField("Tell the story…", text: $bodyText, axis: .vertical)
                        .lineLimit(5...12)
                }
                .listRowBackground(Theme.card)
            }
            .appScreen()
            .navigationTitle("New Highlight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Share") {
                        store.addHighlight(title: title, body: bodyText, to: retreatID)
                        dismiss()
                    }
                    .bold()
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty ||
                              bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Messages

struct RetreatMessagesView: View {
    @Environment(CommunityStore.self) private var store
    let retreat: Retreat

    @State private var draft = ""
    @FocusState private var focused: Bool

    private var messages: [RetreatMessage] { store.space(for: retreat.id).messages }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    if messages.isEmpty {
                        EmptyStateView(icon: "bubble.left.and.bubble.right", title: "Start the conversation",
                                       message: "Check in on your retreat brothers. How are you doing since the weekend?")
                    }
                    ForEach(messages) { message in
                        MessageBubble(message: message, isMine: store.isMine(message.authorID),
                                      avatar: store.avatarData(for: message.authorID),
                                      roles: store.roles(for: message.authorID))
                            .id(message.id)
                            .contextMenu {
                                if store.canModerate(message.authorID) {
                                    Button("Delete Message", systemImage: "trash", role: .destructive) {
                                        store.deleteMessage(message.id, from: retreat.id)
                                    }
                                }
                            }
                    }
                }
                .padding()
            }
            .onAppear { scrollToEnd(proxy, animated: false) }
            .onChange(of: messages.count) { _, _ in scrollToEnd(proxy, animated: true) }
            .safeAreaInset(edge: .bottom) { composer }
        }
    }

    @ViewBuilder
    private var composer: some View {
        Group {
            if store.hasProfile {
                HStack(alignment: .bottom, spacing: 10) {
                    TextField("Message your brothers…", text: $draft, axis: .vertical)
                        .lineLimit(1...5)
                        .focused($focused)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
                    Button {
                        store.sendMessage(draft, to: retreat.id)
                        draft = ""
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.headline.weight(.heavy))
                            .padding(11)
                            .background(Circle().fill(Theme.accent))
                            .foregroundStyle(Theme.onAccent)
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            } else {
                RequireProfile(message: "Create Profile to Send Messages") { EmptyView() }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Theme.secondaryBackground)
    }

    private func scrollToEnd(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let last = messages.last else { return }
        if animated {
            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
        } else {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
    }
}

struct MessageBubble: View {
    let message: RetreatMessage
    let isMine: Bool
    var avatar: Data? = nil
    var roles: [MemberRole] = []

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isMine { Spacer(minLength: 48) } else {
                MemberLink(uid: message.authorID, name: message.authorName) {
                    AvatarView(name: message.authorName, imageData: avatar, size: 28)
                }
            }
            VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                if !isMine {
                    HStack(spacing: 4) {
                        MemberLink(uid: message.authorID, name: message.authorName) {
                            Text(message.authorName)
                                .font(Theme.label(11))
                                .foregroundStyle(Theme.accent)
                        }
                        RoleTags(roles: roles)
                    }
                }
                let bubbleText = LinkDetector.removingFirstLink(message.body)
                if !bubbleText.isEmpty {
                    Text(isMine ? AttributedString(bubbleText) : LinkDetector.linkified(bubbleText))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isMine ? Theme.accent : Theme.card))
                        .foregroundStyle(isMine ? Theme.onAccent : Theme.text)
                }
                if let url = LinkDetector.firstURL(in: message.body) {
                    LinkPreviewCard(url: url, compact: true)
                        .frame(maxWidth: 280)
                }
                Text(message.date.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText)
            }
            if !isMine { Spacer(minLength: 48) }
        }
    }
}
