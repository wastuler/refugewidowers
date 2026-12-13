import SwiftUI
import UIKit
import Observation

enum BackendStatus: Equatable {
    case local
    case connecting
    case online
    case failed(String)

    var title: String {
        switch self {
        case .local: "Offline mode"
        case .connecting: "Connecting…"
        case .online: "Connected"
        case .failed: "Connection problem"
        }
    }

    var detail: String {
        switch self {
        case .local: "Add GoogleService-Info.plist to share posts and photos with other members."
        case .connecting: "Signing in to Refuge Cloud."
        case .online: "Posts, photos and messages sync with your brothers."
        case .failed(let message): message
        }
    }
}

/// Single source of truth for member data: profile, community board, retreat spaces, RSVPs.
///
/// Two modes:
/// - **Online (Firebase):** when GoogleService-Info.plist is in the bundle. Board posts and
///   retreat spaces come from Firestore listeners; photos and avatars live in Storage.
/// - **Offline:** no config file. Everything is saved on this device only.
///
/// Views only use this class's public API, so they work the same in both modes.
@MainActor
@Observable
final class CommunityStore {

    var profile: UserProfile? = nil { didSet { save() } }
    var posts: [CommunityPost] = [] { didSet { save() } }
    var spaces: [String: RetreatSpace] = [:] { didSet { save() } }
    var unlockedRetreats: Set<String> = [] { didSet { save() } }
    var rsvps: Set<String> = [] { didSet { save() } }
    var blockedAuthors: Set<String> = [] { didSet { save() } }
    var hiddenPostIDs: Set<UUID> = [] { didSet { save() } }
    /// Private retreat application (member + Refuge admins only).
    var application: RetreatApplication? = nil { didSet { save() } }
    /// Family photo for the application; kept as a protected file, not in the JSON store.
    var familyPhotoData: Data? = nil
    /// Messages from the Refuge team addressed to this member.
    var inbox: [AdminMessage] = [] { didSet { save() } }
    var readMessageIDs: Set<UUID> = [] { didSet { save() } }
    /// Shared videos and photo albums.
    var media: [MediaItem] = [] { didSet { save() } }

    var backendStatus: BackendStatus = .local
    /// True when admins/{uid} exists in Firestore (or admin test mode is on offline).
    var isAdmin = false
    /// uid → leadership tags (Admin, Staff, Guide) for every member who has one.
    var memberRoles: [String: Set<MemberRole>] = [:]
    /// Offline only: tags assigned on this device for testing.
    var localRoles: [String: Set<MemberRole>] = [:] { didSet { save() } }
    /// Downloaded retreat photos keyed by Storage path.
    var remoteImages: [String: UIImage] = [:]
    /// Downloaded member avatars keyed by uid.
    var avatars: [String: Data] = [:]

    @ObservationIgnored private var remote: FirebaseService?
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private let imageCache = NSCache<NSString, UIImage>()
    @ObservationIgnored private var requestedImages = Set<String>()
    @ObservationIgnored private var requestedAvatars = Set<String>()
    @ObservationIgnored private var listeningSpaces = Set<String>()

    static let adminTestModeKey = "adminTestMode"

    var isOnline: Bool { remote != nil }

    init() {
        isLoading = true
        load()
        familyPhotoData = Self.readPrivateFile(Self.familyPhotoFile)
        remote = FirebaseService.makeIfConfigured()
        if remote == nil && posts.isEmpty { posts = Self.welcomePosts }
        isLoading = false
        save()
        if remote != nil {
            Task { await connect() }
        } else {
            isAdmin = UserDefaults.standard.bool(forKey: Self.adminTestModeKey)
        }
    }

    /// Offline only: lets you try the admin tools without Firebase (Debug builds).
    func setAdminTestMode(_ on: Bool) {
        guard remote == nil else { return }
        UserDefaults.standard.set(on, forKey: Self.adminTestModeKey)
        isAdmin = on
    }

    /// The Firebase service, available to admin screens only when signed in as an admin.
    var adminBackend: FirebaseService? { isAdmin ? remote : nil }

    func refreshAdminStatus() async {
        guard let remote, let uid = remote.uid else { return }
        isAdmin = await remote.isAdmin(uid: uid)
    }

    // MARK: Connection

