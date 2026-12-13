import SwiftUI
import PhotosUI

/// The REFUGE Retreat Application, filled in inside the app.
/// Public answers (occupation, church, portrait, military / first responder, social media)
/// are saved to the member's profile; everything else stays private.
struct RetreatApplicationView: View {
    @Environment(CommunityStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var app = RetreatApplication()
    @State private var occupation = ""
    @State private var church = ""
    @State private var socialMedia = ""
    @State private var isMilitary = false
    @State private var portrait: Data?
    @State private var familyPhoto: Data?
    @State private var portraitItem: PhotosPickerItem?
    @State private var familyItem: PhotosPickerItem?
    @State private var loaded = false
    @State private var showMissing = false
    @State private var confirmSubmit = false
    @State private var savedNote: String?

    /// Profile with this screen's unsaved public answers applied, for the completeness check.
    private var previewProfile: UserProfile? {
        guard var p = store.profile else { return nil }
        p.occupation = occupation
        p.church = church
        p.avatarData = portrait
        return p
    }

    private var draft: RetreatApplication {
        var a = app
        a.hasFamilyPhoto = familyPhoto != nil
        return a
    }

    private var missing: [String] { draft.missingItems(profile: previewProfile) }
    private var completed: Int { RetreatApplication.requiredCount - missing.count }

    var body: some View {
        Form {
            introSection
            progressSection

            Section {
                TextField("First and last name", text: $app.fullName)
                    .textContentType(.name)
                TextField("Initials (first, middle, last – ABC)", text: $app.initials)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                TextField("Occupation", text: $occupation)
                    .textContentType(.jobTitle)
                Toggle("Current or former military member or first responder", isOn: $isMilitary)
            } header: {
                Text("About You")
            } footer: {
                Text("In honor of your service, we'd love to know if you've served. Occupation and service are shown on your profile.")
            }
            .listRowBackground(Theme.card)

            Section("Contact") {
                TextField("Email", text: $app.email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Mobile phone", text: $app.mobilePhone)
                    .textContentType(.telephoneNumber)
                    .keyboardType(.phonePad)
                TextField("Street address", text: $app.street)
                    .textContentType(.fullStreetAddress)
                TextField("City", text: $app.city)
                    .textContentType(.addressCity)
                HStack {
                    TextField("State", text: $app.state)
                        .textContentType(.addressState)
                    TextField("ZIP", text: $app.postalCode)
                        .textContentType(.postalCode)
                        .keyboardType(.numbersAndPunctuation)
                }
            }
            .listRowBackground(Theme.card)

            Section {
                TextField("Wife's name", text: $app.wifeName)
                optionalDatePicker
                TextField("Cause of death", text: $app.causeOfDeath)
                LimitedTextArea(prompt: "Your story…", text: $app.testimony,
                                limit: RetreatApplication.textLimit, minLines: 6)
            } header: {
                Text("Your Wife & Your Story")
            } footer: {
                Text("Summarize the story of you and your wife's life and the circumstances of her passing – whatever will help us get to know you and what you're looking for. This isn't about reliving the pain, but about honoring your favorite person.")
            }
            .listRowBackground(Theme.card)

            Section("Your Children") {
                Stepper("Number of children: \(app.numberOfChildren ?? 0)",
                        value: Binding(get: { app.numberOfChildren ?? 0 },
                                       set: { app.numberOfChildren = $0 }),
                        in: 0...20)
                YesNoPicker(title: "Do your children live with you?", value: $app.childrenLiveWithMe)
                LimitedTextArea(prompt: "Children's names and ages", text: $app.childrenNamesAndAges,
                                limit: RetreatApplication.textLimit, minLines: 3)
                YesNoPicker(title: "Have you remarried?", value: $app.hasRemarried)
            }
            .listRowBackground(Theme.card)

            Section("Faith") {
                TextField("Where do you attend church?", text: $church)
                YesNoPicker(title: "Willing to provide a letter of recommendation from your pastor / spiritual leader?",
                            value: $app.willingToProvidePastorLetter)
                LimitedTextArea(prompt: "How did you hear about us?", text: $app.howDidYouHear,
                                limit: RetreatApplication.textLimit, minLines: 2)
            }
            .listRowBackground(Theme.card)

            Section {
                photoRow(title: "Portrait of just you", caption: "Shown on your profile so brothers recognize you – we prefer faces over name tags.",
                         data: portrait, item: $portraitItem)
                photoRow(title: "You and your family", caption: "A cherished moment with your whole family, including your late wife. Private.",
                         data: familyPhoto, item: $familyItem)
            } header: {
                Text("Photos")
            }
            .listRowBackground(Theme.card)

            Section {
                Picker("Hoodie size", selection: $app.hoodieSize) {
                    Text("Select").tag(RetreatApplication.HoodieSize?.none)
                    ForEach(RetreatApplication.HoodieSize.allCases) { size in
                        Text(size.rawValue).tag(RetreatApplication.HoodieSize?.some(size))
                    }
                }
                LimitedTextArea(prompt: "Food allergies / dietary restrictions (or \"None\")",
                                text: $app.dietaryRestrictions,
                                limit: RetreatApplication.textLimit, minLines: 2)
                TextField("Social media link (optional)", text: $socialMedia)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("Preparing for the Path Ahead")
            } footer: {
                Text("If we move forward together, this saves you filling out more forms before the retreat.")
            }
            .listRowBackground(Theme.card)

            Section("Emergency Contact") {
                TextField("Full name", text: $app.emergencyName)
                TextField("Relationship", text: $app.emergencyRelationship)
                TextField("Phone number", text: $app.emergencyPhone)
                    .keyboardType(.phonePad)
            }
            .listRowBackground(Theme.card)

            submitSection
        }
        .appScreen()
        .navigationTitle("Retreat Application")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { saveDraft() }.bold()
            }
        }
        .onAppear(perform: loadExisting)
        .onChange(of: portraitItem) { _, item in
            load(item) { portrait = CommunityStore.jpegData(from: $0, maxDimension: 400, quality: 0.75) }
        }
        .onChange(of: familyItem) { _, item in
            load(item) { familyPhoto = CommunityStore.jpegData(from: $0, maxDimension: 1600) }
        }
        .confirmationDialog("Submit your application?", isPresented: $confirmSubmit, titleVisibility: .visible) {
            Button("Submit Application") { submit() }
        } message: {
            Text("The Refuge team will review it and reach out. You can still update your answers afterwards.")
        }
    }

