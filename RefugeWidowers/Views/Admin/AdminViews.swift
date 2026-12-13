import SwiftUI
import UIKit

// MARK: - Console

/// Admin console: members, reports, applications, retreat Refuges and announcements.
/// Shown only when `store.isAdmin`. Firebase security rules enforce the same limits.
struct AdminConsoleView: View {
    @Environment(CommunityStore.self) private var store
    @State private var showAnnouncement = false
    @State private var showCompose = false
    @State private var sampleWorking = false
    @State private var sampleMessage: String?
    @State private var confirmRemoveSamples = false
    @State private var counts = Counts()

    struct Counts { var members: Int?; var reports: Int?; var applications: Int? }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    stat(counts.members, "Members")
                    stat(counts.reports, "Open reports")
                    stat(counts.applications, "Applications")
                }

                if store.adminBackend == nil {
                    InfoRow(icon: "icloud.slash",
                            text: "Offline test mode. You can remove posts, replies and retreat content on this device. Members, reports, applications and access codes need Firebase.")
                        .cardStyle(fill: Theme.secondaryBackground)
                }

                SectionHeader("Messages")
                Button { showCompose = true } label: {
                    row("Send a Message", "paperplane.fill", "To everyone, a Season, or chosen members")
                }
                .buttonStyle(.plain)
                adminLink("Sent Messages", "tray.full.fill", "Everything the team has sent") { SentMessagesView() }

                SectionHeader("People")
                adminLink("Members", "person.3.fill", "View every profile, grant admin, remove members") { MembersAdminView() }
                adminLink("Retreat Applications", "pencil.and.list.clipboard", "Read submitted applications") { ApplicationsAdminView() }

                SectionHeader("Content")
                adminLink("Reported Posts", "flag.fill", "Review reports, delete or dismiss") { ReportsAdminView() }
                adminLink("Community Board", "bubble.left.and.bubble.right.fill", "Delete any post or reply") { CommunityBoardView() }
                Button { showAnnouncement = true } label: {
                    row("Post an Announcement", "megaphone.fill", "Posts to the board as Refuge Team")
                }
                .buttonStyle(.plain)

                SectionHeader("Testing", subtitle: "50 made-up members to try the app with")
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            Task { await addSamples() }
                        } label: { Label("Add Samples", systemImage: "person.3.sequence.fill") }
                        .buttonStyle(SecondaryButtonStyle())
                        Button(role: .destructive) {
                            confirmRemoveSamples = true
                        } label: { Label("Remove", systemImage: "trash") }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                    .disabled(sampleWorking || store.adminBackend == nil)
                    if sampleWorking { ProgressView().frame(maxWidth: .infinity) }
                    Text(sampleMessage ?? (store.adminBackend == nil
                         ? "Needs Firebase."
                         : "Adds sample profiles with names, cities, Seasons, tags and bios. Remove deletes only these samples."))
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                }
                .cardStyle()

                SectionHeader("Retreats")
                ForEach(SeedData.retreats) { retreat in
                    adminLink("\(retreat.title) · \(retreat.season)", RetreatSeason.icon, "Refuge, roster and access code") {
                        RetreatAdminView(retreat: retreat)
                    }
                }
            }
            .padding()
        }
        .appScreen()
        .navigationTitle("Admin Console")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAnnouncement) { NewPostView() }
        .sheet(isPresented: $showCompose) { ComposeTeamMessageView() }
        .confirmationDialog("Remove all sample members?", isPresented: $confirmRemoveSamples, titleVisibility: .visible) {
            Button("Remove Samples", role: .destructive) { Task { await removeSamples() } }
        } message: {
            Text("Deletes only the profiles added with Add Samples. Real members aren't affected.")
        }
        .task { await loadCounts() }
        .refreshable { await loadCounts() }
    }

    private func addSamples() async {
        guard let admin = store.adminBackend else { return }
        sampleWorking = true
        defer { sampleWorking = false }
        do {
            let count = try await admin.addSampleMembers(SampleMember.loadAll())
            sampleMessage = "Added \(count) sample members. See Admin Console → Members."
            await loadCounts()
        } catch {
            sampleMessage = "Couldn't add samples: \(error.localizedDescription)"
        }
    }

    private func removeSamples() async {
        guard let admin = store.adminBackend else { return }
        sampleWorking = true
        defer { sampleWorking = false }
        do {
            let count = try await admin.removeSampleMembers()
            sampleMessage = "Removed \(count) sample members."
            await loadCounts()
        } catch {
            sampleMessage = "Couldn't remove samples: \(error.localizedDescription)"
        }
    }

    private func loadCounts() async {
        guard let admin = store.adminBackend else {
            counts = Counts(members: store.profile == nil ? 0 : 1, reports: nil,
                            applications: store.application?.submittedAt == nil ? 0 : 1)
            return
        }
        let members = try? await admin.fetchAllProfiles().count
        let reports = try? await admin.fetchReports().count
        let apps = try? await admin.fetchApplications().filter { $0.application.submittedAt != nil }.count
        counts = Counts(members: members, reports: reports, applications: apps)
    }

    private func stat(_ value: Int?, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value.map(String.init) ?? "–").font(Theme.heading(26)).foregroundStyle(Theme.accent)
            Text(label).font(Theme.label(10)).foregroundStyle(Theme.secondaryText)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .cardStyle(padding: 12)
    }

    private func adminLink<D: View>(_ title: String, _ icon: String, _ caption: String,
                                    @ViewBuilder destination: @escaping () -> D) -> some View {
        NavigationLink { destination() } label: { row(title, icon, caption) }
            .buttonStyle(.plain)
    }

    private func row(_ title: String, _ icon: String, _ caption: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(Theme.accent).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                Text(caption).font(.caption).foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.secondaryText)
        }
        .cardStyle(padding: 14)
    }
}