    func connect() async {
        guard let remote else { return }
        backendStatus = .connecting
        do {
            let uid = try await remote.signIn()

            if var serverProfile = try await remote.fetchProfile(uid: uid) {
                if profile?.id == uid, let local = profile?.avatarData {
                    serverProfile.avatarData = local
                } else {
                    serverProfile.avatarData = try? await remote.downloadImage(path: FirebaseService.avatarPath(uid))
                }
                profile = serverProfile
            } else if var local = profile {
                // Profile created before Firebase was connected: move it to this account.
                local.id = uid
                profile = local
                try await remote.saveProfile(local, uploadAvatar: true)
            }

            await syncApplication(remote: remote, uid: uid)
            isAdmin = await remote.isAdmin(uid: uid)

            // Save this device's push token so Season / direct messages reach it.
            PushManager.shared.onToken = { [weak remote] token in
                remote?.saveFCMToken(token, uid: uid)
            }

            remote.listenToMedia { [weak self] items in
                self?.media = items
            }

            remote.listenToRoles { [weak self] roles in
                self?.memberRoles = roles
            }

            remote.listenToMessages(uid: uid) { [weak self] messages in
                self?.inbox = messages
            }

            remote.listenToPosts { [weak self] posts in
                self?.posts = posts
            }

            var memberOf = Set<String>()
            for retreat in SeedData.retreats {
                if await remote.isMember(of: retreat.id, uid: uid) { memberOf.insert(retreat.id) }
            }
            unlockedRetreats = memberOf
            memberOf.forEach { listenToSpace($0) }

            backendStatus = .online
        } catch {
            backendStatus = .failed(error.localizedDescription)
        }
    }

    /// Pulls the member's application from Firestore, or uploads a draft made offline.
    private func syncApplication(remote: FirebaseService, uid: String) async {
        if let server = try? await remote.fetchApplication(uid: uid) {
            application = server
            if server.hasFamilyPhoto, familyPhotoData == nil,
               let data = try? await remote.downloadImage(path: FirebaseService.familyPhotoPath(uid)) {
                familyPhotoData = data
                Self.writePrivateFile(data, name: Self.familyPhotoFile)
            }
        } else if let local = application {
            do {
                if let photo = familyPhotoData {
                    try await remote.uploadImage(photo, path: FirebaseService.familyPhotoPath(uid), authorID: uid)
                }
                try remote.saveApplication(local, uid: uid)
            } catch {
                fail(error)
            }
        }
    }

    private func listenToSpace(_ retreatID: String) {
        guard !listeningSpaces.contains(retreatID) else { return }
        listeningSpaces.insert(retreatID)
        remote?.listenToSpace(retreatID,
            photos: { [weak self] in self?.spaces[retreatID, default: RetreatSpace()].photos = $0 },
            highlights: { [weak self] in self?.spaces[retreatID, default: RetreatSpace()].highlights = $0 },
            messages: { [weak self] in self?.spaces[retreatID, default: RetreatSpace()].messages = $0 })
    }

    private func fail(_ error: Error) {
        print("Backend error: \(error)")
        backendStatus = .failed(error.localizedDescription)
    }

    // MARK: Profile

    var hasProfile: Bool { profile != nil }

    func saveProfile(_ newProfile: UserProfile) {
        var updated = newProfile
        if let uid = remote?.uid { updated.id = uid }
        let avatarChanged = updated.avatarData != profile?.avatarData
        profile = updated
        if var app = application, app.hasRemarried != updated.isRemarried {
            app.hasRemarried = updated.isRemarried
            saveApplication(app, familyPhoto: familyPhotoData)
        }
        guard let remote else { return }
        Task {
            do {
                try await remote.saveProfile(updated, uploadAvatar: avatarChanged)
            } catch {
                fail(error)
            }
        }
    }

    // MARK: Media

    /// Admins only. `cover` is an optional album cover photo.
    func addMedia(kind: MediaItem.Kind, title: String, details: String, url: String,
                  season: Int?, cover: Data?) async {
        guard isAdmin, let profile else { return }
        var item = MediaItem(kind: kind,
                             title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                             details: details.trimmingCharacters(in: .whitespacesAndNewlines),
                             url: url.trimmingCharacters(in: .whitespacesAndNewlines),
                             season: season, addedBy: profile.id, addedByName: profile.fullName)
        let jpeg = cover.flatMap { Self.jpegData(from: $0, maxDimension: 1200) }
        if let remote {
            do {
                if let jpeg {
                    let path = FirebaseService.mediaCoverPath(item.id)
                    try await remote.uploadImage(jpeg, path: path, authorID: profile.id)
                    remoteImages[path] = UIImage(data: jpeg)
                    item.coverPath = path
                }
                try remote.addMedia(item)
            } catch { fail(error) }
        } else {
            if let jpeg {
                let name = "media-\(item.id.uuidString).jpg"
                try? jpeg.write(to: Self.photosDirectory.appendingPathComponent(name), options: .atomic)
                item.coverPath = "local/\(name)"
            }
            media.insert(item, at: 0)
        }
    }

