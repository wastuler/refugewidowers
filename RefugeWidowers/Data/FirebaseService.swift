import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

/// Thin wrapper around Firebase Auth, Firestore and Storage.
///
/// Firestore layout
/// ```
/// profiles/{uid}                          displayName, city, state, yearWidowed, childrenAtHome, bio, hasAvatar, joined
/// posts/{postId}                          CommunityPost (replies + prayingIDs stored inline)
/// reports/{id}                            postID, reporterID, date
/// retreats/{retreatId}/members/{uid}      code, displayName, joinedAt   (created only with the right code)
/// retreats/{retreatId}/photos/{id}        RetreatPhoto (image lives in Storage at storagePath)
/// retreats/{retreatId}/highlights/{id}    RetreatHighlight
/// retreats/{retreatId}/messages/{id}      RetreatMessage
/// applications/{uid}                      RetreatApplication (private: owner + admins only)
/// retreatSecrets/{retreatId}              code   (never readable by the app – checked by security rules)
/// admins/{uid}                            marks moderators
/// ```
/// Storage layout: `avatars/{uid}`, `applications/{uid}/family.jpg`, `retreats/{retreatId}/photos/{photoId}.jpg`
@MainActor
final class FirebaseService {

    /// Firebase is enabled only when GoogleService-Info.plist is in the app bundle.
    nonisolated static var hasConfigFile: Bool {
        Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil
    }

    static func makeIfConfigured() -> FirebaseService? {
        guard hasConfigFile else { return nil }
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        return FirebaseService()
    }

    private let db = Firestore.firestore()
    private let storage = Storage.storage()
    private var listeners: [String: ListenerRegistration] = [:]

    var uid: String? { Auth.auth().currentUser?.uid }

    // MARK: Auth

    /// Anonymous sign-in gives every install a stable account ID with no login screen.
    /// Upgrade to Sign in with Apple later by linking the credential to this user.
    func signIn() async throws -> String {
        if let uid = Auth.auth().currentUser?.uid { return uid }
        let result = try await Auth.auth().signInAnonymously()
        return result.user.uid
    }

    // MARK: Profiles

    private struct ProfileDTO: Codable {
        var displayName: String
        var city: String
        var state: String
        var yearWidowed: Int?
        var childrenAtHome: Int
        var bio: String
        var hasAvatar: Bool
        var joined: Date
        var occupation: String?
        var church: String?
        var socialMedia: String?
        var isMilitaryOrFirstResponder: Bool?
        var retreatSeason: Int?
        var isRemarried: Bool?
        var remarriedYear: Int?
        var spouseName: String?
        var lastName: String?
        var isSample: Bool?
    }

    func fetchProfile(uid: String) async throws -> UserProfile? {
        let snap = try await db.collection("profiles").document(uid).getDocument()
        guard snap.exists else { return nil }
        return try profile(from: snap)
    }

    private func profile(from snap: DocumentSnapshot) throws -> UserProfile {
        let uid = snap.documentID
        let dto = try snap.data(as: ProfileDTO.self)
        return UserProfile(id: uid, displayName: dto.displayName, city: dto.city, state: dto.state,
                           yearWidowed: dto.yearWidowed, childrenAtHome: dto.childrenAtHome,
                           bio: dto.bio, avatarData: nil, joined: dto.joined,
                           occupation: dto.occupation ?? "", church: dto.church ?? "",
                           socialMedia: dto.socialMedia ?? "",
                           isMilitaryOrFirstResponder: dto.isMilitaryOrFirstResponder ?? false,
                           retreatSeason: dto.retreatSeason,
                           isRemarried: dto.isRemarried ?? false,
                           remarriedYear: dto.remarriedYear,
                           spouseName: dto.spouseName ?? "",
                           lastName: dto.lastName ?? "")
    }

