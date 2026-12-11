import Foundation
import CoreLocation

// MARK: - Ministry content (read-only, ships with the app / later from CMS)

enum EventKind: String, Codable, CaseIterable, Identifiable {
    case retreat, conference, gathering, outdoors, prayer, online

    var id: String { rawValue }

    var title: String {
        switch self {
        case .retreat: "Retreat"
        case .conference: "Conference"
        case .gathering: "Gathering"
        case .outdoors: "Outdoors"
        case .prayer: "Prayer"
        case .online: "Online"
        }
    }

    var icon: String {
        switch self {
        case .retreat: RetreatSeason.icon
        case .conference: "person.3.fill"
        case .gathering: "cup.and.saucer.fill"
        case .outdoors: "figure.hiking"
        case .prayer: "hands.sparkles.fill"
        case .online: "video.fill"
        }
    }
}

struct MinistryEvent: Identifiable, Hashable {
    let id: String
    let title: String
    let kind: EventKind
    let start: Date
    let end: Date?
    let venue: String
    let city: String
    let summary: String
    let details: String
    var linkedRetreatID: String? = nil
    /// Placeholder content – replace with the ministry's real calendar.
    var isSample: Bool = false

    var isPast: Bool { (end ?? start) < Calendar.current.startOfDay(for: .now) }
}

struct Retreat: Identifiable, Hashable {
    let id: String
    let title: String
    let season: String
    let start: Date
    let end: Date
    let venue: String
    let region: String
    let summary: String
    let whoFor: String
    let focuses: [String]
    /// Shared with attendees at the retreat. In production, validate on the server.
    let accessCode: String

    var isPast: Bool { end < Calendar.current.startOfDay(for: .now) }
}

struct ConferenceInfo {
    let title: String
    let start: Date
    let end: Date
    let venueNote: String
    let summary: String
    let pillars: [Pillar]

    struct Pillar: Identifiable, Hashable {
        var id: String { title }
        let icon: String
        let title: String
        let detail: String
    }
}

struct BlogPost: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let author: String
    let date: Date
    let readMinutes: Int
    let tag: String
    let icon: String
    let scripture: String
    let scriptureRef: String
    let paragraphs: [String]
}

struct LocalGroup: Identifiable, Hashable {
    let id: String
    let name: String
    let city: String
    let state: String
    let latitude: Double
    let longitude: Double
    let meets: String
    let venue: String
    let leader: String
    let focus: String
    var isSample: Bool = true

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
}

struct ResourceItem: Identifiable, Hashable {
    enum Category: String, CaseIterable { case ministries = "Partner Ministries", adults = "Books for Men", kids = "Books for Kids" }
    var id: String { title }
    let title: String
    let author: String?
    let category: Category
    let note: String
}

// MARK: - Member-generated content (persisted)

struct UserProfile: Codable, Identifiable, Equatable {
    /// Firebase Auth uid when connected; a local UUID string in offline mode.
    var id = UUID().uuidString
    /// First name (kept as `displayName` for compatibility with saved data).
    var displayName: String
    var city: String
    var state: String
    var yearWidowed: Int?
    var childrenAtHome: Int
    var bio: String
    var avatarData: Data?
    var joined = Date()
    // Public details (from the retreat application, safe to show other members)
    var occupation: String = ""
    var church: String = ""
    var socialMedia: String = ""
    var isMilitaryOrFirstResponder: Bool = false
    /// Refuge retreat season he attended ("Season 6"), if any. Self-reported.
    var retreatSeason: Int? = nil
    /// Remarriage: shown on the profile when he chooses to share it.
    var isRemarried: Bool = false
    var remarriedYear: Int? = nil
    var spouseName: String = ""
    var lastName: String = ""