    // MARK: Sections

    private var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("REFUGE Retreat Application")
                    .font(Theme.heading(22))
                Text("For widowers with children still in the home who refuse to waste their pain. We're not here to tell you it's going to be ok – we want to walk with you until you can say it yourself.")
                    .font(.subheadline)
                Label("Held in the strictest confidence. Only you and the Refuge team can see your answers, except the items marked as shown on your profile.",
                      systemImage: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Theme.highlight.opacity(0.45))
    }

    private var progressSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(completed) of \(RetreatApplication.requiredCount) required items")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if let submitted = store.application?.submittedAt {
                        PatchBadge(text: "Submitted \(submitted.formatted(date: .abbreviated, time: .omitted))",
                                   icon: "checkmark.seal.fill")
                    }
                }
                ProgressView(value: Double(completed), total: Double(RetreatApplication.requiredCount))
                    .tint(Theme.accent)
                if !missing.isEmpty {
                    Button(showMissing ? "Hide what's left" : "Show what's left") {
                        withAnimation { showMissing.toggle() }
                    }
                    .font(.caption.weight(.semibold))
                    if showMissing {
                        Text(missing.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Theme.card)
    }

    private var submitSection: some View {
        Section {
            Button {
                confirmSubmit = true
            } label: {
                Text(store.application?.submittedAt == nil ? "Submit Application" : "Update Submitted Application")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!missing.isEmpty)
            .listRowInsets(EdgeInsets())

            if let savedNote {
                Text(savedNote)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity)
            } else if !missing.isEmpty {
                Text("Finish the required items to submit. Tap Save any time to keep a draft.")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
                    .frame(maxWidth: .infinity)
            }
        }
        .listRowBackground(Color.clear)
    }

    @ViewBuilder
    private var optionalDatePicker: some View {
        if app.wifeDateOfPassing == nil {
            Button {
                app.wifeDateOfPassing = Calendar.current.startOfDay(for: .now)
            } label: {
                HStack {
                    Text("Date of wife's passing").foregroundStyle(Theme.text)
                    Spacer()
                    Text("Select").foregroundStyle(Theme.accent)
                }
            }
        } else {
            DatePicker("Date of wife's passing",
                       selection: Binding(get: { app.wifeDateOfPassing ?? .now },
                                          set: { app.wifeDateOfPassing = $0 }),
                       in: ...Date.now,
                       displayedComponents: .date)
        }
    }

    private func photoRow(title: String, caption: String, data: Data?, item: Binding<PhotosPickerItem?>) -> some View {
        PhotosPicker(selection: item, matching: .images) {
            HStack(spacing: 12) {
                Group {
                    if let data, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Image(systemName: "photo.badge.plus")
                            .font(.title2)
                            .foregroundStyle(Theme.accent)
                    }
                }
                .frame(width: 64, height: 64)
                .background(Theme.fill.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title).foregroundStyle(Theme.text)
                    Text(caption).font(.caption).foregroundStyle(Theme.secondaryText)
                }
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Actions

    private func load(_ item: PhotosPickerItem?, then apply: @escaping (Data) -> Void) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) { apply(data) }
        }
    }

    private func loadExisting() {
        guard !loaded else { return }
        loaded = true
        let p = store.profile
        app = store.application ?? RetreatApplication()
        if app.fullName.isEmpty { app.fullName = p?.fullName ?? "" }
        if app.city.isEmpty { app.city = p?.city ?? "" }
        if app.state.isEmpty { app.state = p?.state ?? "" }
        if app.numberOfChildren == nil, let kids = p?.childrenAtHome, kids > 0 { app.numberOfChildren = kids }
        if app.hasRemarried == nil, p?.isRemarried == true { app.hasRemarried = true }
        occupation = p?.occupation ?? ""
        church = p?.church ?? ""
        socialMedia = p?.socialMedia ?? ""
        isMilitary = p?.isMilitaryOrFirstResponder ?? false
        portrait = p?.avatarData
        familyPhoto = store.familyPhotoData
    }

    private func persist(submit: Bool) {
        if var p = store.profile {
            p.occupation = occupation.trimmingCharacters(in: .whitespaces)
            p.church = church.trimmingCharacters(in: .whitespaces)
            p.socialMedia = socialMedia.trimmingCharacters(in: .whitespaces)
            p.isMilitaryOrFirstResponder = isMilitary
            p.avatarData = portrait
            if let remarried = app.hasRemarried {
                p.isRemarried = remarried
                if !remarried { p.remarriedYear = nil; p.spouseName = "" }
            }
            store.saveProfile(p)
        }
        store.saveApplication(app, familyPhoto: familyPhoto, submit: submit)
    }

    private func saveDraft() {
        persist(submit: false)
        dismiss()
    }

    private func submit() {
        persist(submit: true)
        savedNote = "Submitted. Thank you for trusting us with your story."
    }
}

// MARK: - Small form controls

struct YesNoPicker: View {
    let title: String
    @Binding var value: Bool?

    var body: some View {
        Picker(title, selection: $value) {
            Text("Select").tag(Bool?.none)
            Text("Yes").tag(Bool?.some(true))
            Text("No").tag(Bool?.some(false))
        }
    }
}

/// Multi-line text with a character limit and counter (the application uses 2,000).
struct LimitedTextArea: View {
    let prompt: String
    @Binding var text: String
    var limit: Int = 2000
    var minLines: Int = 3

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            TextField(prompt, text: $text, axis: .vertical)
                .lineLimit(minLines...max(minLines, 14))
                .onChange(of: text) { _, newValue in
                    if newValue.count > limit { text = String(newValue.prefix(limit)) }
                }
            Text("\(text.count)/\(limit)")
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)
        }
    }
}