/// Shown when an admin screen needs Firebase.
struct NeedsFirebaseView: View {
    var body: some View {
        EmptyStateView(icon: "icloud.slash", title: "Needs Firebase",
                       message: "Connect Firebase (add GoogleService-Info.plist) and sign in as an admin to manage this.")
    }
}

// MARK: - Members

struct MembersAdminView: View {
    @Environment(CommunityStore.self) private var store
    @State private var members: [UserProfile] = []
    @State private var adminIDs: Set<String> = []
    @State private var bannedIDs: Set<String> = []
    @State private var query = ""
    @State private var loading = true
    @State private var error: String?

    private var filtered: [UserProfile] {
        guard !query.isEmpty else { return members }
        return members.filter {
            $0.fullName.localizedCaseInsensitiveContains(query) ||
            $0.locationText.localizedCaseInsensitiveContains(query) ||
            $0.church.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        Group {
            if store.adminBackend == nil {
                NeedsFirebaseView()
            } else if loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    if let error { Text(error).foregroundStyle(Theme.destructive) }
                    Section("\(filtered.count) members") {
                        ForEach(filtered) { member in
                            NavigationLink {
                                MemberAdminDetailView(member: member,
                                                      isAdmin: adminIDs.contains(member.id),
                                                      isBanned: bannedIDs.contains(member.id),
                                                      onChange: { Task { await load() } })
                            } label: {
                                MemberRow(member: member,
                                          isAdmin: adminIDs.contains(member.id),
                                          isBanned: bannedIDs.contains(member.id))
                            }
                        }
                    }
                    .listRowBackground(Theme.card)
                }
                .searchable(text: $query, prompt: "Name, city or church")
            }
        }
        .appScreen()
        .navigationTitle("Members")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        guard let admin = store.adminBackend else { loading = false; return }
        do {
            async let m = admin.fetchAllProfiles()
            async let a = admin.fetchIDs(in: "admins")
            async let b = admin.fetchIDs(in: "banned")
            (members, adminIDs, bannedIDs) = try await (m, a, b)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }
}