    func deleteMedia(_ item: MediaItem) async {
        if let remote {
            do { try await remote.deleteMedia(item) } catch { fail(error) }
        } else {
            if let path = item.coverPath, path.hasPrefix("local/") {
                try? FileManager.default.removeItem(
                    at: Self.photosDirectory.appendingPathComponent(String(path.dropFirst("local/".count))))
            }
            media.removeAll { $0.id == item.id }
        }
    }

    /// Album cover, downloading it the first time (online).
    func cover(for item: MediaItem) -> UIImage? {
        guard let path = item.coverPath else { return nil }
        if path.hasPrefix("local/") {
            let name = String(path.dropFirst("local/".count))
            if let cached = imageCache.object(forKey: name as NSString) { return cached }
            guard let image = UIImage(contentsOfFile: Self.photosDirectory.appendingPathComponent(name).path) else { return nil }
            imageCache.setObject(image, forKey: name as NSString)
            return image
        }
        if let image = remoteImages[path] { return image }
        if let data = Self.readDiskCache(path: path), let image = UIImage(data: data) {
            imageCache.setObject(image, forKey: path as NSString)
            return image
        }
        requestImage(path)
        return nil
    }

    // MARK: Member profiles

    @ObservationIgnored private var memberProfiles: [String: UserProfile] = [:]

    /// Another member's public profile (your own comes from `profile`). Cached per session.
    func loadMember(_ uid: String) async -> UserProfile? {
        if uid == profile?.id { return profile }
        if let cached = memberProfiles[uid] { return cached }
        guard let remote, let fetched = try? await remote.fetchProfile(uid: uid) else { return nil }
        memberProfiles[uid] = fetched
        return fetched
    }

    // MARK: Roles

    /// Tags to show for a member, in order Admin, Staff, Guide.
    func roles(for uid: String) -> [MemberRole] {
        var set = remote == nil ? localRoles[uid] ?? [] : memberRoles[uid] ?? []
        if remote == nil, isAdmin, uid == profile?.id { set.insert(.admin) }
        return set.sorted()
    }

    /// The member's status tag (Attendee, Invited or Prospect), if any.
    func status(for uid: String) -> MemberRole? { roles(for: uid).first { $0.isStatus } }

    /// Admins: set Staff / Guide and status on a member. (Admin is granted in Members → Make Admin.)
    func setRoleTags(staff: Bool, guide: Bool, status: MemberRole?, for uid: String) async throws {
        let status = status?.isStatus == true ? status : nil
        if let remote {
            try await remote.setRoleTags(staff: staff, guide: guide, status: status, uid: uid)
        } else {
            var set = localRoles[uid] ?? []
            if staff { set.insert(.staff) } else { set.remove(.staff) }
            if guide { set.insert(.guide) } else { set.remove(.guide) }
            MemberRole.statuses.forEach { set.remove($0) }
            if let status { set.insert(status) }
            localRoles[uid] = set.isEmpty ? nil : set
        }
    }

    // MARK: Team messages

    var unreadCount: Int { inbox.filter { !readMessageIDs.contains($0.id) }.count }

    func isRead(_ message: AdminMessage) -> Bool { readMessageIDs.contains(message.id) }

    func markRead(_ message: AdminMessage) { readMessageIDs.insert(message.id) }

    func markAllRead() { readMessageIDs.formUnion(inbox.map(\.id)) }