    func saveProfile(_ p: UserProfile, uploadAvatar: Bool) async throws {
        if uploadAvatar {
            if let data = p.avatarData {
                try await uploadImage(data, path: Self.avatarPath(p.id), authorID: p.id)
            } else {
                deleteImage(path: Self.avatarPath(p.id))
            }
        }
        let dto = ProfileDTO(displayName: p.displayName, city: p.city, state: p.state,
                             yearWidowed: p.yearWidowed, childrenAtHome: p.childrenAtHome,
                             bio: p.bio, hasAvatar: p.avatarData != nil, joined: p.joined,
                             occupation: p.occupation, church: p.church, socialMedia: p.socialMedia,
                             isMilitaryOrFirstResponder: p.isMilitaryOrFirstResponder,
                             retreatSeason: p.retreatSeason,
                             isRemarried: p.isRemarried,
                             remarriedYear: p.remarriedYear,
                             spouseName: p.spouseName,
                             lastName: p.lastName)
        try db.collection("profiles").document(p.id).setData(from: dto)
    }

    nonisolated static func avatarPath(_ uid: String) -> String { "avatars/\(uid)" }

    // MARK: Retreat application (private: owner + admins)

    nonisolated static func familyPhotoPath(_ uid: String) -> String { "applications/\(uid)/family.jpg" }

    func fetchApplication(uid: String) async throws -> RetreatApplication? {
        let snap = try await db.collection("applications").document(uid).getDocument()
        guard snap.exists else { return nil }
        return try snap.data(as: RetreatApplication.self)
    }

    func saveApplication(_ application: RetreatApplication, uid: String) throws {
        try db.collection("applications").document(uid).setData(from: application)
    }

    // MARK: Community board

    func listenToPosts(_ handler: @escaping ([CommunityPost]) -> Void) {
        let query = db.collection("posts").order(by: "date", descending: true).limit(to: 300)
        listen("posts", query, handler)
    }

    func createPost(_ post: CommunityPost) {
        do {
            try db.collection("posts").document(post.id.uuidString).setData(from: post)
        } catch {
            print("createPost failed: \(error)")
        }
    }

    func addReply(_ reply: Reply, to postID: UUID) {
        guard let encoded = try? Firestore.Encoder().encode(reply) else { return }
        db.collection("posts").document(postID.uuidString)
            .updateData(["replies": FieldValue.arrayUnion([encoded])])
    }