struct MemberRow: View {
    @Environment(CommunityStore.self) private var store
    let member: UserProfile
    let isAdmin: Bool
    let isBanned: Bool

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(name: member.fullName, imageData: store.avatarData(for: member.id), size: 40)
            VStack(alignment: .leading, spacing: 3) {
                // Name gets the full width on its own line; tags go on the line below.
                Text(member.fullName)
                    .font(.body)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !store.roles(for: member.id).isEmpty || member.retreatSeason != nil || isBanned {
                    HStack(spacing: 4) {
                        AuthorTags(roles: store.roles(for: member.id), season: member.retreatSeason)
                        if isBanned { PatchBadge(text: "Removed", color: Theme.destructive) }
                    }
                }
                Text(member.locationText.isEmpty ? "No location" : member.locationText)
                    .font(.caption).foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }
}

struct MemberAdminDetailView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let member: UserProfile
    @State var isAdmin: Bool
    @State var isBanned: Bool
    var onChange: () -> Void

    @State private var application: RetreatApplication?
    @State private var working = false
    @State private var confirmRemove = false
    @State private var message: String?

    init(member: UserProfile, isAdmin: Bool, isBanned: Bool, onChange: @escaping () -> Void) {
        self.member = member
        _isAdmin = State(initialValue: isAdmin)
        _isBanned = State(initialValue: isBanned)
        self.onChange = onChange
    }

    private var isSelf: Bool { store.isMine(member.id) }
    private var isStaff: Bool { store.roles(for: member.id).contains(.staff) }
    private var isGuide: Bool { store.roles(for: member.id).contains(.guide) }
    private var status: MemberRole? { store.status(for: member.id) }

    private func setTags(staff: Bool, guide: Bool, status: MemberRole?) async {
        working = true
        do {
            try await store.setRoleTags(staff: staff, guide: guide, status: status, for: member.id)
            message = "Tags updated."
        } catch { message = error.localizedDescription }
        working = false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 10) {
                    AvatarView(name: member.fullName, imageData: store.avatarData(for: member.id), size: 90)
                    Text(member.fullName).font(Theme.heading(26))
                    HStack(spacing: 6) {
                        if let s = member.retreatSeason { PatchBadge(text: RetreatSeason.label(s), icon: RetreatSeason.icon) }
                        if member.isMilitaryOrFirstResponder { PatchBadge(text: "Military / First Responder", icon: "star.fill") }
                        if isBanned { PatchBadge(text: "Removed", color: Theme.destructive) }
                    }
                    RoleTags(roles: store.roles(for: member.id), compact: false)
                }
                .frame(maxWidth: .infinity)
                .cardStyle()

                InfoTable(rows: [
                    ("Location", member.locationText.isEmpty ? "—" : member.locationText),
                    ("Occupation", member.occupation.isEmpty ? "—" : member.occupation),
                    ("Church", member.church.isEmpty ? "—" : member.church),
                    ("Children", "\(member.childrenAtHome)"),
                    ("Year widowed", member.yearWidowed.map(String.init) ?? "—"),
                    ("Remarried", member.remarriageText ?? "No"),
                    ("Joined", member.joined.formatted(date: .abbreviated, time: .omitted)),
                    ("Member ID", member.id)
                ])

                if !member.bio.isEmpty {
                    Text(member.bio).font(Theme.reading).cardStyle()
                }

                if let application {
                    NavigationLink {
                        ApplicationReviewView(uid: member.id, application: application, profile: member)
                    } label: {
                        Label(application.submittedAt == nil ? "View Draft Application" : "View Retreat Application",
                              systemImage: "pencil.and.list.clipboard")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }

                SectionHeader("Leadership Tags")
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: Binding(get: { isStaff }, set: { v in Task { await setTags(staff: v, guide: isGuide, status: status) } })) {
                        Label("Staff", systemImage: MemberRole.staff.icon)
                    }
                    Toggle(isOn: Binding(get: { isGuide }, set: { v in Task { await setTags(staff: isStaff, guide: v, status: status) } })) {
                        Label("Guide", systemImage: MemberRole.guide.icon)
                    }
                    Text("Admin is granted under Admin Actions below.")
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                }
                .disabled(working)
                .cardStyle()

                SectionHeader("Member Status")
                VStack(alignment: .leading, spacing: 8) {
                    Picker("Status", selection: Binding(get: { status }, set: { v in Task { await setTags(staff: isStaff, guide: isGuide, status: v) } })) {
                        Text("None").tag(MemberRole?.none)
                        ForEach(MemberRole.statuses) { s in
                            Label(s.title, systemImage: s.icon).tag(MemberRole?.some(s))
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("Prospect: interested or applying. Invited: invited to a retreat. Attendee: has attended a retreat. Tags show next to his name across the app.")
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                }
                .disabled(working)
                .cardStyle()

                SectionHeader("Admin Actions")
                Button {
                    Task { await toggleAdmin() }
                } label: {
                    Label(isAdmin ? "Remove Admin Access" : "Make Admin",
                          systemImage: isAdmin ? "shield.slash" : "shield.lefthalf.filled")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(isSelf || working)

                if isBanned {
                    Button {
                        Task { await setBanned(false) }
                    } label: { Label("Allow Back In", systemImage: "arrow.uturn.backward") }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(working)
                } else {
                    Button(role: .destructive) {
                        confirmRemove = true
                    } label: { Label("Remove Member", systemImage: "person.fill.xmark") }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isSelf || working)
                }

                if isSelf {
                    Text("You can't remove yourself or your own admin access.")
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                }
                if let message {
                    Text(message).font(.caption).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding()
        }
        .appScreen()
        .navigationTitle("Member")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let admin = store.adminBackend {
                application = try? await admin.fetchApplication(uid: member.id)
            }
        }
        .confirmationDialog("Remove \(member.fullName)?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove Member and Delete Posts", role: .destructive) {
                Task { await removeMember() }
            }
        } message: {
            Text("Deletes his profile, profile photo and all his board posts, and blocks him from posting again. His retreat application is kept. This can't be undone, but you can allow him back in later.")
        }
    }

    private func toggleAdmin() async {
        guard let admin = store.adminBackend else { return }
        working = true
        do {
            try await admin.setAdmin(!isAdmin, uid: member.id, name: member.fullName)
            isAdmin.toggle()
            message = isAdmin ? "\(member.fullName) is now an admin." : "Admin access removed."
            onChange()
        } catch { message = error.localizedDescription }
        working = false
    }

    private func setBanned(_ banned: Bool) async {
        guard let admin = store.adminBackend else { return }
        working = true
        do {
            try await admin.setBanned(banned, uid: member.id)
            isBanned = banned
            message = banned ? "Member removed." : "\(member.fullName) can post again once he recreates his profile."
            onChange()
        } catch { message = error.localizedDescription }
        working = false
    }

    private func removeMember() async {
        guard let admin = store.adminBackend else { return }
        working = true
        do {
            try await admin.setBanned(true, uid: member.id)
            try await admin.deleteMemberContent(uid: member.id)
            isBanned = true
            onChange()
            dismiss()
        } catch { message = error.localizedDescription }
        working = false
    }
}

