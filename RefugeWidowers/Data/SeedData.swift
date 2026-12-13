import Foundation

/// Content that ships with the app. Retreat, conference and resource details come from
/// refugewidowers.com (Dec 2026). Items marked `isSample` and the blog posts are
/// placeholders written for this build – replace them with the ministry's own content.
enum SeedData {

    enum Links {
        static let website = URL(string: "https://www.refugewidowers.com")!
        static let apply   = URL(string: "https://www.refugewidowers.com/apply")!
        static let sponsor = URL(string: "https://www.refugewidowers.com/sponsor")!
        static let contact = URL(string: "https://www.refugewidowers.com/contact")!
        static let guides  = URL(string: "https://www.refugewidowers.com/guides")!
        static let about   = URL(string: "https://www.refugewidowers.com/about")!
    }

    // MARK: Retreats

    static let retreatFocuses = [
        "A brotherhood of men who understand your loss",
        "Encouragement and comfort from Scripture",
        "Prayer over each man and his children",
        "Resources for leading your kids through grief",
        "Rest, and friendships that last beyond the weekend"
    ]

    static let retreats: [Retreat] = [
        Retreat(id: "fall-2026",
                title: "Fall Retreat",
                season: "Fall 2026",
                start: .ymd(2026, 11, 9), end: .ymd(2026, 11, 12, hour: 12),
                venue: "Lake Lanier",
                region: "North Georgia",
                summary: "Days set apart on the shores of Lake Lanier for Christian widowers still raising children at home. Every guest spot is sponsored by ministry partners.",
                whoFor: "Christian widowers with children still in the home.",
                focuses: retreatFocuses,
                accessCode: "LANIER-FALL26"),
        Retreat(id: "spring-2027",
                title: "Spring Retreat",
                season: "Spring 2027",
                start: .ymd(2027, 2, 22), end: .ymd(2027, 2, 25, hour: 12),
                venue: "Lake Lanier",
                region: "North Georgia",
                summary: "Four days on Lake Lanier with men who know the road you're on. Every guest spot is sponsored by ministry partners, so there's no cost to the men who come.",
                whoFor: "Christian widowers with children still in the home.",
                focuses: retreatFocuses,
                accessCode: "LANIER-SPR27")
    ]

    // MARK: Conference

    static let conference = ConferenceInfo(
        title: "National Conference",
        start: .ymd(2027, 7, 30),
        end: .ymd(2027, 7, 31, hour: 17),
        venueNote: "Venue and registration details are coming soon.",
        summary: "Widowers from across the country gathering under one roof – for worship, for teaching that's honest about grief, and for the brotherhood that keeps a man standing.",
        pillars: [
            .init(icon: "music.note", title: "Worship", detail: "Lifting our eyes together to the God who sees widowers."),
            .init(icon: "book.closed.fill", title: "Teaching", detail: "Straight talk on grief, faith and the road ahead."),
            .init(icon: "figure.and.child.holdinghands", title: "Fatherhood", detail: "Sessions on leading kids who are grieving too."),
            .init(icon: "person.3.fill", title: "Brotherhood", detail: "Reconnect with retreat brothers and meet new ones.")
        ])

    static let conferenceEventID = "conference-2027"

    // MARK: Events

