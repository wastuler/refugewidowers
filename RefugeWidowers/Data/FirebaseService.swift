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
    static var hasConfigFile: Bool {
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
    }

    func fetchProfile(uid: String) async throws -> UserProfile? {
        let snap = try await db.collection("profiles").document(uid).getDocument()
        guard snap.exists else { return nil }
        let dto = try snap.data(as: ProfileDTO.self)
        return UserProfile(id: uid, displayName: dto.displayName, city: dto.city, state: dto.state,
                           yearWidowed: dto.yearWidowed, childrenAtHome: dto.childrenAtHome,
                           bio: dto.bio, avatarData: nil, joined: dto.joined,
                           occupation: dto.occupation ?? "", church: dto.church ?? "",
                           socialMedia: dto.socialMedia ?? "",
                           isMilitaryOrFirstResponder: dto.isMilitaryOrFirstResponder ?? false,
                           retreatSeason: dto.retreatSeason)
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
                             retreatSeason: p.retreatSeason)
        try db.collection("profiles").document(p.id).setData(from: dto)
    }

    static func avatarPath(_ uid: String) -> String { "avatars/\(uid)" }

    // MARK: Retreat application (private: owner + admins)

    static func familyPhotoPath(_ uid: String) -> String { "applications/\(uid)/family.jpg" }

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
