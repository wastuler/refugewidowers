import SwiftUI
import PhotosUI

struct ProfileView: View {
    @Environment(CommunityStore.self) private var store
    @State private var showEditor = false
    @AppStorage(AppStyle.storageKey) private var styleRaw = AppStyle.refuge.rawValue

    private var myPostCount: Int {
        guard let id = store.profile?.id else { return 0 }
        return store.posts.filter { $0.authorID == id }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let profile = store.profile, profile.lastName.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button { showEditor = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "person.text.rectangle.fill")
                                .font(.title3).foregroundStyle(Theme.ember)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Add your last name".themedCase).font(Theme.label(14))
                                Text("So brothers with the same first name can tell you apart.")
                                    .font(.caption).foregroundStyle(Theme.canvasDim)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.canvasDim)
                        }
                        .ruggedCard(padding: 12, fill: Theme.timber.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                }

                if let profile = store.profile {
                    profileCard(profile)
                    applicationCard
                } else {
                    createPrompt
                }

                if !store.unlockedRetreats.isEmpty {
                    SectionHeader("My Retreats")
                    ForEach(SeedData.retreats.filter { store.isUnlocked($0) }) { retreat in
                        NavigationLink { RetreatSpaceView(retreat: retreat) } label: { RetreatCard(retreat: retreat) }
                            .buttonStyle(.plain)
                    }
                }

                syncStatus
                notificationsRow

                SectionHeader("Appearance")
                appearancePicker

            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.isAdmin {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink { AdminConsoleView() } label: {
                        Label("Admin", systemImage: "shield.lefthalf.filled")
                            .labelStyle(.titleAndIcon)
                    }
                    .accessibilityLabel("Admin Console")
                }
            }
            if store.hasProfile {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit") { showEditor = true }
                }
            }
        }
        .sheet(isPresented: $showEditor) { ProfileEditorView() }
    }

    private func profileCard(_ profile: UserProfile) -> some View {
        VStack(spacing: 14) {
            AvatarView(name: profile.fullName, imageData: profile.avatarData, size: 104)
            VStack(spacing: 4) {
                Text(profile.fullName.themedCase).font(Theme.heading(28))
                if !profile.locationText.isEmpty {
                    Label(profile.locationText, systemImage: "mappin.and.ellipse")
                        .font(.subheadline).foregroundStyle(Theme.canvasDim)
                }
                if !store.roles(for: profile.id).isEmpty {
                    RoleTags(roles: store.roles(for: profile.id), compact: false)
                        .padding(.top, 4)
                }
                if profile.retreatSeason != nil || profile.isMilitaryOrFirstResponder {
                    HStack(spacing: 6) {
                        if let season = profile.retreatSeason {
                            PatchBadge(text: RetreatSeason.label(season), icon: RetreatSeason.icon)
                        }
                        if profile.isMilitaryOrFirstResponder {
                            PatchBadge(text: "Military / First Responder", icon: "star.fill")
                        }
                    }
                    .padding(.top, 4)
                }
            }
            if !profile.occupation.isEmpty || !profile.church.isEmpty || !profile.socialMedia.isEmpty
                || profile.isRemarried {
                VStack(alignment: .leading, spacing: 8) {
                    if let remarried = profile.remarriageText { InfoRow(icon: "heart.fill", text: remarried) }
                    if !profile.occupation.isEmpty { InfoRow(icon: "briefcase.fill", text: profile.occupation) }
                    if !profile.church.isEmpty { InfoRow(icon: "building.columns.fill", text: profile.church) }
                    if !profile.socialMedia.isEmpty {
                        if let url = URL(string: profile.socialMedia.hasPrefix("http") ? profile.socialMedia : "https://\(profile.socialMedia)") {
                            Link(destination: url) { InfoRow(icon: "link", text: profile.socialMedia) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                stat(value: profile.yearWidowed.map { String($0) } ?? "—", label: "Widowed")
                stat(value: "\(profile.childrenAtHome)", label: "Kids at home")
                stat(value: "\(myPostCount)", label: "Posts")
            }
            if !profile.bio.isEmpty {
                Text(profile.bio)
                    .font(Theme.reading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("Member since \(profile.joined.formatted(.dateTime.month(.wide).year()))")
                .font(.caption).foregroundStyle(Theme.stone)
        }
        .frame(maxWidth: .infinity)
        .ruggedCard()
    }

    private var applicationCard: some View {
        let app = store.application
        let missing = (app ?? RetreatApplication()).missingItems(profile: store.profile).count
        let done = RetreatApplication.requiredCount - missing
        return NavigationLink {
            RetreatApplicationView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: app?.submittedAt != nil ? "checkmark.seal.fill" : "pencil.and.list.clipboard")
                    .font(.title2)
                    .foregroundStyle(Theme.ember)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Retreat Application".themedCase).font(Theme.heading(18))
                    if let submitted = app?.submittedAt {
                        Text("Submitted \(submitted.formatted(date: .abbreviated, time: .omitted)) · Tap to update")
                            .font(.caption).foregroundStyle(Theme.canvasDim)
                    } else {
                        Text(app == nil ? "Not started · Private, seen only by the Refuge team"
                                        : "\(done) of \(RetreatApplication.requiredCount) required items done")
                            .font(.caption).foregroundStyle(Theme.canvasDim)
                        ProgressView(value: Double(done), total: Double(RetreatApplication.requiredCount))
                            .tint(Theme.ember)
                    }
                }
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.canvasDim)
            }
            .ruggedCard(fill: Theme.timber.opacity(0.45))
        }
        .buttonStyle(.plain)
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.heading(24)).foregroundStyle(Theme.ember)
            Text(label.themedCase).font(Theme.label(10)).foregroundStyle(Theme.canvasDim)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.pineDeep.opacity(0.7)))
    }

    private var createPrompt: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "person.crop.circle.badge.plus").font(.system(size: 40)).foregroundStyle(Theme.ember)
            Text("Join the Brotherhood".themedCase).font(Theme.heading(24))
            Text("Create a profile so you can post on the community board, reply to brothers, and share in your retreat's private Refuge.")
                .font(.subheadline).foregroundStyle(Theme.canvasDim)
            Button("Create Profile") { showEditor = true }
                .buttonStyle(PrimaryButtonStyle())
        }
        .ruggedCard(fill: Theme.timber.opacity(0.5))
    }

    @ViewBuilder
    private var notificationsRow: some View {
        let push = PushManager.shared
        if push.isAvailable {
            HStack(spacing: 12) {
                Image(systemName: push.isEnabled ? "bell.badge.fill" : "bell.slash")
                    .font(.title3)
                    .foregroundStyle(push.isEnabled ? Theme.ember : Theme.canvasDim)
                VStack(alignment: .leading, spacing: 2) {
                    Text((push.isEnabled ? "Notifications On" : "Notifications Off").themedCase).font(Theme.label(14))
                    Text(push.isEnabled ? "You'll get an alert when the Refuge team sends you a message."
                                        : "Turn on to get an alert when the Refuge team sends you a message.")
                        .font(.caption).foregroundStyle(Theme.canvasDim)
                }
                Spacer()
                if !push.isEnabled {
                    Button("Turn On") {
                        if push.authorization == .denied {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } else {
                            Task { await push.requestPermission() }
                        }
                    }
                    .font(Theme.label(13))
                }
            }
            .ruggedCard(padding: 12, fill: Theme.pineDeep)
            .task { await push.refreshStatus() }
        }
    }

    private var appearancePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Appearance", selection: $styleRaw) {
                ForEach(AppStyle.allCases) { style in
                    Text(style.title).tag(style.rawValue)
                }
            }
            .pickerStyle(.segmented)
            Text((AppStyle(rawValue: styleRaw) ?? .refuge).subtitle)
                .font(.caption)
                .foregroundStyle(Theme.canvasDim)
        }
        .ruggedCard(padding: 12)
    }

    private var syncStatus: some View {
        HStack(spacing: 12) {
            Image(systemName: statusIcon)
                .font(.title3)
                .foregroundStyle(store.backendStatus == .online ? Theme.ember : Theme.canvasDim)
            VStack(alignment: .leading, spacing: 2) {
                Text(store.backendStatus.title.themedCase).font(Theme.label(14))
                Text(store.backendStatus.detail).font(.caption).foregroundStyle(Theme.canvasDim)
            }
            Spacer()
            if case .failed = store.backendStatus {
                Button("Retry") { Task { await store.connect() } }
                    .font(Theme.label(13))
            }
        }
        .ruggedCard(padding: 12, fill: Theme.pineDeep)
    }

    private var statusIcon: String {
        switch store.backendStatus {
        case .local: "iphone"
        case .connecting: "arrow.triangle.2.circlepath"
        case .online: "checkmark.icloud.fill"
        case .failed: "exclamationmark.icloud.fill"
        }
    }

    private func linkRow(_ title: String, icon: String, external: Bool = false) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(Theme.ember).frame(width: 24)
            Text(title).font(.headline).foregroundStyle(Theme.canvas)
            Spacer()
            Image(systemName: external ? "arrow.up.right" : "chevron.right")
                .font(.caption).foregroundStyle(Theme.canvasDim)
        }
        .ruggedCard(padding: 14)
    }
}