    /// Admins only. `recipientIDs` is ignored when `toEveryone` is true.
    func sendTeamMessage(title: String, body: String, toEveryone: Bool,
                         recipientIDs: [String], audienceLabel: String) {
        guard isAdmin, let profile else { return }
        let message = AdminMessage(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                   body: body.trimmingCharacters(in: .whitespacesAndNewlines),
                                   senderID: profile.id, senderName: profile.fullName,
                                   audienceAll: toEveryone,
                                   recipientIDs: toEveryone ? [] : Array(Set(recipientIDs)),
                                   audienceLabel: audienceLabel)
        if let remote {
            do { try remote.sendAnnouncement(message) } catch { fail(error) }
        } else {
            // Offline test mode: deliver to this device so it can be previewed.
            inbox.insert(message, at: 0)
        }
    }

    func deleteTeamMessage(_ id: UUID) async {
        if let remote {
            do { try await remote.deleteAnnouncement(id) } catch { fail(error) }
        } else {
            inbox.removeAll { $0.id == id }
        }
    }

    // MARK: Retreat application

    /// Saves the private application. Shared answers (city, state, number of children,
    /// year widowed if the member shows it) are copied to the public profile.
    func saveApplication(_ draft: RetreatApplication, familyPhoto: Data?, submit: Bool = false) {
        var app = draft
        app.updatedAt = .now
        app.hasFamilyPhoto = familyPhoto != nil
        if submit { app.submittedAt = .now }

        let photoChanged = familyPhoto != familyPhotoData
        familyPhotoData = familyPhoto
        if photoChanged { Self.writePrivateFile(familyPhoto, name: Self.familyPhotoFile) }
        application = app

        if var p = profile {
            p.city = app.city.isEmpty ? p.city : app.city
            p.state = app.state.isEmpty ? p.state : app.state
            if let n = app.numberOfChildren { p.childrenAtHome = n }
            if p.yearWidowed != nil, let date = app.wifeDateOfPassing {
                p.yearWidowed = Calendar.current.component(.year, from: date)
            }
            if p != profile { saveProfile(p) }
        }

        guard let remote else { return }
        Task {
            do {
                let uid = try await remote.signIn()
                let path = FirebaseService.familyPhotoPath(uid)
                if photoChanged {
                    if let familyPhoto {
                        try await remote.uploadImage(familyPhoto, path: path, authorID: uid)
                    } else {
                        remote.deleteImage(path: path)
                    }
                }
                try remote.saveApplication(app, uid: uid)
            } catch {
                fail(error)
            }
        }
    }

    /// Avatar for any member. Downloads from Storage on first request (online mode).
    func avatarData(for uid: String) -> Data? {
        if uid == SystemAuthor.id { return Self.teamAvatar() }
        if uid == profile?.id { return profile?.avatarData }
        if let data = avatars[uid] { return data }
        if let remote, uid != SystemAuthor.id, !requestedAvatars.contains(uid) {
            requestedAvatars.insert(uid)
            Task {
                if let data = try? await remote.downloadImage(path: FirebaseService.avatarPath(uid)) {
                    avatars[uid] = data
                }
            }
        }
        return nil
    }

    // MARK: Community board

    var visiblePosts: [CommunityPost] {
        posts
            .filter { !blockedAuthors.contains($0.authorID) && !hiddenPostIDs.contains($0.id) }
            .sorted { $0.date > $1.date }
    }

    func post(id: UUID) -> CommunityPost? { posts.first { $0.id == id } }

    /// `asTeam` (admins only) posts as "Refuge Team" for announcements.
    func addPost(category: PostCategory, title: String, body: String, asTeam: Bool = false) {
        guard let profile else { return }
        let team = asTeam && isAdmin
        let post = CommunityPost(authorID: team ? SystemAuthor.id : profile.id,
                                 authorName: team ? SystemAuthor.name : profile.fullName,
                                 authorLocation: team ? "" : profile.locationText,
                                 authorSeason: team ? nil : profile.retreatSeason, category: category,
                                 title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                 body: body.trimmingCharacters(in: .whitespacesAndNewlines))
        if let remote {
            remote.createPost(post)   // the posts listener shows it immediately
        } else {
            posts.insert(post, at: 0)
        }
    }

    func reply(to postID: UUID, body: String) {
        guard let profile else { return }
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let reply = Reply(authorID: profile.id, authorName: profile.fullName, body: text)
        if let remote {
            remote.addReply(reply, to: postID)
        } else if let index = posts.firstIndex(where: { $0.id == postID }) {
            posts[index].replies.append(reply)
        }
    }

