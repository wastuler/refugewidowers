import SwiftUI

// MARK: - Member inbox

/// Messages from the Refuge team. Opened from the bell on Basecamp or from Profile.
struct InboxView: View {
    @Environment(CommunityStore.self) private var store
    @State private var showCompose = false

    var body: some View {
        Group {
            if store.inbox.isEmpty {
                EmptyStateView(icon: "tray", title: "No messages yet",
                               message: "Announcements and notes from the Refuge team will show up here.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(store.inbox) { message in
                            NavigationLink { MessageDetailView(message: message) } label: {
                                InboxRow(message: message, unread: !store.isRead(message))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding()
                }
            }
        }
        .refugeScreen()
        .navigationTitle("Inbox")
        .toolbar {
            if store.unreadCount > 0 {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Mark All Read") { store.markAllRead() }
                }
            }
            if store.isAdmin {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showCompose = true } label: { Image(systemName: "square.and.pencil") }
                        .accessibilityLabel("New message")
                }
            }
        }
        .sheet(isPresented: $showCompose) { ComposeTeamMessageView() }
    }
}

struct InboxRow: View {
    let message: AdminMessage
    let unread: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(unread ? Theme.ember : .clear)
                .frame(width: 9, height: 9)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Refuge Team").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(DateText.relative(message.date))
                        .font(.caption).foregroundStyle(Theme.canvasDim)
                }
                Text(message.title).font(unread ? .headline : .body)
                Text(message.body)
                    .font(.subheadline)
                    .foregroundStyle(Theme.canvasDim)
                    .lineLimit(2)
            }
        }
        .ruggedCard(padding: 14)
    }
}

struct MessageDetailView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let message: AdminMessage
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "megaphone.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.ember))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Refuge Team").font(.headline)
                        Text("from \(message.senderName) · \(message.date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(Theme.canvasDim)
                    }
                }
                Text(message.title.themedCase).font(Theme.heading(26))
                Text(message.body)
                    .font(Theme.reading)
                    .textSelection(.enabled)

                if store.isAdmin {
                    InfoRow(icon: "person.2.fill", text: "Sent to: \(message.audienceLabel)")
                        .ruggedCard(fill: Theme.pineDeep)
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete for Everyone", systemImage: "trash")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding()
        }
        .refugeScreen()
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.markRead(message) }
        .confirmationDialog("Delete this message for everyone?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task {
                    await store.deleteTeamMessage(message.id)
                    dismiss()
                }
            }
        }
    }
}

/// Bell with unread count, for toolbars.
struct InboxButton: View {
    @Environment(CommunityStore.self) private var store

    var body: some View {
        NavigationLink { InboxView() } label: {
            Image(systemName: store.unreadCount > 0 ? "bell.badge.fill" : "bell")
                .symbolRenderingMode(.hierarchical)
        }
        .accessibilityLabel(store.unreadCount > 0 ? "Inbox, \(store.unreadCount) unread" : "Inbox")
    }
}

// MARK: - Admin: compose