    /// "First Last" – shown everywhere so members with the same first name can be told apart.
    var fullName: String {
        [displayName, lastName].map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    var remarriageText: String? {
        guard isRemarried else { return nil }
        var text = "Remarried"
        if let remarriedYear { text += " in \(remarriedYear)" }
        if !spouseName.trimmingCharacters(in: .whitespaces).isEmpty { text += " to \(spouseName)" }
        return text
    }

    var locationText: String {
        [city, state].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

extension UserProfile {
    // Custom decoding so profiles saved by earlier versions (without the newer fields) still load.
    enum CodingKeys: String, CodingKey {
        case id, displayName, city, state, yearWidowed, childrenAtHome, bio, avatarData, joined
        case occupation, church, socialMedia, isMilitaryOrFirstResponder, retreatSeason
        case isRemarried, remarriedYear, spouseName, lastName
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? ""
        city = try c.decodeIfPresent(String.self, forKey: .city) ?? ""
        state = try c.decodeIfPresent(String.self, forKey: .state) ?? ""
        yearWidowed = try c.decodeIfPresent(Int.self, forKey: .yearWidowed)
        childrenAtHome = try c.decodeIfPresent(Int.self, forKey: .childrenAtHome) ?? 0
        bio = try c.decodeIfPresent(String.self, forKey: .bio) ?? ""
        avatarData = try c.decodeIfPresent(Data.self, forKey: .avatarData)
        joined = try c.decodeIfPresent(Date.self, forKey: .joined) ?? Date()
        occupation = try c.decodeIfPresent(String.self, forKey: .occupation) ?? ""
        church = try c.decodeIfPresent(String.self, forKey: .church) ?? ""
        socialMedia = try c.decodeIfPresent(String.self, forKey: .socialMedia) ?? ""
        isMilitaryOrFirstResponder = try c.decodeIfPresent(Bool.self, forKey: .isMilitaryOrFirstResponder) ?? false
        retreatSeason = try c.decodeIfPresent(Int.self, forKey: .retreatSeason)
        isRemarried = try c.decodeIfPresent(Bool.self, forKey: .isRemarried) ?? false
        remarriedYear = try c.decodeIfPresent(Int.self, forKey: .remarriedYear)
        spouseName = try c.decodeIfPresent(String.self, forKey: .spouseName) ?? ""
        lastName = try c.decodeIfPresent(String.self, forKey: .lastName) ?? ""
    }
}

/// The REFUGE Retreat Application. Private: visible only to the member and Refuge admins.
/// Occupation, church, military/first-responder, social media and the portrait photo live
/// on the public `UserProfile`; everything here stays confidential.
struct RetreatApplication: Codable, Equatable {
    enum HoodieSize: String, Codable, CaseIterable, Identifiable {
        case s = "S", m = "M", l = "L", xl = "XL", xxl = "2XL", xxxl = "3XL", xxxxl = "4XL"
        var id: String { rawValue }
    }

    // Contact
    var fullName = ""
    var initials = ""
    var email = ""
    var mobilePhone = ""
    var street = ""
    var city = ""
    var state = ""
    var postalCode = ""
    // Your wife
    var wifeName = ""
    var wifeDateOfPassing: Date? = nil
    var causeOfDeath = ""
    var testimony = ""
    // Family
    var numberOfChildren: Int? = nil
    var childrenLiveWithMe: Bool? = nil
    var childrenNamesAndAges = ""
    var hasRemarried: Bool? = nil
    // Faith
    var willingToProvidePastorLetter: Bool? = nil
    var howDidYouHear = ""
    // Retreat logistics
    var hasFamilyPhoto = false
    var hoodieSize: HoodieSize? = nil
    var dietaryRestrictions = ""
    var emergencyName = ""
    var emergencyRelationship = ""
    var emergencyPhone = ""
    // Status
    var submittedAt: Date? = nil
    var updatedAt: Date? = nil

    static let textLimit = 2000

    /// Required items from the application that are still empty.
    func missingItems(profile: UserProfile?) -> [String] {
        func blank(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        var missing: [String] = []
        if blank(fullName) { missing.append("Name") }
        if blank(profile?.occupation ?? "") { missing.append("Occupation") }
        if blank(street) || blank(city) || blank(state) || blank(postalCode) { missing.append("Address") }
        if blank(email) { missing.append("Email") }
        if blank(mobilePhone) { missing.append("Mobile phone") }
        if blank(wifeName) { missing.append("Wife's name") }
        if wifeDateOfPassing == nil { missing.append("Date of wife's passing") }
        if blank(causeOfDeath) { missing.append("Cause of death") }
        if blank(testimony) { missing.append("Testimony/story") }
        if numberOfChildren == nil { missing.append("Number of children") }
        if childrenLiveWithMe == nil { missing.append("Do your children live with you?") }
        if blank(childrenNamesAndAges) { missing.append("Children's names and ages") }
        if hasRemarried == nil { missing.append("Have you remarried?") }
        if blank(profile?.church ?? "") { missing.append("Church") }
        if willingToProvidePastorLetter == nil { missing.append("Pastor recommendation letter") }
        if blank(howDidYouHear) { missing.append("How did you hear about us?") }
        if profile?.avatarData == nil { missing.append("Portrait photo") }
        if !hasFamilyPhoto { missing.append("Family photo") }
        if blank(initials) { missing.append("Initials") }
        if hoodieSize == nil { missing.append("Hoodie size") }
        if blank(dietaryRestrictions) { missing.append("Food allergies/dietary restrictions") }
        if blank(emergencyName) || blank(emergencyRelationship) || blank(emergencyPhone) { missing.append("Emergency contact") }
        return missing
    }

    static let requiredCount = 22
}

enum PostCategory: String, Codable, CaseIterable, Identifiable {
    case encouragement, prayer, fatherhood, question, testimony, outdoors

    var id: String { rawValue }

    var title: String {
        switch self {
        case .encouragement: "Encouragement"
        case .prayer: "Prayer Request"
        case .fatherhood: "Fatherhood"
        case .question: "Question"
        case .testimony: "Testimony"
        case .outdoors: "Get Outside"
        }
    }

    var icon: String {
        switch self {
        case .encouragement: "flame.fill"
        case .prayer: "hands.sparkles.fill"
        case .fatherhood: "figure.and.child.holdinghands"
        case .question: "questionmark.bubble.fill"
        case .testimony: "mountain.2.fill"
        case .outdoors: "tree.fill"
        }
    }
}

struct Reply: Codable, Identifiable, Equatable {
    var id = UUID()
    var authorID: String
    var authorName: String
    var body: String
    var date = Date()
}

struct CommunityPost: Codable, Identifiable, Equatable {
    var id = UUID()
    var authorID: String
    var authorName: String
    var authorLocation: String
    /// Author's retreat season at the time of posting, shown as a badge.
    var authorSeason: Int? = nil
    var category: PostCategory
    var title: String
    var body: String
    var date = Date()
    var replies: [Reply] = []
    var prayingIDs: Set<String> = []
}

struct RetreatPhoto: Codable, Identifiable, Equatable {
    var id = UUID()
    /// Local file name (offline mode).
    var fileName: String
    /// Firebase Storage path (online mode).
    var storagePath: String? = nil
    var caption: String
    var authorID: String
    var authorName: String
    var date = Date()
}

struct RetreatHighlight: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var body: String
    var authorID: String
    var authorName: String
    var date = Date()
}

struct RetreatMessage: Codable, Identifiable, Equatable {
    var id = UUID()
    var authorID: String
    var authorName: String
    var body: String
    var date = Date()
}

struct RetreatSpace: Codable, Equatable {
    var photos: [RetreatPhoto] = []
    var highlights: [RetreatHighlight] = []
    var messages: [RetreatMessage] = []
}

enum SystemAuthor {
    static let id = "refuge-team"
    static let name = "Refuge Team"
}

enum RetreatSeason {
    /// Seasons offered in the picker. Raise when Refuge holds more retreats.
    static let range = 1...30
    /// Symbol for retreats, Seasons and attendees (a film clapperboard: each retreat is a Season).
    static let icon = "movieclapper.fill"
    static func label(_ season: Int) -> String { "Season \(season)" }
}

/// A message from the Refuge team to all members, chosen members, or a group.
/// Recipients are resolved when it's sent, so a group message reaches the men who were
/// in that group at that moment.
struct AdminMessage: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var body: String
    var senderID: String
    var senderName: String
    var date = Date()
    /// True = every member (now and future). False = only `recipientIDs`.
    var audienceAll: Bool
    var recipientIDs: [String] = []
    /// Human description of who it went to, e.g. "Everyone", "Season 6 alumni", "3 members".
    var audienceLabel: String
}

/// Tags shown on profiles, posts and messages. Only admins can assign them.
/// Leadership: Admin (also grants the Admin Console), Staff, Guide — any combination.
/// Member status: Attendee, Invited or Prospect — at most one per member.
enum MemberRole: String, Codable, CaseIterable, Identifiable, Comparable {
    case admin, staff, guide, attendee, invited, prospect

    static let statuses: [MemberRole] = [.attendee, .invited, .prospect]
    var isStatus: Bool { MemberRole.statuses.contains(self) }

    var id: String { rawValue }
    var title: String {
        switch self {
        case .admin: "Admin"
        case .staff: "Staff"
        case .guide: "Guide"
        case .attendee: "Attendee"
        case .invited: "Invited"
        case .prospect: "Prospect"
        }
    }
    var icon: String {
        switch self {
        case .admin: "shield.lefthalf.filled"
        case .staff: "person.badge.key.fill"
        case .guide: "figure.hiking"
        case .attendee: RetreatSeason.icon
        case .invited: "envelope.open.fill"
        case .prospect: "binoculars.fill"
        }
    }
    private var order: Int { MemberRole.allCases.firstIndex(of: self) ?? 0 }
    static func < (a: MemberRole, b: MemberRole) -> Bool { a.order < b.order }
}

/// A shared YouTube video or photo-album link in the Media tab. Admins add and remove them.
struct MediaItem: Codable, Identifiable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case video, album
        var id: String { rawValue }
        var title: String { self == .video ? "Video" : "Photo Album" }
        var icon: String { self == .video ? "play.rectangle.fill" : "photo.on.rectangle.angled" }
    }