    func togglePraying(_ postID: UUID) {
        guard let profile, let index = posts.firstIndex(where: { $0.id == postID }) else { return }
        let nowPraying = !posts[index].prayingIDs.contains(profile.id)
        if let remote {
            remote.setPraying(nowPraying, uid: profile.id, postID: postID)
        } else if nowPraying {
            posts[index].prayingIDs.insert(profile.id)
        } else {
            posts[index].prayingIDs.remove(profile.id)
        }
    }

    func isPraying(_ post: CommunityPost) -> Bool {
        guard let profile else { return false }
        return post.prayingIDs.contains(profile.id)
    }

    func isMine(_ authorID: String) -> Bool { profile?.id == authorID }

    /// Authors can remove their own content; admins can remove anyone's.
    func canModerate(_ authorID: String) -> Bool { isAdmin || isMine(authorID) }

    func deleteReply(_ replyID: UUID, from postID: UUID) {
        guard let index = posts.firstIndex(where: { $0.id == postID }) else { return }
        let remaining = posts[index].replies.filter { $0.id != replyID }
        if let remote {
            do { try remote.setReplies(remaining, postID: postID) } catch { fail(error) }
        } else {
            posts[index].replies = remaining
        }
    }

    func deletePost(_ postID: UUID) {
        if let remote {
            remote.deletePost(postID)
        } else {
            posts.removeAll { $0.id == postID }
        }
    }

    /// Hides the post for this member and (online) sends it to the moderation queue.
    func report(_ postID: UUID) {
        hiddenPostIDs.insert(postID)
        if let remote, let uid = profile?.id ?? remote.uid {
            remote.report(postID: postID, reporterID: uid)
        }
    }

    func block(_ authorID: String) {
        guard authorID != SystemAuthor.id, !isMine(authorID) else { return }
        blockedAuthors.insert(authorID)
    }

    // MARK: Events

    func isGoing(_ eventID: String) -> Bool { rsvps.contains(eventID) }

    func toggleRSVP(_ eventID: String) {
        if rsvps.contains(eventID) { rsvps.remove(eventID) } else { rsvps.insert(eventID) }
    }

    // MARK: Retreat private spaces

    /// Admins can open every retreat Refuge without a code.
    func isUnlocked(_ retreat: Retreat) -> Bool { isAdmin || unlockedRetreats.contains(retreat.id) }

    /// Starts syncing a Refuge the member (or an admin) is viewing.
    func openSpace(_ retreat: Retreat) {
        guard remote != nil, isUnlocked(retreat) else { return }
        listenToSpace(retreat.id)
    }

    /// Online: the server checks the code (see firestore.rules). Offline: checked on device.
    func unlock(_ retreat: Retreat, code: String) async -> Bool {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty else { return false }

        if let remote {
            do {
                let uid = try await remote.signIn()
                try await remote.join(retreatID: retreat.id, code: cleaned,
                                      displayName: profile?.fullName ?? "", uid: uid)
                unlockedRetreats.insert(retreat.id)
                listenToSpace(retreat.id)
                return true
            } catch {
                print("Unlock failed: \(error)")
                return false
            }
        }

        guard cleaned == retreat.accessCode.uppercased() else { return false }
        unlockedRetreats.insert(retreat.id)
        if spaces[retreat.id] == nil {
            spaces[retreat.id] = RetreatSpace(highlights: [
                RetreatHighlight(title: "Welcome to your retreat Refuge",
                                 body: "This space is just for the men who were at \(retreat.season). Post your photos, share what God did this weekend, and keep the conversation going with your brothers.",
                                 authorID: SystemAuthor.id, authorName: SystemAuthor.name)
            ])
        }
        return true
    }

    func space(for retreatID: String) -> RetreatSpace { spaces[retreatID] ?? RetreatSpace() }

    func addPhotos(_ datas: [Data], caption: String, to retreatID: String) async {
        guard let profile else { return }
        for data in datas {
            guard let jpeg = Self.jpegData(from: data, maxDimension: 1800) else { continue }
            let id = UUID()

            if let remote {
                let path = "retreats/\(retreatID)/photos/\(id.uuidString).jpg"
                do {
                    try await remote.uploadImage(jpeg, path: path, authorID: profile.id)
                    remoteImages[path] = UIImage(data: jpeg)
                    Self.writeDiskCache(jpeg, path: path)
                    let photo = RetreatPhoto(id: id, fileName: "", storagePath: path, caption: caption,
                                             authorID: profile.id, authorName: profile.fullName)
                    remote.add(photo, id: id, section: "photos", retreatID: retreatID)
                } catch {
                    fail(error)
                }
            } else {
                let name = "\(id.uuidString).jpg"
                do {
                    try jpeg.write(to: Self.photosDirectory.appendingPathComponent(name), options: .atomic)
                    let photo = RetreatPhoto(id: id, fileName: name, caption: caption,
                                             authorID: profile.id, authorName: profile.fullName)
                    spaces[retreatID, default: RetreatSpace()].photos.insert(photo, at: 0)
                } catch {
                    print("Photo save failed: \(error)")
                }
            }
        }
    }