struct ComposeTeamMessageView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    enum Mode: String, CaseIterable, Identifiable {
        case everyone = "Everyone", group = "Group", members = "Members"
        var id: String { rawValue }
    }

    /// A predefined audience resolved to member IDs.
    struct Audience: Identifiable, Hashable {
        let id: String
        let label: String
        let icon: String
        let memberIDs: [String]
    }

    @State private var mode: Mode = .everyone
    @State private var title = ""
    @State private var bodyText = ""
    @State private var members: [UserProfile] = []
    @State private var groups: [Audience] = []
    @State private var groupID: String?
    @State private var selected: Set<String> = []
    @State private var search = ""
    @State private var loading = true
    @State private var confirmSend = false

    private var selectedGroup: Audience? { groups.first { $0.id == groupID } }

    private var recipientIDs: [String] {
        switch mode {
        case .everyone: []
        case .group: selectedGroup?.memberIDs ?? []
        case .members: Array(selected)
        }
    }

    private var audienceLabel: String {
        switch mode {
        case .everyone: "Everyone"
        case .group: selectedGroup?.label ?? "Group"
        case .members:
            selected.count == 1
                ? (members.first { selected.contains($0.id) }?.displayName ?? "1 member")
                : "\(selected.count) members"
        }
    }

    private var recipientSummary: String {
        switch mode {
        case .everyone: "Every member, including men who join later"
        default: "\(recipientIDs.count) recipient\(recipientIDs.count == 1 ? "" : "s")"
        }
    }

    private var canSend: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty &&
        !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        (mode == .everyone || !recipientIDs.isEmpty)
    }

    private var filteredMembers: [UserProfile] {
        search.isEmpty ? members : members.filter {
            $0.displayName.localizedCaseInsensitiveContains(search) ||
            $0.locationText.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Send To") {
                    Picker("Audience", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if mode == .group {
                        if loading {
                            ProgressView()
                        } else if groups.isEmpty {
                            Text("No groups yet. Groups come from retreat rosters, Season badges, applications and admins.")
                                .font(.footnote).foregroundStyle(Theme.canvasDim)
                        } else {
                            Picker("Group", selection: $groupID) {
                                Text("Choose a group").tag(String?.none)
                                ForEach(groups) { g in
                                    Label("\(g.label) (\(g.memberIDs.count))", systemImage: g.icon).tag(String?.some(g.id))
                                }
                            }
                        }
                    }

                    Text(recipientSummary)
                        .font(.footnote).foregroundStyle(Theme.canvasDim)
                }
                .listRowBackground(Theme.moss)

                if mode == .members {
                    Section {
                        TextField("Search members", text: $search)
                        if loading { ProgressView() }
                        ForEach(filteredMembers) { member in
                            Button {
                                if selected.contains(member.id) { selected.remove(member.id) } else { selected.insert(member.id) }
                            } label: {
                                HStack(spacing: 10) {
                                    AvatarView(name: member.displayName, imageData: store.avatarData(for: member.id), size: 30)
                                    VStack(alignment: .leading) {
                                        Text(member.displayName).foregroundStyle(Theme.canvas)
                                        if !member.locationText.isEmpty {
                                            Text(member.locationText).font(.caption).foregroundStyle(Theme.canvasDim)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: selected.contains(member.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selected.contains(member.id) ? Theme.ember : Theme.canvasDim)
                                }
                            }
                        }
                    } header: {
                        Text("Members (\(selected.count) selected)")
                    }
                    .listRowBackground(Theme.moss)
                }

                Section("Message") {
                    TextField("Title", text: $title)
                    TextField("Write your message…", text: $bodyText, axis: .vertical)
                        .lineLimit(6...16)
                }
                .listRowBackground(Theme.moss)
            }
            .refugeScreen()
            .navigationTitle("New Message")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") { confirmSend = true }
                        .bold()
                        .disabled(!canSend)
                }
            }
            .task { await loadAudiences() }
            .confirmationDialog("Send to \(audienceLabel)?", isPresented: $confirmSend, titleVisibility: .visible) {
                Button("Send Message") {
                    store.sendTeamMessage(title: title, body: bodyText, toEveryone: mode == .everyone,
                                          recipientIDs: recipientIDs, audienceLabel: audienceLabel)
                    dismiss()
                }
            } message: {
                Text(recipientSummary)
            }
        }
    }

    /// Loads members and builds the group list: each retreat's roster, each Season,
    /// submitted applicants and admins.
    private func loadAudiences() async {
        defer { loading = false }
        guard let admin = store.adminBackend else {
            // Offline test mode: only this device's member.
            members = store.profile.map { [$0] } ?? []
            return
        }
        let profiles = (try? await admin.fetchAllProfiles()) ?? []
        members = profiles

        var built: [Audience] = []
        for retreat in SeedData.retreats {
            let roster = (try? await admin.fetchRoster(retreatID: retreat.id)) ?? []
            if !roster.isEmpty {
                built.append(Audience(id: "retreat-\(retreat.id)", label: "\(retreat.season) attendees",
                                      icon: "tent.fill", memberIDs: roster.map(\.id)))
            }
        }
        let seasons = Dictionary(grouping: profiles.filter { $0.retreatSeason != nil }) { $0.retreatSeason! }
        for season in seasons.keys.sorted() {
            built.append(Audience(id: "season-\(season)", label: "\(RetreatSeason.label(season)) alumni",
                                  icon: "flame.fill", memberIDs: seasons[season]!.map(\.id)))
        }
        if seasons.count > 1 {
            built.append(Audience(id: "alumni", label: "All retreat alumni", icon: "person.3.fill",
                                  memberIDs: seasons.values.flatMap { $0.map(\.id) }))
        }
        if let apps = try? await admin.fetchApplications() {
            let submitted = apps.filter { $0.application.submittedAt != nil }.map { $0.uid }
            if !submitted.isEmpty {
                built.append(Audience(id: "applicants", label: "Retreat applicants", icon: "pencil.and.list.clipboard",
                                      memberIDs: submitted))
            }
        }
        if let admins = try? await admin.fetchIDs(in: "admins"), !admins.isEmpty {
            built.append(Audience(id: "admins", label: "Admins", icon: "shield.lefthalf.filled", memberIDs: Array(admins)))
        }
        groups = built
    }
}

// MARK: - Admin: sent messages

struct SentMessagesView: View {
    @Environment(CommunityStore.self) private var store
    @State private var messages: [AdminMessage] = []
    @State private var loading = true
    @State private var showCompose = false

    var body: some View {
        Group {
            if loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if messages.isEmpty {
                EmptyStateView(icon: "paperplane", title: "Nothing sent yet",
                               message: "Messages you send to members will be listed here.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(messages) { message in
                            NavigationLink { MessageDetailView(message: message) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        PatchBadge(text: message.audienceLabel, icon: message.audienceAll ? "globe" : "person.2.fill")
                                        Spacer()
                                        Text(message.date.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption).foregroundStyle(Theme.canvasDim)
                                    }
                                    Text(message.title).font(.headline)
                                    Text(message.body).font(.subheadline).foregroundStyle(Theme.canvasDim).lineLimit(2)
                                    Text("by \(message.senderName)").font(.caption2).foregroundStyle(Theme.stone)
                                }
                                .ruggedCard(padding: 14)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding()
                }
            }
        }
        .refugeScreen()
        .navigationTitle("Sent Messages")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showCompose = true } label: { Image(systemName: "square.and.pencil") }
            }
        }
        .sheet(isPresented: $showCompose, onDismiss: { Task { await load() } }) { ComposeTeamMessageView() }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        if let admin = store.adminBackend {
            messages = (try? await admin.fetchAllAnnouncements()) ?? []
        } else {
            messages = store.inbox
        }
        loading = false
    }
}