// MARK: - Editor

struct ProfileEditorView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var displayName = ""
    @State private var lastName = ""
    @State private var city = ""
    @State private var state = ""
    @State private var shareYear = false
    @State private var yearWidowed = Calendar.current.component(.year, from: .now)
    @State private var children = 0
    @State private var bio = ""
    @State private var avatarData: Data?
    @State private var photoItem: PhotosPickerItem?
    @State private var occupation = ""
    @State private var church = ""
    @State private var socialMedia = ""
    @State private var isMilitary = false
    @State private var attendedRetreat = false
    @State private var season = 1
    @State private var isRemarried = false
    @State private var remarriedYear = Calendar.current.component(.year, from: .now)
    @State private var spouseName = ""

    private let currentYear = Calendar.current.component(.year, from: .now)
    private var isNew: Bool { store.profile == nil }
    private var canSave: Bool {
        !displayName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !lastName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            VStack(spacing: 8) {
                                AvatarView(name: "\(displayName) \(lastName)", imageData: avatarData, size: 96)
                                Text((avatarData == nil ? "Add Photo" : "Change Photo").themedCase)
                                    .font(Theme.label(13))
                                    .foregroundStyle(Theme.ember)
                            }
                        }
                        .buttonStyle(.plain)
                        Spacer()
                    }
                }
                .listRowBackground(Color.clear)

                Section("About You") {
                    TextField("First name", text: $displayName)
                        .textContentType(.givenName)
                    TextField("Last name", text: $lastName)
                        .textContentType(.familyName)
                    TextField("City", text: $city)
                        .textContentType(.addressCity)
                    TextField("State", text: $state)
                        .textContentType(.addressState)
                    TextField("Occupation", text: $occupation)
                        .textContentType(.jobTitle)
                    TextField("Church you attend", text: $church)
                    Toggle("Military or first responder (current or former)", isOn: $isMilitary)
                    TextField("Social media link (optional)", text: $socialMedia)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .listRowBackground(Theme.moss)

                Section {
                    Toggle("I've attended a Refuge retreat", isOn: $attendedRetreat)
                    if attendedRetreat {
                        Picker("Season", selection: $season) {
                            ForEach(Array(RetreatSeason.range), id: \.self) { n in
                                Text(RetreatSeason.label(n)).tag(n)
                            }
                        }
                    }
                } header: {
                    Text("Retreat Alumni")
                } footer: {
                    Text("Your season shows as a badge on your profile and your posts so brothers from your retreat can find you.")
                }
                .listRowBackground(Theme.moss)

                Section {
                    Toggle("I've remarried", isOn: $isRemarried)
                    if isRemarried {
                        Picker("Year remarried", selection: $remarriedYear) {
                            ForEach(Array((1970...currentYear).reversed()), id: \.self) { year in
                                Text(String(year)).tag(year)
                            }
                        }
                        TextField("Wife's name", text: $spouseName)
                            .textContentType(.name)
                    }
                } header: {
                    Text("Remarriage")
                } footer: {
                    Text("Shown on your profile. Also answers \"Have you remarried?\" on your retreat application.")
                }
                .listRowBackground(Theme.moss)

                Section("Your Story") {
                    Toggle("Share year widowed", isOn: $shareYear)
                    if shareYear {
                        Picker("Year widowed", selection: $yearWidowed) {
                            ForEach(Array((1970...currentYear).reversed()), id: \.self) { year in
                                Text(String(year)).tag(year)
                            }
                        }
                    }
                    Stepper("Children at home: \(children)", value: $children, in: 0...15)
                    TextField("A few words about you and your family", text: $bio, axis: .vertical)
                        .lineLimit(3...8)
                }
                .listRowBackground(Theme.moss)

                Section {
                    Text("Everything on this screen is visible to other members. Private details like your address, phone, your wife's story and emergency contact go in the Retreat Application, which only the Refuge team can see.")
                        .font(.footnote)
                        .foregroundStyle(Theme.canvasDim)
                }
                .listRowBackground(Color.clear)
            }
            .refugeScreen()
            .navigationTitle(isNew ? "Create Profile" : "Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .bold()
                        .disabled(!canSave)
                }
            }
            .onAppear(perform: loadExisting)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        avatarData = CommunityStore.jpegData(from: data, maxDimension: 400, quality: 0.75)
                    }
                }
            }
        }
    }

    private func loadExisting() {
        guard let p = store.profile else { return }
        displayName = p.displayName
        lastName = p.lastName
        city = p.city
        state = p.state
        if let y = p.yearWidowed { shareYear = true; yearWidowed = y }
        children = p.childrenAtHome
        bio = p.bio
        avatarData = p.avatarData
        occupation = p.occupation
        church = p.church
        socialMedia = p.socialMedia
        isMilitary = p.isMilitaryOrFirstResponder
        if let s = p.retreatSeason { attendedRetreat = true; season = s }
        isRemarried = p.isRemarried
        if let y = p.remarriedYear { remarriedYear = y }
        spouseName = p.spouseName
    }

    private func save() {
        var profile = store.profile ?? UserProfile(displayName: "", city: "", state: "",
                                                   yearWidowed: nil, childrenAtHome: 0, bio: "")
        profile.displayName = displayName.trimmingCharacters(in: .whitespaces)
        profile.lastName = lastName.trimmingCharacters(in: .whitespaces)
        profile.city = city.trimmingCharacters(in: .whitespaces)
        profile.state = state.trimmingCharacters(in: .whitespaces)
        profile.yearWidowed = shareYear ? yearWidowed : nil
        profile.childrenAtHome = children
        profile.bio = bio.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.avatarData = avatarData
        profile.occupation = occupation.trimmingCharacters(in: .whitespaces)
        profile.church = church.trimmingCharacters(in: .whitespaces)
        profile.socialMedia = socialMedia.trimmingCharacters(in: .whitespaces)
        profile.isMilitaryOrFirstResponder = isMilitary
        profile.retreatSeason = attendedRetreat ? season : nil
        profile.isRemarried = isRemarried
        profile.remarriedYear = isRemarried ? remarriedYear : nil
        profile.spouseName = isRemarried ? spouseName.trimmingCharacters(in: .whitespaces) : ""
        let wasNew = store.profile == nil
        store.saveProfile(profile)
        dismiss()
        // First profile: offer notifications so team messages reach him.
        if wasNew, PushManager.shared.isAvailable, PushManager.shared.authorization == .notDetermined {
            Task { await PushManager.shared.requestPermission() }
        }
    }
}