    func deletePhoto(_ photo: RetreatPhoto, from retreatID: String) {
        if let remote {
            remote.delete(id: photo.id, section: "photos", retreatID: retreatID)
            if let path = photo.storagePath {
                remote.deleteImage(path: path)
                remoteImages[path] = nil
            }
        } else {
            try? FileManager.default.removeItem(at: Self.photosDirectory.appendingPathComponent(photo.fileName))
            imageCache.removeObject(forKey: photo.fileName as NSString)
            spaces[retreatID, default: RetreatSpace()].photos.removeAll { $0.id == photo.id }
        }
    }

    /// Returns the image if it's ready. Online photos download in the background and the
    /// view refreshes automatically when they arrive.
    func image(for photo: RetreatPhoto) -> UIImage? {
        if let path = photo.storagePath {
            if let image = remoteImages[path] { return image }
            if let cached = imageCache.object(forKey: path as NSString) { return cached }
            if let data = Self.readDiskCache(path: path), let image = UIImage(data: data) {
                imageCache.setObject(image, forKey: path as NSString)
                return image
            }
            requestImage(path)
            return nil
        }
        if let cached = imageCache.object(forKey: photo.fileName as NSString) { return cached }
        let url = Self.photosDirectory.appendingPathComponent(photo.fileName)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        imageCache.setObject(image, forKey: photo.fileName as NSString)
        return image
    }

    private func requestImage(_ path: String) {
        guard let remote, !requestedImages.contains(path) else { return }
        requestedImages.insert(path)
        Task {
            do {
                let data = try await remote.downloadImage(path: path)
                Self.writeDiskCache(data, path: path)
                remoteImages[path] = UIImage(data: data)
            } catch {
                requestedImages.remove(path)
            }
        }
    }

    func addHighlight(title: String, body: String, to retreatID: String) {
        guard let profile else { return }
        let h = RetreatHighlight(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                 body: body.trimmingCharacters(in: .whitespacesAndNewlines),
                                 authorID: profile.id, authorName: profile.fullName)
        if let remote {
            remote.add(h, id: h.id, section: "highlights", retreatID: retreatID)
        } else {
            spaces[retreatID, default: RetreatSpace()].highlights.insert(h, at: 0)
        }
    }

    func deleteHighlight(_ id: UUID, from retreatID: String) {
        if let remote {
            remote.delete(id: id, section: "highlights", retreatID: retreatID)
        } else {
            spaces[retreatID, default: RetreatSpace()].highlights.removeAll { $0.id == id }
        }
    }

    func deleteMessage(_ id: UUID, from retreatID: String) {
        if let remote {
            remote.delete(id: id, section: "messages", retreatID: retreatID)
        } else {
            spaces[retreatID, default: RetreatSpace()].messages.removeAll { $0.id == id }
        }
    }

    func sendMessage(_ text: String, to retreatID: String) {
        guard let profile else { return }
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        let message = RetreatMessage(authorID: profile.id, authorName: profile.fullName, body: body)
        if let remote {
            remote.add(message, id: message.id, section: "messages", retreatID: retreatID)
        } else {
            spaces[retreatID, default: RetreatSpace()].messages.append(message)
        }
    }

    // MARK: Persistence (device)

    private struct Snapshot: Codable {
        var profile: UserProfile?
        var posts: [CommunityPost]
        var spaces: [String: RetreatSpace]
        var unlockedRetreats: Set<String>
        var rsvps: Set<String>
        var blockedAuthors: Set<String>
        var hiddenPostIDs: Set<UUID>
        var application: RetreatApplication?
        var inbox: [AdminMessage]?
        var readMessageIDs: Set<UUID>?
        var localRoles: [String: Set<MemberRole>]?
        var media: [MediaItem]?
    }

