import SwiftUI
import PhotosUI
import WebKit

// MARK: - Media tab

struct MediaView: View {
    @Environment(CommunityStore.self) private var store
    @State private var kind: MediaItem.Kind? = nil
    @State private var season: Int? = nil
    @State private var showAdd = false
    @State private var playing: MediaItem?

    private var seasons: [Int] {
        Array(Set(store.media.compactMap(\.season))).sorted()
    }

    private var items: [MediaItem] {
        store.media
            .filter { kind == nil || $0.kind == kind }
            .filter { season == nil || $0.season == season }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(title: "All", isOn: kind == nil) { kind = nil }
                        ForEach(MediaItem.Kind.allCases) { k in
                            Chip(title: k == .video ? "Videos" : "Albums", icon: k.icon, isOn: kind == k) { kind = k }
                        }
                        ForEach(seasons, id: \.self) { s in
                            Chip(title: RetreatSeason.label(s), icon: RetreatSeason.icon, isOn: season == s) {
                                season = (season == s) ? nil : s
                            }
                        }
                    }
                }

                if items.isEmpty {
                    EmptyStateView(icon: "play.rectangle.on.rectangle",
                                   title: store.media.isEmpty ? "No media yet" : "Nothing here",
                                   message: store.isAdmin
                                       ? "Tap + to share a YouTube video or a link to a photo album."
                                       : "Videos and photo albums from Refuge retreats and events will show up here.")
                }

                ForEach(items) { item in
                    Group {
                        if item.kind == .video, item.youTubeID != nil {
                            Button { playing = item } label: { MediaCard(item: item) }
                        } else if let link = item.link {
                            Link(destination: link) { MediaCard(item: item) }
                        } else {
                            MediaCard(item: item)
                        }
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if let link = item.link {
                            ShareLink(item: link) { Label("Share Link", systemImage: "square.and.arrow.up") }
                        }
                        if store.isAdmin {
                            Button("Remove", systemImage: "trash", role: .destructive) {
                                Task { await store.deleteMedia(item) }
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .appScreen()
        .navigationTitle("Media")
        .toolbar {
            if store.isAdmin {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add video or album")
                }
            }
        }
        .sheet(isPresented: $showAdd) { AddMediaView() }
        .sheet(item: $playing) { item in VideoPlayerSheet(item: item) }
    }
}

struct MediaCard: View {
    @Environment(CommunityStore.self) private var store
    let item: MediaItem

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay { artwork }
                .clipped()

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    PatchBadge(text: item.kind.title, icon: item.kind.icon)
                    if let s = item.season { SeasonTag(season: s) }
                    Spacer()
                    if item.kind == .album {
                        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                }
                Text(item.title).font(.headline)
                if !item.details.isEmpty {
                    Text(item.details).font(.subheadline).foregroundStyle(Theme.secondaryText).lineLimit(2)
                }
                Text(item.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption).foregroundStyle(Theme.tertiaryText)
            }
            .padding(14)
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.text.opacity(0.12)))
    }

    @ViewBuilder
    private var artwork: some View {
        if let thumb = item.thumbnailURL {
            ZStack {
                AsyncImage(url: thumb) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Theme.secondaryBackground
                    }
                }
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 54))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .black.opacity(0.45))
            }
        } else if let cover = store.cover(for: item) {
            Image(uiImage: cover).resizable().scaledToFill()
        } else {
            ZStack {
                LinearGradient(colors: [Theme.highlight.opacity(0.6), Theme.secondaryBackground],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: item.kind.icon)
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.text.opacity(0.8))
            }
        }
    }
}

// MARK: - Video player