    var id = UUID()
    var kind: Kind
    var title: String
    var details: String = ""
    var url: String
    /// Album cover image: a Storage path ("media/{id}.jpg") or "local/{file}" offline.
    var coverPath: String? = nil
    /// Optional retreat Season this belongs to.
    var season: Int? = nil
    var addedBy: String
    var addedByName: String
    var date = Date()

    var link: URL? {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        return URL(string: trimmed.hasPrefix("http") ? trimmed : "https://\(trimmed)")
    }

    var youTubeID: String? { MediaItem.youTubeID(from: url) }

    var thumbnailURL: URL? {
        youTubeID.flatMap { URL(string: "https://img.youtube.com/vi/\($0)/hqdefault.jpg") }
    }

    /// Handles youtube.com/watch?v=, youtu.be/, /shorts/, /embed/ and /live/ links.
    static func youTubeID(from string: String) -> String? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let comps = URLComponents(string: trimmed.hasPrefix("http") ? trimmed : "https://\(trimmed)"),
              let host = comps.host?.lowercased() else { return nil }
        let parts = comps.path.split(separator: "/").map(String.init)
        var id: String?
        if host.hasSuffix("youtu.be") {
            id = parts.first
        } else if host.contains("youtube.com") || host.contains("youtube-nocookie.com") {
            if let v = comps.queryItems?.first(where: { $0.name == "v" })?.value {
                id = v
            } else if parts.count >= 2, ["shorts", "embed", "live", "v"].contains(parts[0]) {
                id = parts[1]
            }
        }
        guard let id, id.count >= 6,
              id.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else { return nil }
        return id
    }
}
