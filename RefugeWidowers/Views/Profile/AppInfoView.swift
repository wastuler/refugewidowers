import SwiftUI
import UIKit

/// Version, build and environment details. Opened from Profile → About This App.
struct AppInfoView: View {
    @Environment(CommunityStore.self) private var store
    @State private var copied = false
    @State private var copiedID = false

    private let info = AppInfo.current

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                SectionHeader("App")
                InfoTable(rows: [
                    ("Version", info.version),
                    ("Build", info.build),
                    ("Built", info.buildDate),
                    ("Configuration", info.configuration),
                    ("Bundle ID", info.bundleID)
                ])

                SectionHeader("Device")
                InfoTable(rows: [
                    ("Model", info.deviceModel),
                    ("iOS", info.osVersion),
                    ("Language", info.locale),
                    ("Appearance", Theme.style.title)
                ])

                SectionHeader("Cloud")
                InfoTable(rows: [
                    ("Mode", store.isOnline ? "Firebase" : "Offline (on device)"),
                    ("Status", store.backendStatus.title),
                    ("Firebase project", info.firebaseProject ?? "Not configured"),
                    ("Member ID", store.profile?.id ?? "No profile"),
                    ("Role", store.isAdmin ? "Admin" : "Member")
                ])

                SectionHeader("Admin Setup")
                VStack(alignment: .leading, spacing: 10) {
                    Text("To make this account the first admin, copy the Member ID and create a document with that ID in the Firestore **admins** collection. After that, admins can promote other members from the Admin Console.")
                        .font(.footnote)
                        .foregroundStyle(Theme.canvasDim)
                    if let id = store.profile?.id {
                        Button {
                            UIPasteboard.general.string = id
                            withAnimation { copiedID = true }
                        } label: {
                            Label(copiedID ? "Member ID Copied" : "Copy Member ID",
                                  systemImage: copiedID ? "checkmark" : "person.text.rectangle")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                    #if DEBUG
                    if !store.isOnline {
                        Toggle("Admin test mode (offline, Debug builds only)", isOn: Binding(
                            get: { store.isAdmin },
                            set: { store.setAdminTestMode($0) }))
                            .font(.subheadline)
                    }
                    #endif
                }
                .ruggedCard()

                Button {
                    UIPasteboard.general.string = info.summary(store: store)
                    withAnimation { copied = true }
                } label: {
                    Label(copied ? "Copied" : "Copy Details for Support",
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(SecondaryButtonStyle())

                Text("© \(info.year) Renewed Joy Studios · Built for Refuge Widowers")
                    .font(.caption)
                    .foregroundStyle(Theme.stone)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle("About This App")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        HStack(spacing: 16) {
            Image(uiImage: AppInfo.appIcon ?? UIImage())
                .resizable()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Theme.canvas.opacity(0.15)))
            VStack(alignment: .leading, spacing: 4) {
                Text(info.displayName.themedCase).font(Theme.heading(26))
                Text("Version \(info.version) (\(info.build))")
                    .font(.subheadline)
                    .foregroundStyle(Theme.canvasDim)
            }
            Spacer(minLength: 0)
        }
        .ruggedCard()
    }
}

/// Label / value rows in a card. Long-press a value to copy it.
struct InfoTable: View {
    let rows: [(String, String)]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .firstTextBaseline) {
                    Text(row.0)
                        .foregroundStyle(Theme.canvasDim)
                    Spacer(minLength: 16)
                    Text(row.1)
                        .multilineTextAlignment(.trailing)
                        .textSelection(.enabled)
                }
                .font(.subheadline)
                .padding(.vertical, 10)
                if index < rows.count - 1 {
                    Divider().overlay(Theme.canvas.opacity(0.1))
                }
            }
        }
        .ruggedCard(padding: 14)
    }
}

/// Reads version and environment details from the bundle and device.
struct AppInfo {
    let displayName: String
    let version: String
    let build: String
    let bundleID: String
    let buildDate: String
    let configuration: String
    let deviceModel: String
    let osVersion: String
    let locale: String
    let firebaseProject: String?
    let year: String

    static let current = AppInfo()

    private init() {
        let bundle = Bundle.main
        displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Refuge"
        version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        bundleID = bundle.bundleIdentifier ?? "—"

        // The executable's modification time is when this build was linked.
        if let url = bundle.executableURL,
           let date = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date {
            buildDate = date.formatted(date: .abbreviated, time: .shortened)
        } else {
            buildDate = "—"
        }

        #if DEBUG
        configuration = "Debug"
        #else
        configuration = bundle.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt" ? "TestFlight" : "Release"
        #endif

        deviceModel = Self.modelIdentifier()
        osVersion = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        locale = Locale.current.identifier

        if let url = bundle.url(forResource: "GoogleService-Info", withExtension: "plist"),
           let dict = NSDictionary(contentsOf: url) {
            firebaseProject = dict["PROJECT_ID"] as? String
        } else {
            firebaseProject = nil
        }

        year = Date.now.formatted(.dateTime.year())
    }

    /// Hardware identifier such as "iPhone16,2" (or "Simulator (iPhone16,2)").
    private static func modelIdentifier() -> String {
        if let sim = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return "Simulator (\(sim))"
        }
        var systemInfo = utsname()
        uname(&systemInfo)
        let id = withUnsafeBytes(of: &systemInfo.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        return id.isEmpty ? UIDevice.current.model : id
    }

    static var appIcon: UIImage? {
        guard let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any],
              let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
              let files = primary["CFBundleIconFiles"] as? [String],
              let name = files.last else { return UIImage(named: "AppIcon") }
        return UIImage(named: name)
    }

    @MainActor
    func summary(store: CommunityStore) -> String {
        """
        \(displayName) \(version) (\(build)) – \(configuration)
        Built: \(buildDate)
        Bundle: \(bundleID)
        Device: \(deviceModel), \(osVersion), \(locale)
        Appearance: \(Theme.style.title)
        Cloud: \(store.isOnline ? "Firebase" : "Offline") – \(store.backendStatus.title)
        Firebase project: \(firebaseProject ?? "not configured")
        """
    }
}