// MARK: - Reports

struct ReportsAdminView: View {
    @Environment(CommunityStore.self) private var store
    @State private var reports: [FirebaseService.ReportItem] = []
    @State private var loading = true
    @State private var error: String?

    var body: some View {
        Group {
            if store.adminBackend == nil {
                NeedsFirebaseView()
            } else if loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if reports.isEmpty {
                EmptyStateView(icon: "checkmark.shield", title: "No open reports",
                               message: "Reported posts show up here for review.")
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let error { Text(error).foregroundStyle(Theme.destructive) }
                        ForEach(reports) { report in reportCard(report) }
                    }
                    .padding()
                }
            }
        }
        .appScreen()
        .navigationTitle("Reported Posts")
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder
    private func reportCard(_ report: FirebaseService.ReportItem) -> some View {
        let post = report.postID.flatMap { store.post(id: $0) }
        VStack(alignment: .leading, spacing: 10) {
            Text("Reported \(report.date.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption).foregroundStyle(Theme.secondaryText)
            if let post {
                PostCard(post: post)
                HStack(spacing: 10) {
                    Button(role: .destructive) {
                        store.deletePost(post.id)
                        Task { await resolve(report) }
                    } label: { Label("Delete Post", systemImage: "trash") }
                    .buttonStyle(PrimaryButtonStyle())
                    Button {
                        Task { await resolve(report) }
                    } label: { Label("Keep Post", systemImage: "checkmark") }
                    .buttonStyle(SecondaryButtonStyle())
                }
            } else {
                Text("This post has already been deleted.").font(.subheadline)
                Button("Clear Report") { Task { await resolve(report) } }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .cardStyle()
    }

    private func load() async {
        guard let admin = store.adminBackend else { loading = false; return }
        do { reports = try await admin.fetchReports(); error = nil } catch { self.error = error.localizedDescription }
        loading = false
    }

    private func resolve(_ report: FirebaseService.ReportItem) async {
        guard let admin = store.adminBackend else { return }
        do {
            try await admin.deleteReport(id: report.id)
            reports.removeAll { $0.id == report.id }
        } catch { self.error = error.localizedDescription }
    }
}

// MARK: - Applications

struct AdminApplicationItem: Identifiable {
    let id: String   // uid
    let application: RetreatApplication
}

struct ApplicationsAdminView: View {
    @Environment(CommunityStore.self) private var store
    @State private var items: [AdminApplicationItem] = []
    @State private var profiles: [String: UserProfile] = [:]
    @State private var showDrafts = false
    @State private var loading = true
    @State private var error: String?

    private var visible: [AdminApplicationItem] {
        items
            .filter { showDrafts || $0.application.submittedAt != nil }
            .sorted { ($0.application.submittedAt ?? .distantPast) > ($1.application.submittedAt ?? .distantPast) }
    }

    var body: some View {
        Group {
            if store.adminBackend == nil {
                NeedsFirebaseView()
            } else if loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    if let error { Text(error).foregroundStyle(Theme.destructive) }
                    Toggle("Include drafts", isOn: $showDrafts)
                        .listRowBackground(Theme.card)
                    Section("\(visible.count) applications") {
                        ForEach(visible) { item in
                            NavigationLink {
                                ApplicationReviewView(uid: item.id, application: item.application,
                                                      profile: profiles[item.id])
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.application.fullName.isEmpty ? (profiles[item.id]?.fullName ?? "Unnamed") : item.application.fullName)
                                        .font(.body)
                                    Text([item.application.city, item.application.state].filter { !$0.isEmpty }.joined(separator: ", "))
                                        .font(.caption).foregroundStyle(Theme.secondaryText)
                                    Text(item.application.submittedAt.map { "Submitted \($0.formatted(date: .abbreviated, time: .omitted))" } ?? "Draft")
                                        .font(.caption2).foregroundStyle(item.application.submittedAt == nil ? Theme.tertiaryText : Theme.accent)
                                }
                            }
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
        }
        .appScreen()
        .navigationTitle("Applications")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        guard let admin = store.adminBackend else { loading = false; return }
        do {
            async let apps = admin.fetchApplications()
            async let people = admin.fetchAllProfiles()
            let (a, p) = try await (apps, people)
            items = a.map { AdminApplicationItem(id: $0.uid, application: $0.application) }
            profiles = Dictionary(uniqueKeysWithValues: p.map { ($0.id, $0) })
            error = nil
        } catch { self.error = error.localizedDescription }
        loading = false
    }
}

struct ApplicationReviewView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let uid: String
    let application: RetreatApplication
    let profile: UserProfile?

    @State private var familyPhoto: UIImage?
    @State private var confirmDelete = false

    private func yesNo(_ v: Bool?) -> String { v.map { $0 ? "Yes" : "No" } ?? "—" }
    private func or(_ s: String) -> String { s.isEmpty ? "—" : s }

    var body: some View {
        let a = application
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    AvatarView(name: a.fullName, imageData: store.avatarData(for: uid), size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(or(a.fullName)).font(Theme.heading(22))
                        Text(a.submittedAt.map { "Submitted \($0.formatted(date: .long, time: .shortened))" } ?? "Draft – not submitted")
                            .font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                }
                .cardStyle()

                SectionHeader("About & Contact")
                InfoTable(rows: [
                    ("Initials", or(a.initials)),
                    ("Occupation", or(profile?.occupation ?? "")),
                    ("Military / first responder", (profile?.isMilitaryOrFirstResponder ?? false) ? "Yes" : "No"),
                    ("Email", or(a.email)),
                    ("Mobile", or(a.mobilePhone)),
                    ("Address", or([a.street, [a.city, a.state].filter { !$0.isEmpty }.joined(separator: ", "), a.postalCode]
                                    .filter { !$0.isEmpty }.joined(separator: " "))),
                    ("Social media", or(profile?.socialMedia ?? ""))
                ])

                SectionHeader("His Wife")
                InfoTable(rows: [
                    ("Name", or(a.wifeName)),
                    ("Date of passing", a.wifeDateOfPassing?.formatted(date: .long, time: .omitted) ?? "—"),
                    ("Cause of death", or(a.causeOfDeath))
                ])
                textBlock("Testimony / Story", a.testimony)

                SectionHeader("Family & Faith")
                InfoTable(rows: [
                    ("Number of children", a.numberOfChildren.map(String.init) ?? "—"),
                    ("Children live with him", yesNo(a.childrenLiveWithMe)),
                    ("Remarried", profile?.remarriageText ?? yesNo(a.hasRemarried)),
                    ("Church", or(profile?.church ?? "")),
                    ("Pastor letter", yesNo(a.willingToProvidePastorLetter))
                ])
                textBlock("Children's names and ages", a.childrenNamesAndAges)
                textBlock("How he heard about us", a.howDidYouHear)

                SectionHeader("Retreat Details")
                InfoTable(rows: [
                    ("Hoodie size", a.hoodieSize?.rawValue ?? "—"),
                    ("Emergency contact", or([a.emergencyName, a.emergencyRelationship, a.emergencyPhone]
                                               .filter { !$0.isEmpty }.joined(separator: " · ")))
                ])
                textBlock("Food allergies / dietary restrictions", a.dietaryRestrictions)

                if let familyPhoto {
                    SectionHeader("Family Photo")
                    Image(uiImage: familyPhoto)
                        .resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                ShareLink(item: exportText) {
                    Label("Share / Export", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(SecondaryButtonStyle())

                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Delete Application", systemImage: "trash")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding()
        }
        .appScreen()
        .navigationTitle("Application")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard a.hasFamilyPhoto, let admin = store.adminBackend else { return }
            if let data = try? await admin.downloadImage(path: FirebaseService.familyPhotoPath(uid)) {
                familyPhoto = UIImage(data: data)
            }
        }
        .confirmationDialog("Delete this application?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Application", role: .destructive) {
                Task {
                    try? await store.adminBackend?.deleteApplication(uid: uid)
                    dismiss()
                }
            }
        } message: {
            Text("Removes the application and family photo. His profile stays.")
        }
    }

    private func textBlock(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Theme.label(12)).foregroundStyle(Theme.accent)
            Text(text.isEmpty ? "—" : text).font(Theme.reading)
        }
        .cardStyle()
    }

    private var exportText: String {
        let a = application
        return """
        REFUGE Retreat Application
        Name: \(a.fullName) (\(a.initials))
        Occupation: \(profile?.occupation ?? "")
        Military/first responder: \((profile?.isMilitaryOrFirstResponder ?? false) ? "Yes" : "No")
        Email: \(a.email)  Mobile: \(a.mobilePhone)
        Address: \(a.street), \(a.city), \(a.state) \(a.postalCode)
        Wife: \(a.wifeName)  Passed: \(a.wifeDateOfPassing?.formatted(date: .long, time: .omitted) ?? "")
        Cause of death: \(a.causeOfDeath)

        Testimony:
        \(a.testimony)

        Children (\(a.numberOfChildren.map(String.init) ?? "")): \(a.childrenNamesAndAges)
        Live with him: \(yesNo(a.childrenLiveWithMe))  Remarried: \(yesNo(a.hasRemarried))
        Church: \(profile?.church ?? "")  Pastor letter: \(yesNo(a.willingToProvidePastorLetter))
        Heard about us: \(a.howDidYouHear)
        Hoodie: \(a.hoodieSize?.rawValue ?? "")
        Dietary: \(a.dietaryRestrictions)
        Emergency contact: \(a.emergencyName), \(a.emergencyRelationship), \(a.emergencyPhone)
        Social: \(profile?.socialMedia ?? "")
        Submitted: \(a.submittedAt?.formatted() ?? "Draft")
        """
    }
}