    static let events: [MinistryEvent] = [
        MinistryEvent(id: "e-fall-2026", title: "Fall Retreat – Lake Lanier", kind: .retreat,
                      start: .ymd(2026, 11, 9), end: .ymd(2026, 11, 12),
                      venue: "Lake Lanier", city: "North Georgia",
                      summary: "Signature retreat for widowers with children at home.",
                      details: "Our fall retreat on Lake Lanier. Attendees can visit the private Retreat Refuge for photos, highlights and messages from the weekend.",
                      linkedRetreatID: "fall-2026"),
        MinistryEvent(id: "e-christmas-call", title: "Christmas Season Check-In", kind: .online,
                      start: .ymd(2026, 12, 17, hour: 20), end: nil,
                      venue: "Video call", city: "Online",
                      summary: "The holidays hit different. Come as you are.",
                      details: "A short evening call for any widower in the community. We'll share where we are, read a passage together and pray for each other and our kids heading into Christmas.",
                      isSample: true),
        MinistryEvent(id: "e-breakfast-jan", title: "Brotherhood Breakfast", kind: .gathering,
                      start: .ymd(2027, 1, 9, hour: 8), end: nil,
                      venue: "Local diner", city: "Gainesville, GA",
                      summary: "Eggs, coffee and honest conversation.",
                      details: "A Saturday breakfast for retreat alumni and any widower in the area. No agenda beyond being together, a short devotion and prayer.",
                      isSample: true),
        MinistryEvent(id: "e-prayer-jan", title: "Fathers' Prayer Call", kind: .prayer,
                      start: .ymd(2027, 1, 14, hour: 20), end: nil,
                      venue: "Phone / video", city: "Online",
                      summary: "Thirty minutes praying for our kids by name.",
                      details: "Single dads praying for each other's children. Bring your kids' names and what they're carrying right now.",
                      isSample: true),
        MinistryEvent(id: "e-spring-2027", title: "Spring Retreat – Lake Lanier", kind: .retreat,
                      start: .ymd(2027, 2, 22), end: .ymd(2027, 2, 25),
                      venue: "Lake Lanier", city: "North Georgia",
                      summary: "Four days with men who understand. Guest spots are sponsored.",
                      details: "Designed for Christian widowers who still have children at home. Apply through the Retreats section.",
                      linkedRetreatID: "spring-2027"),
        MinistryEvent(id: "e-fishing-mar", title: "Lake Lanier Fishing Morning", kind: .outdoors,
                      start: .ymd(2027, 3, 20, hour: 7), end: nil,
                      venue: "Lake Lanier boat ramp", city: "Buford, GA",
                      summary: "Lines in the water, kids welcome.",
                      details: "Bring your kids and a rod. We'll fish till lunch, cook out at the ramp and close in prayer. Loaner gear available.",
                      isSample: true),
        MinistryEvent(id: "e-trail-apr", title: "Trail Day at Amicalola Falls", kind: .outdoors,
                      start: .ymd(2027, 4, 17, hour: 9), end: nil,
                      venue: "Amicalola Falls State Park", city: "Dawsonville, GA",
                      summary: "A father-and-kids hike to the top of the falls.",
                      details: "A family-paced hike with lunch at the top. Strollers can take the paved route; everyone else takes the stairs.",
                      isSample: true),
        MinistryEvent(id: conferenceEventID, title: "National Conference", kind: .conference,
                      start: .ymd(2027, 7, 30), end: .ymd(2027, 7, 31),
                      venue: "Location to be announced", city: "TBA",
                      summary: "Widowers from across the country under one roof.",
                      details: "Two days of worship, teaching and brotherhood. Details and registration are coming soon.")
    ]

    // MARK: Blog (placeholder posts written for this build)

