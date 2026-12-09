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
        case .retreat: "tent.fill"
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
    var displayName: String
    var city: String
    var state: String
    var yearWidowed: Int?
    var childrenAtHome: Int
    var bio: String
    var avatarData: Data?
    var joined = Date()

    var locationText: String {
        [city, state].filter { !$0.isEmpty }.joined(separator: ", ")
    }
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