struct VideoPlayerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let item: MediaItem

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let id = item.youTubeID {
                        YouTubePlayer(videoID: id)
                            .aspectRatio(16 / 9, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    HStack(spacing: 6) {
                        PatchBadge(text: "Video", icon: "play.rectangle.fill")
                        if let s = item.season { SeasonTag(season: s) }
                    }
                    Text(item.title).font(Theme.heading(24))
                    if !item.details.isEmpty {
                        Text(item.details).font(Theme.reading)
                    }
                    Text("Shared by \(item.addedByName) · \(item.date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundStyle(Theme.secondaryText)

                    if let link = item.link {
                        HStack(spacing: 12) {
                            Link(destination: link) { Label("Open in YouTube", systemImage: "arrow.up.right.square") }
                                .buttonStyle(SecondaryButtonStyle())
                            ShareLink(item: link) { Label("Share", systemImage: "square.and.arrow.up") }
                                .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                }
                .padding()
            }
            .appScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

/// Embedded YouTube player. Loaded through an HTML page with a web origin, which YouTube
/// requires for embeds inside apps.
struct YouTubePlayer: UIViewRepresentable {
    let videoID: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .black
        view.scrollView.isScrollEnabled = false
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        guard context.coordinator.loadedID != videoID else { return }
        context.coordinator.loadedID = videoID
        let html = """
        <!DOCTYPE html><html><head>
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
        <style>html,body{margin:0;padding:0;background:#000;height:100%;}iframe{position:absolute;inset:0;width:100%;height:100%;border:0;}</style>
        </head><body>
        <iframe src="https://www.youtube-nocookie.com/embed/\(videoID)?playsinline=1&rel=0&modestbranding=1"
          allow="autoplay; encrypted-media; picture-in-picture; fullscreen" allowfullscreen
          referrerpolicy="strict-origin-when-cross-origin"></iframe>
        </body></html>
        """
        view.loadHTMLString(html, baseURL: URL(string: "https://www.refugewidowers.com"))
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var loadedID: String? }
}

// MARK: - Admin: add media

struct AddMediaView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var kind: MediaItem.Kind = .video
    @State private var url = ""
    @State private var title = ""
    @State private var details = ""
    @State private var hasSeason = false
    @State private var season = 1
    @State private var cover: Data?
    @State private var coverItem: PhotosPickerItem?
    @State private var saving = false
    @State private var fetchingTitle = false

    private var videoID: String? { MediaItem.youTubeID(from: url) }

    private var urlProblem: String? {
        let trimmed = url.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if kind == .video && videoID == nil { return "That doesn't look like a YouTube link." }
        if URL(string: trimmed.hasPrefix("http") ? trimmed : "https://\(trimmed)")?.host == nil { return "Enter a valid link." }
        return nil
    }

    private var canSave: Bool {
        !url.trimmingCharacters(in: .whitespaces).isEmpty && urlProblem == nil &&
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !saving
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        ForEach(MediaItem.Kind.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(Theme.card)

                Section {
                    TextField(kind == .video ? "YouTube link" : "Album link (Google Photos, iCloud, etc.)", text: $url)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: url) { _, _ in Task { await autofillTitle() } }
                    if let urlProblem {
                        Text(urlProblem).font(.caption).foregroundStyle(Theme.destructive)
                    }
                    if kind == .video, let id = videoID {
                        AsyncImage(url: URL(string: "https://img.youtube.com/vi/\(id)/hqdefault.jpg")) { phase in
                            if let image = phase.image { image.resizable().scaledToFit() } else { ProgressView() }
                        }
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                } header: {
                    Text("Link")
                }
                .listRowBackground(Theme.card)

                Section("Details") {
                    HStack {
                        TextField("Title", text: $title)
                        if fetchingTitle { ProgressView() }
                    }
                    TextField("Description (optional)", text: $details, axis: .vertical)
                        .lineLimit(2...6)
                    Toggle("From a retreat Season", isOn: $hasSeason)
                    if hasSeason {
                        Picker("Season", selection: $season) {
                            ForEach(Array(RetreatSeason.range), id: \.self) { Text(RetreatSeason.label($0)).tag($0) }
                        }
                    }
                }
                .listRowBackground(Theme.card)

                if kind == .album {
                    Section {
                        PhotosPicker(selection: $coverItem, matching: .images) {
                            HStack(spacing: 12) {
                                Group {
                                    if let cover, let image = UIImage(data: cover) {
                                        Image(uiImage: image).resizable().scaledToFill()
                                    } else {
                                        Image(systemName: "photo.badge.plus").font(.title2).foregroundStyle(Theme.accent)
                                    }
                                }
                                .frame(width: 64, height: 48)
                                .background(Theme.fill.opacity(0.4))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(cover == nil ? "Choose a cover photo (optional)" : "Change cover photo")
                                    .foregroundStyle(Theme.text)
                            }
                        }
                        .buttonStyle(.plain)
                    } header: {
                        Text("Cover")
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .appScreen()
            .navigationTitle("Add Media")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "Saving…" : "Add") {
                        saving = true
                        Task {
                            await store.addMedia(kind: kind, title: title, details: details, url: url,
                                                 season: hasSeason ? season : nil,
                                                 cover: kind == .album ? cover : nil)
                            dismiss()
                        }
                    }
                    .bold()
                    .disabled(!canSave)
                }
            }
            .onChange(of: coverItem) { _, item in
                guard let item else { return }
                Task { cover = try? await item.loadTransferable(type: Data.self) }
            }
        }
    }

    /// Fills the title from YouTube's public oEmbed endpoint when it's still empty.
    private func autofillTitle() async {
        guard kind == .video, title.isEmpty, let id = videoID,
              let endpoint = URL(string: "https://www.youtube.com/oembed?format=json&url=https://www.youtube.com/watch?v=\(id)")
        else { return }
        fetchingTitle = true
        defer { fetchingTitle = false }
        struct OEmbed: Decodable { let title: String }
        if let (data, _) = try? await URLSession.shared.data(from: endpoint),
           let info = try? JSONDecoder().decode(OEmbed.self, from: data),
           title.isEmpty, MediaItem.youTubeID(from: url) == id {
            title = info.title
        }
    }
}