    static let blogPosts: [BlogPost] = [
        BlogPost(id: "empty-chair", title: "The Empty Chair at Christmas",
                 subtitle: "Making room for grief and joy at the same table",
                 author: "Refuge Team", date: .ymd(2026, 12, 1), readMinutes: 4,
                 tag: "Holidays", icon: "snowflake",
                 scripture: "Blessed be God, even the Father of our Lord Jesus Christ, the Father of mercies, and the God of all comfort; Who comforteth us in all our tribulation, that we may be able to comfort them which are in any trouble.",
                 scriptureRef: "2 Corinthians 1:3-4",
                 paragraphs: [
                    "There's a chair at the table nobody sits in. Your kids notice it. You notice it more. December has a way of turning up the volume on everything you miss.",
                    "You don't have to choose between grieving and celebrating. Your kids need to see both from you – that it's right to miss Mom, and that Christ's birth is still good news in a house that hurts.",
                    "Keep one tradition she loved. Let one go if it's too heavy this year. Start one new thing with the kids that belongs to this chapter of your family.",
                    "And call a brother. The man who's walked this road ahead of you knows the second week of December is worse than the first. Let him carry some of it."
                 ]),
        BlogPost(id: "dont-fake-fine", title: "Don't Fake the Fine",
                 subtitle: "Why the strongest thing a widower can do is ask for help",
                 author: "Refuge Team", date: .ymd(2026, 11, 18), readMinutes: 5,
                 tag: "Grief", icon: "figure.stand",
                 scripture: "The LORD is nigh unto them that are of a broken heart; and saveth such as be of a contrite spirit.",
                 scriptureRef: "Psalm 34:18",
                 paragraphs: [
                    "Most of us were raised to handle it. Fix the problem, provide for the family, don't make a scene. Then the worst day of your life comes and there's nothing to fix.",
                    "So we say \"I'm fine.\" At work, at church, to our kids. It's the easiest answer and the least true one.",
                    "Scripture never asks a grieving man to pretend. David wept. Jesus wept. The Lord draws near to the brokenhearted – not to the men who have it together.",
                    "Asking for help isn't weakness. It's obedience. It's letting the body of Christ do what it was built to do. Start small: tell one brother the truth today."
                 ]),
        BlogPost(id: "little-hearts", title: "Leading Little Hearts Through Loss",
                 subtitle: "You're grieving and parenting grievers at the same time",
                 author: "Refuge Team", date: .ymd(2026, 10, 28), readMinutes: 6,
                 tag: "Fatherhood", icon: "figure.and.child.holdinghands",
                 scripture: "A father of the fatherless, and a judge of the widows, is God in his holy habitation.",
                 scriptureRef: "Psalm 68:5",
                 paragraphs: [
                    "Your kids are watching how you grieve. That's not pressure – it's an opportunity to show them that faith and tears can live in the same house.",
                    "Say her name. Kids often stop talking about their mom because they're afraid it'll make Dad sad. Tell them the stories. Let them hear you laugh about her.",
                    "Expect grief to resurface at every new stage – a first day of school, a graduation, a wedding. That isn't regression. It's love finding new ground.",
                    "And remember: you are not their only father. God calls Himself a Father to the fatherless and a defender of the widowed. He's in this with you."
                 ]),
        BlogPost(id: "through-the-waters", title: "Through the Waters",
                 subtitle: "God doesn't promise a way around grief – He promises a way through",
                 author: "Refuge Team", date: .ymd(2026, 10, 7), readMinutes: 4,
                 tag: "Faith", icon: "water.waves",
                 scripture: "When thou passest through the waters, I will be with thee; and through the rivers, they shall not overflow thee.",
                 scriptureRef: "Isaiah 43:2",
                 paragraphs: [
                    "Notice the word: through. Not around, not over, not someday-it-won't-matter. Through.",
                    "Some days the water is up to your chest and the current is strong. The promise isn't that you won't get wet. It's that you won't be swept away – and you won't be alone in the river.",
                    "Walking through takes time. Don't let anyone put a schedule on your grief, including you. Keep putting one foot down on solid rock, and let your brothers hold the rope."
                 ]),
        BlogPost(id: "two-better", title: "Two Are Better Than One",
                 subtitle: "Brotherhood isn't a nice extra. It's survival gear.",
                 author: "Refuge Team", date: .ymd(2026, 9, 16), readMinutes: 3,
                 tag: "Brotherhood", icon: "person.2.fill",
                 scripture: "Two are better than one; because they have a good reward for their labour. For if they fall, the one will lift up his fellow: but woe to him that is alone when he falleth.",
                 scriptureRef: "Ecclesiastes 4:9-10",
                 paragraphs: [
                    "Nobody heads into the backcountry alone. You bring a partner, you tell someone your route, you pack for the storm you hope won't come.",
                    "Grief is backcountry. The men who make it through are rarely the toughest – they're the ones who didn't go it alone.",
                    "Find your partner. Post on the community board, join a local group, apply for a retreat. Somebody out there is a few miles ahead of you and ready to wait up."
                 ])
    ]

    // MARK: Local groups (sample data – replace with real chapters)