// MARK: - Retreats

struct RetreatAdminView: View {
    @Environment(CommunityStore.self) private var store
    let retreat: Retreat

    @State private var code = ""
    @State private var savedCode: String?
    @State private var roster: [FirebaseService.RosterEntry] = []
    @State private var message: String?
    @State private var loading = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                NavigationLink { RetreatSpaceView(retreat: retreat) } label: {
                    Label("Open Refuge (photos, highlights, messages)", systemImage: "lock.open.fill")
                }
                .buttonStyle(PrimaryButtonStyle())

                if store.adminBackend == nil {
                    NeedsFirebaseView()
                } else {
                    SectionHeader("Access Code", subtitle: "Attendees enter this to unlock the Refuge")
                    VStack(alignment: .leading, spacing: 10) {
                        TextField("Access code", text: $code)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .font(Theme.heading(20))
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.secondaryBackground))
                        Button("Save Code") { Task { await saveCode() } }
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(code.trimmingCharacters(in: .whitespaces).isEmpty ||
                                      code.uppercased() == savedCode)
                    }
                    .cardStyle()

                    SectionHeader("Roster (\(roster.count))", subtitle: "Members who unlocked this Refuge")
                    if roster.isEmpty && !loading {
                        Text("No one has joined yet.").font(.subheadline).foregroundStyle(Theme.secondaryText)
                    }
                    ForEach(roster) { entry in
                        HStack(spacing: 12) {
                            AvatarView(name: entry.displayName, imageData: store.avatarData(for: entry.id), size: 36)
                            VStack(alignment: .leading) {
                                Text(entry.displayName).font(.body)
                                Text("Joined \(entry.joinedAt.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption).foregroundStyle(Theme.secondaryText)
                            }
                            Spacer()
                            Button("Remove", role: .destructive) {
                                Task { await remove(entry) }
                            }
                            .buttonStyle(SmallButtonStyle())
                            .accessibilityLabel("Remove \(entry.displayName) from Refuge")
                        }
                        .cardStyle(padding: 12)
                    }
                }

                if let message {
                    Text(message).font(.caption).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding()
        }
        .appScreen()
        .navigationTitle(retreat.season)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        guard let admin = store.adminBackend else { loading = false; return }
        savedCode = try? await admin.fetchRetreatCode(retreatID: retreat.id)
        code = savedCode ?? ""
        roster = (try? await admin.fetchRoster(retreatID: retreat.id)) ?? []
        loading = false
    }

    private func saveCode() async {
        guard let admin = store.adminBackend else { return }
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        do {
            try await admin.setRetreatCode(cleaned, retreatID: retreat.id)
            savedCode = cleaned
            code = cleaned
            message = "Access code saved."
        } catch { message = error.localizedDescription }
    }

    private func remove(_ entry: FirebaseService.RosterEntry) async {
        guard let admin = store.adminBackend else { return }
        do {
            try await admin.removeFromRetreat(retreatID: retreat.id, uid: entry.id)
            roster.removeAll { $0.id == entry.id }
            message = "\(entry.displayName) removed from this Refuge."
        } catch { message = error.localizedDescription }
    }
}