    func setPraying(_ praying: Bool, uid: String, postID: UUID) {
        let value = praying ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid])
        db.collection("posts").document(postID.uuidString).updateData(["prayingIDs": value])
    }

    func deletePost(_ id: UUID) {
        db.collection("posts").document(id.uuidString).delete()
    }

    func report(postID: UUID, reporterID: String) {
        _ = db.collection("reports").addDocument(data: [
            "postID": postID.uuidString,
            "reporterID": reporterID,
            "date": Timestamp(date: Date())
        ])
    }

    // MARK: Retreat spaces

    private func retreatDoc(_ id: String) -> DocumentReference {
        db.collection("retreats").document(id)
    }

    func isMember(of retreatID: String, uid: String) async -> Bool {
        let snap = try? await retreatDoc(retreatID).collection("members").document(uid).getDocument()
        return snap?.exists ?? false
    }

    /// Succeeds only if `code` matches retreatSecrets/{retreatID}.code (enforced by security rules).
    func join(retreatID: String, code: String, displayName: String, uid: String) async throws {
        try await retreatDoc(retreatID).collection("members").document(uid).setData([
            "code": code,
            "displayName": displayName,
            "joinedAt": Timestamp(date: Date())
        ])
    }

    func listenToSpace(_ retreatID: String,
                       photos: @escaping ([RetreatPhoto]) -> Void,
                       highlights: @escaping ([RetreatHighlight]) -> Void,
                       messages: @escaping ([RetreatMessage]) -> Void) {
        let base = retreatDoc(retreatID)
        listen("\(retreatID)/photos", base.collection("photos").order(by: "date", descending: true), photos)
        listen("\(retreatID)/highlights", base.collection("highlights").order(by: "date", descending: true), highlights)
        listen("\(retreatID)/messages", base.collection("messages").order(by: "date").limit(toLast: 500), messages)
    }

    func add<T: Encodable>(_ item: T, id: UUID, section: String, retreatID: String) {
        do {
            try retreatDoc(retreatID).collection(section).document(id.uuidString).setData(from: item)
        } catch {
            print("add \(section) failed: \(error)")
        }
    }

    func delete(id: UUID, section: String, retreatID: String) {
        retreatDoc(retreatID).collection(section).document(id.uuidString).delete()
    }

    // MARK: Storage

    func uploadImage(_ data: Data, path: String, authorID: String) async throws {
        let meta = StorageMetadata()
        meta.contentType = "image/jpeg"
        meta.customMetadata = ["authorID": authorID]
        _ = try await storage.reference(withPath: path).putDataAsync(data, metadata: meta)
    }

    func downloadImage(path: String) async throws -> Data {
        try await storage.reference(withPath: path).data(maxSize: 12 * 1024 * 1024)
    }

    func deleteImage(path: String) {
        storage.reference(withPath: path).delete { _ in }
    }

    // MARK: Admin (every call here is allowed by the security rules only for admins/{uid})

    func isAdmin(uid: String) async -> Bool {
        let snap = try? await db.collection("admins").document(uid).getDocument()
        return snap?.exists ?? false
    }

    func fetchAllProfiles() async throws -> [UserProfile] {
        let snap = try await db.collection("profiles").limit(to: 1000).getDocuments()
        return snap.documents.compactMap { try? profile(from: $0) }
            .sorted {
                let a = "\($0.lastName) \($0.displayName)", b = "\($1.lastName) \($1.displayName)"
                return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
            }
    }

    func fetchIDs(in collection: String) async throws -> Set<String> {
        let snap = try await db.collection(collection).getDocuments()
        return Set(snap.documents.map(\.documentID))
    }

    func setAdmin(_ isAdmin: Bool, uid: String, name: String) async throws {
        let doc = db.collection("admins").document(uid)
        if isAdmin {
            try await doc.setData(["name": name, "grantedAt": Timestamp(date: Date())])
        } else {
            try await doc.delete()
        }
    }

    func setBanned(_ banned: Bool, uid: String) async throws {
        let doc = db.collection("banned").document(uid)
        if banned {
            try await doc.setData(["bannedAt": Timestamp(date: Date())])
        } else {
            try await doc.delete()
        }
    }

    /// Deletes a member's profile, profile photo and every post they wrote.
    func deleteMemberContent(uid: String) async throws {
        let posts = try await db.collection("posts").whereField("authorID", isEqualTo: uid).getDocuments()
        let batch = db.batch()
        posts.documents.forEach { batch.deleteDocument($0.reference) }
        batch.deleteDocument(db.collection("profiles").document(uid))
        try await batch.commit()
        deleteImage(path: Self.avatarPath(uid))
    }

    func setReplies(_ replies: [Reply], postID: UUID) throws {
        let encoded = try replies.map { try Firestore.Encoder().encode($0) }
        db.collection("posts").document(postID.uuidString).updateData(["replies": encoded])
    }

    struct ReportItem: Identifiable, Hashable {
        let id: String
        let postID: UUID?
        let reporterID: String
        let date: Date
    }

    func fetchReports() async throws -> [ReportItem] {
        let snap = try await db.collection("reports").order(by: "date", descending: true).getDocuments()
        return snap.documents.map { doc in
            let data = doc.data()
            return ReportItem(id: doc.documentID,
                              postID: (data["postID"] as? String).flatMap(UUID.init(uuidString:)),
                              reporterID: data["reporterID"] as? String ?? "",
                              date: (data["date"] as? Timestamp)?.dateValue() ?? .distantPast)
        }
    }

    func deleteReport(id: String) async throws {
        try await db.collection("reports").document(id).delete()
    }

    func fetchApplications() async throws -> [(uid: String, application: RetreatApplication)] {
        let snap = try await db.collection("applications").getDocuments()
        return snap.documents.compactMap { doc in
            guard let app = try? doc.data(as: RetreatApplication.self) else { return nil }
            return (uid: doc.documentID, application: app)
        }
    }

    func deleteApplication(uid: String) async throws {
        try await db.collection("applications").document(uid).delete()
        deleteImage(path: Self.familyPhotoPath(uid))
    }

    struct RosterEntry: Identifiable, Hashable {
        let id: String       // uid
        let displayName: String
        let joinedAt: Date
    }

    func fetchRoster(retreatID: String) async throws -> [RosterEntry] {
        let snap = try await retreatDoc(retreatID).collection("members").getDocuments()
        return snap.documents.map { doc in
            let data = doc.data()
            return RosterEntry(id: doc.documentID,
                               displayName: data["displayName"] as? String ?? "Member",
                               joinedAt: (data["joinedAt"] as? Timestamp)?.dateValue() ?? .distantPast)
        }
        .sorted { $0.displayName < $1.displayName }
    }

    func removeFromRetreat(retreatID: String, uid: String) async throws {
        try await retreatDoc(retreatID).collection("members").document(uid).delete()
    }

    func fetchRetreatCode(retreatID: String) async throws -> String? {
        let snap = try await db.collection("retreatSecrets").document(retreatID).getDocument()
        return snap.data()?["code"] as? String
    }

    func setRetreatCode(_ code: String, retreatID: String) async throws {
        try await db.collection("retreatSecrets").document(retreatID).setData(["code": code])
    }

    // MARK: Team messages (announcements/{id})

    /// Messages for everyone plus messages addressed to this member, merged.
    /// Both queries avoid orderBy so no composite index is needed; sorted on device.
    func listenToMessages(uid: String, _ handler: @escaping ([AdminMessage]) -> Void) {
        var everyone: [AdminMessage] = []
        var direct: [AdminMessage] = []
        let emit = {
            var seen = Set<UUID>()
            let merged = (everyone + direct).filter { seen.insert($0.id).inserted }
            handler(merged.sorted { $0.date > $1.date })
        }
        let messages = db.collection("announcements")
        listen("messages/all", messages.whereField("audienceAll", isEqualTo: true).limit(to: 300)) { (m: [AdminMessage]) in
            everyone = m
            emit()
        }
        listen("messages/direct", messages.whereField("recipientIDs", arrayContains: uid).limit(to: 300)) { (m: [AdminMessage]) in
            direct = m
            emit()
        }
    }

    func sendAnnouncement(_ message: AdminMessage) throws {
        try db.collection("announcements").document(message.id.uuidString).setData(from: message)
    }

    func deleteAnnouncement(_ id: UUID) async throws {
        try await db.collection("announcements").document(id.uuidString).delete()
    }

    /// Admins: every message ever sent.
    func fetchAllAnnouncements() async throws -> [AdminMessage] {
        let snap = try await db.collection("announcements").order(by: "date", descending: true).getDocuments()
        return snap.documents.compactMap { try? $0.data(as: AdminMessage.self) }
    }

    // MARK: Roles (admins/{uid} grants admin powers; roles/{uid} holds staff / guide)

    /// Live map of uid → roles for everyone who has one. Small collections, read by all members.
    func listenToRoles(_ handler: @escaping ([String: Set<MemberRole>]) -> Void) {
        var admins = Set<String>()
        var labels: [String: Set<MemberRole>] = [:]
        let emit = {
            var all = labels
            for uid in admins { all[uid, default: []].insert(.admin) }
            handler(all)
        }
        listeners["roles/admins"]?.remove()
        listeners["roles/admins"] = db.collection("admins").addSnapshotListener { snap, _ in
            guard let snap else { return }
            admins = Set(snap.documents.map(\.documentID))
            emit()
        }
        listeners["roles/labels"]?.remove()
        listeners["roles/labels"] = db.collection("roles").addSnapshotListener { snap, _ in
            guard let snap else { return }
            var map: [String: Set<MemberRole>] = [:]
            for doc in snap.documents {
                var set = Set<MemberRole>()
                if doc.data()["staff"] as? Bool == true { set.insert(.staff) }
                if doc.data()["guide"] as? Bool == true { set.insert(.guide) }
                if let raw = doc.data()["status"] as? String,
                   let status = MemberRole(rawValue: raw), status.isStatus { set.insert(status) }
                if !set.isEmpty { map[doc.documentID] = set }
            }
            labels = map
            emit()
        }
    }

    /// Sets the Staff / Guide tags and member status for a member (admins only).
    func setRoleTags(staff: Bool, guide: Bool, status: MemberRole?, uid: String) async throws {
        let doc = db.collection("roles").document(uid)
        if staff || guide || status != nil {
            var data: [String: Any] = ["staff": staff, "guide": guide]
            if let status { data["status"] = status.rawValue }
            try await doc.setData(data)
        } else {
            try await doc.delete()
        }
    }

    // MARK: Media (media/{id}; album covers in Storage at media/{id}.jpg)

    func listenToMedia(_ handler: @escaping ([MediaItem]) -> Void) {
        listen("media", db.collection("media").order(by: "date", descending: true).limit(to: 500), handler)
    }

    func addMedia(_ item: MediaItem) throws {
        try db.collection("media").document(item.id.uuidString).setData(from: item)
    }

    func deleteMedia(_ item: MediaItem) async throws {
        try await db.collection("media").document(item.id.uuidString).delete()
        if let path = item.coverPath, !path.hasPrefix("local/") { deleteImage(path: path) }
    }

    nonisolated static func mediaCoverPath(_ id: UUID) -> String { "media/\(id.uuidString).jpg" }

    // MARK: Push tokens (fcmTokens/{uid}.tokens; read by the notifyTeamMessage Cloud Function)

    func saveFCMToken(_ token: String, uid: String) {
        db.collection("fcmTokens").document(uid).setData([
            "tokens": FieldValue.arrayUnion([token]),
            "updatedAt": Timestamp(date: Date())
        ], merge: true)
    }

    // MARK: Sample members (testing)

    /// Writes the bundled sample members as profiles (isSample: true) plus their tags.
    func addSampleMembers(_ members: [SampleMember]) async throws -> Int {
        let batch = db.batch()
        for m in members {
            let p = m.profile
            let dto = ProfileDTO(displayName: p.displayName, city: p.city, state: p.state,
                                 yearWidowed: p.yearWidowed, childrenAtHome: p.childrenAtHome,
                                 bio: p.bio, hasAvatar: false, joined: p.joined,
                                 occupation: p.occupation, church: p.church, socialMedia: "",
                                 isMilitaryOrFirstResponder: p.isMilitaryOrFirstResponder,
                                 retreatSeason: p.retreatSeason, isRemarried: p.isRemarried,
                                 remarriedYear: p.remarriedYear, spouseName: p.spouseName,
                                 lastName: p.lastName, isSample: true)
            try batch.setData(from: dto, forDocument: db.collection("profiles").document(m.id))
            if m.staff || m.guide || m.status != nil {
                var tags: [String: Any] = ["staff": m.staff, "guide": m.guide, "isSample": true]
                if let status = m.status { tags["status"] = status }
                batch.setData(tags, forDocument: db.collection("roles").document(m.id))
            }
        }
        try await batch.commit()
        return members.count
    }

    /// Deletes every profile marked isSample, and their tags.
    func removeSampleMembers() async throws -> Int {
        let snap = try await db.collection("profiles").whereField("isSample", isEqualTo: true).getDocuments()
        let batch = db.batch()
        for doc in snap.documents {
            batch.deleteDocument(doc.reference)
            batch.deleteDocument(db.collection("roles").document(doc.documentID))
        }
        try await batch.commit()
        return snap.documents.count
    }

    // MARK: Listeners

    private func listen<T: Decodable>(_ key: String, _ query: Query, _ handler: @escaping ([T]) -> Void) {
        listeners[key]?.remove()
        listeners[key] = query.addSnapshotListener { snapshot, error in
            guard let snapshot else {
                print("Listener \(key) error: \(error?.localizedDescription ?? "unknown")")
                return
            }
            handler(snapshot.documents.compactMap { try? $0.data(as: T.self) })
        }
    }

    func stopListening() {
        listeners.values.forEach { $0.remove() }
        listeners.removeAll()
    }
}