    static let groups: [LocalGroup] = [
        LocalGroup(id: "g-gainesville", name: "Lake Lanier Brothers", city: "Gainesville", state: "GA",
                   latitude: 34.2979, longitude: -83.8241, meets: "2nd & 4th Saturday, 8:00 AM",
                   venue: "Church fellowship hall", leader: "Retreat alumni team", focus: "Breakfast, Scripture and prayer"),
        LocalGroup(id: "g-atlanta", name: "Atlanta Widowers Fellowship", city: "Atlanta", state: "GA",
                   latitude: 33.7490, longitude: -84.3880, meets: "Every Tuesday, 7:00 PM",
                   venue: "Midtown church campus", leader: "Volunteer guide", focus: "Small group study & single-dad support"),
        LocalGroup(id: "g-gwinnett", name: "Gwinnett Dads Group", city: "Lawrenceville", state: "GA",
                   latitude: 33.9562, longitude: -83.9880, meets: "1st Thursday, 6:30 PM",
                   venue: "Coffee shop back room", leader: "Volunteer guide", focus: "Fathers raising kids after loss"),
        LocalGroup(id: "g-greenville", name: "Upstate Brotherhood", city: "Greenville", state: "SC",
                   latitude: 34.8526, longitude: -82.3940, meets: "Every other Monday, 7:00 PM",
                   venue: "Host home", leader: "Volunteer guide", focus: "Prayer & accountability"),
        LocalGroup(id: "g-knoxville", name: "Smoky Mountain Widowers", city: "Knoxville", state: "TN",
                   latitude: 35.9606, longitude: -83.9207, meets: "Monthly Saturday hike",
                   venue: "Trailheads around the Smokies", leader: "Volunteer guide", focus: "Hiking & fellowship"),
        LocalGroup(id: "g-charlotte", name: "Queen City Brothers", city: "Charlotte", state: "NC",
                   latitude: 35.2271, longitude: -80.8431, meets: "Wednesdays, 6:30 AM",
                   venue: "Church café", leader: "Volunteer guide", focus: "Early-morning devotional"),
        LocalGroup(id: "g-nashville", name: "Music City Widowers", city: "Nashville", state: "TN",
                   latitude: 36.1627, longitude: -86.7816, meets: "2nd Sunday, 4:00 PM",
                   venue: "Host church", leader: "Volunteer guide", focus: "Family cookouts & small group"),
        LocalGroup(id: "g-birmingham", name: "Magic City Brotherhood", city: "Birmingham", state: "AL",
                   latitude: 33.5186, longitude: -86.8104, meets: "Every Thursday, 7:00 PM",
                   venue: "Church campus", leader: "Volunteer guide", focus: "Grief study & prayer"),
        LocalGroup(id: "g-dallas", name: "North Texas Widowers", city: "Dallas", state: "TX",
                   latitude: 32.7767, longitude: -96.7970, meets: "1st & 3rd Tuesday, 7:00 PM",
                   venue: "Host church", leader: "Volunteer guide", focus: "Single dads & small group")
    ]

    // MARK: Resources (from the ministry's Resources page)

    static let resources: [ResourceItem] = [
        .init(title: "Nothing Is Wasted Ministries", author: nil, category: .ministries,
              note: "Content, community and coaching for people walking through loss and major transitions."),
        .init(title: "Never Alone Widows", author: nil, category: .ministries,
              note: "Retreats, gatherings, local chapters and online support for widows."),
        .init(title: "Perspective Ministries", author: nil, category: .ministries,
              note: "Biblical help for the practical, emotional and spiritual needs of widows and fatherless families."),
        .init(title: "Daily Life Principles Bible", author: "Charles Stanley", category: .adults,
              note: "NKJV with 365 daily readings and devotional notes."),
        .init(title: "Through the Eyes of a Lion", author: "Levi Lusko", category: .adults,
              note: "A pastor's memoir about finding hope and purpose after loss."),
        .init(title: "Heaven", author: "Randy Alcorn", category: .adults,
              note: "A biblical look at the New Earth – free of sin, suffering and death."),
        .init(title: "Suffer Strong", author: "Katherine & Jay Wolf", category: .adults,
              note: "On trusting God with suffering and an unknown future."),
        .init(title: "The Path of Loneliness", author: "Elisabeth Elliot", category: .adults,
              note: "Hope and practical help for the loneliness that follows loss."),
        .init(title: "A Grief Observed", author: "C.S. Lewis", category: .adults,
              note: "Lewis's raw journal of faith and grief after his wife's death."),
        .init(title: "Heaven for Kids", author: "Randy Alcorn", category: .kids,
              note: "Questions and answers about heaven for ages 8–12."),
        .init(title: "Hinds' Feet on High Places (Illustrated)", author: "Hannah Hurnard", category: .kids,
              note: "Much-Afraid's allegorical journey with the Shepherd."),
        .init(title: "Emily Lost Someone She Loved", author: "Kathleen Fucci", category: .kids,
              note: "A grieving girl discovers God is close."),
        .init(title: "Someone I Love Died", author: "Christine Harder Tangvald", category: .kids,
              note: "For ages 4–8, with a memory book kids fill in.")
    ]

    // MARK: FAQ (starter answers drawn from the ministry's site – have the team review)

    struct FAQ: Identifiable, Hashable {
        var id: String { question }
        let question: String
        let answer: String
    }