    private static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static var storeURL: URL { documents.appendingPathComponent("refuge-store.json") }

    static var photosDirectory: URL {
        let url = documents.appendingPathComponent("RetreatPhotos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    private static var remoteCacheDirectory: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("RemoteImages", isDirectory: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    private static let familyPhotoFile = "family-photo.jpg"

    private static var privateDirectory: URL {
        let url = documents.appendingPathComponent("Private", isDirectory: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    private static func writePrivateFile(_ data: Data?, name: String) {
        let url = privateDirectory.appendingPathComponent(name)
        if let data {
            try? data.write(to: url, options: [.atomic, .completeFileProtection])
        } else {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static func readPrivateFile(_ name: String) -> Data? {
        try? Data(contentsOf: privateDirectory.appendingPathComponent(name))
    }

    private static func cacheURL(for path: String) -> URL {
        remoteCacheDirectory.appendingPathComponent(path.replacingOccurrences(of: "/", with: "_"))
    }

    private static func writeDiskCache(_ data: Data, path: String) {
        try? data.write(to: cacheURL(for: path), options: .atomic)
    }

    private static func readDiskCache(path: String) -> Data? {
        try? Data(contentsOf: cacheURL(for: path))
    }

    private func load() {
        guard let data = try? Data(contentsOf: Self.storeURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        profile = snap.profile
        posts = snap.posts
        spaces = snap.spaces
        unlockedRetreats = snap.unlockedRetreats
        rsvps = snap.rsvps
        blockedAuthors = snap.blockedAuthors
        hiddenPostIDs = snap.hiddenPostIDs
        application = snap.application
        inbox = snap.inbox ?? []
        readMessageIDs = snap.readMessageIDs ?? []
        localRoles = snap.localRoles ?? [:]
        media = snap.media ?? []
    }

    @ObservationIgnored private var pendingSave: Task<Void, Never>?

    /// Called on every change. Bursts of changes (a listener delivering many posts,
    /// several taps in a row) are combined into one write a moment later.
    private func save() {
        guard !isLoading else { return }
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes immediately (also used when the app moves to the background).
    func saveNow() {
        guard !isLoading else { return }
        pendingSave?.cancel()
        pendingSave = nil
        let snap = Snapshot(profile: profile, posts: posts, spaces: spaces,
                            unlockedRetreats: unlockedRetreats, rsvps: rsvps,
                            blockedAuthors: blockedAuthors, hiddenPostIDs: hiddenPostIDs,
                            application: application,
                            inbox: inbox, readMessageIDs: readMessageIDs,
                            localRoles: localRoles, media: media)
        guard let data = try? JSONEncoder().encode(snap) else { return }
        let url = Self.storeURL
        Task.detached(priority: .utility) {
            do {
                try data.write(to: url, options: [.atomic, .completeFileProtection])
            } catch {
                print("Store save failed: \(error)")
            }
        }
    }

    // MARK: Helpers

    private static var teamAvatarCache: Data?

    /// The Refuge logo on a dark disc, used as the "Refuge Team" avatar.
    static func teamAvatar() -> Data? {
        if let cached = teamAvatarCache { return cached }
        guard let mark = UIImage(named: "RefugeMark")?
                .withTintColor(UIColor.white, renderingMode: .alwaysOriginal)
        else { return nil }
        let size = CGSize(width: 120, height: 120)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(Theme.accent).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            mark.draw(in: CGRect(x: 16, y: 16, width: 88, height: 88))
        }
        let data = image.pngData()
        teamAvatarCache = data
        return data
    }

    static func jpegData(from data: Data, maxDimension: CGFloat, quality: CGFloat = 0.8) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let size = image.size
        let scale = min(1, maxDimension / max(size.width, size.height))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    private static let welcomePosts: [CommunityPost] = [
        CommunityPost(authorID: SystemAuthor.id, authorName: SystemAuthor.name,
                      authorLocation: "North Georgia", category: .encouragement,
                      title: "Welcome to the campfire",
                      body: "This board is for widowed men to encourage one another, ask for prayer, swap advice on raising kids alone, and point each other to Jesus. Introduce yourself – tell us your name, where you're from, and your kids' names so we can pray for them.\n\nGround rules: be honest, be kind, keep what's shared here in confidence.",
                      date: .ymd(2026, 12, 1))
    ]
}