    static let faqs: [FAQ] = [
        FAQ(question: "Who are the retreats for?",
            answer: "Refuge retreats are for Christian widowers who still have children living at home – men walking through the loss of their wife while raising kids who are grieving too."),
        FAQ(question: "What does a retreat cost?",
            answer: "Every guest spot is sponsored by ministry partners, so there's no cost to the men who attend."),
        FAQ(question: "Where are the retreats held?",
            answer: "On the shores of Lake Lanier in North Georgia. Upcoming dates are listed under Retreats in the Events tab."),
        FAQ(question: "What happens at a retreat?",
            answer: "A few days of brotherhood with men who understand your loss: encouragement and comfort from Scripture, prayer over each man and his children, resources for leading your kids through grief, and real rest."),
        FAQ(question: "How do I apply?",
            answer: "Create your profile, then open Apply for a Retreat on the Refuge tab or Retreat Application on your Profile. Save a draft any time and submit when it's complete. The Refuge team reviews every application and will reach out."),
        FAQ(question: "Is what I share kept private?",
            answer: "Yes. Your retreat application – your story, your wife's passing, your contact details and emergency contact – is held in the strictest confidence and seen only by the Refuge team. Your public profile shows only what you choose to put there."),
        FAQ(question: "What does \"Season\" mean?",
            answer: "Each Refuge retreat is a Season. If you've attended, add your Season in Edit Profile so it shows on your profile and posts and you can connect with the brothers from your retreat."),
        FAQ(question: "What if there's no local group near me?",
            answer: "Many groups start with one man willing to host. Open Local Groups on the Community tab and tap Start a Group, or contact Refuge and we'll help you get one going."),
        FAQ(question: "How can I support Refuge?",
            answer: "You can sponsor a widower's retreat spot or give to the ministry through Sponsor / Donate on the Refuge tab. Praying for the men and their families matters just as much."),
        FAQ(question: "How do I reach the Refuge team?",
            answer: "Use Contact Refuge on the Refuge tab. Messages from the team arrive in your Inbox – the tray icon at the top of the Refuge tab.")
    ]

    // MARK: Verses (KJV, public domain)

    static let verses: [(text: String, ref: String)] = [
        ("God is our refuge and strength, a very present help in trouble.", "Psalm 46:1"),
        ("Come unto me, all ye that labour and are heavy laden, and I will give you rest.", "Matthew 11:28"),
        ("It is of the LORD's mercies that we are not consumed, because his compassions fail not. They are new every morning: great is thy faithfulness.", "Lamentations 3:22-23"),
        ("A father of the fatherless, and a judge of the widows, is God in his holy habitation.", "Psalm 68:5"),
        ("The LORD is nigh unto them that are of a broken heart.", "Psalm 34:18")
    ]

    static var verseOfTheDay: (text: String, ref: String) {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 0
        return verses[day % verses.count]
    }

    static func retreat(id: String) -> Retreat? { retreats.first { $0.id == id } }
}

/// Test members bundled in Resources/SampleMembers.json. Admins add or remove them from the
/// Admin Console (Testing). They're marked isSample in Firestore so real members are never touched.
struct SampleMember: Decodable {
    let id: String
    let firstName: String
    let lastName: String
    let city: String
    let state: String
    let occupation: String
    let church: String
    let retreatSeason: Int?
    let yearWidowed: Int?
    let childrenAtHome: Int
    let bio: String
    let isMilitaryOrFirstResponder: Bool
    let isRemarried: Bool
    let remarriedYear: Int?
    let spouseName: String
    let status: String?
    let staff: Bool
    let guide: Bool
    let joinedDaysAgo: Int

    var profile: UserProfile {
        UserProfile(id: id, displayName: firstName, city: city, state: state,
                    yearWidowed: yearWidowed, childrenAtHome: childrenAtHome, bio: bio,
                    avatarData: nil,
                    joined: Calendar.current.date(byAdding: .day, value: -joinedDaysAgo, to: .now) ?? .now,
                    occupation: occupation, church: church, socialMedia: "",
                    isMilitaryOrFirstResponder: isMilitaryOrFirstResponder,
                    retreatSeason: retreatSeason, isRemarried: isRemarried,
                    remarriedYear: remarriedYear, spouseName: spouseName, lastName: lastName)
    }

    static func loadAll() -> [SampleMember] {
        guard let url = Bundle.main.url(forResource: "SampleMembers", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([SampleMember].self, from: data)) ?? []
    }
}
