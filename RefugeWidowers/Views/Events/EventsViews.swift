import SwiftUI

// MARK: - Events list

struct EventsListView: View {
    @State private var filter: EventKind? = nil

    private var filtered: [MinistryEvent] {
        SeedData.events
            .filter { filter == nil || $0.kind == filter }
            .sorted { $0.start < $1.start }
    }
    private var upcoming: [MinistryEvent] { filtered.filter { !$0.isPast } }
    private var past: [MinistryEvent] { filtered.filter { $0.isPast }.reversed() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    FeatureLink(title: "Retreats", icon: "tent.fill") { RetreatsListView() }
                    FeatureLink(title: "Conference", icon: "person.3.fill") { ConferenceView() }
                }
                FeatureLink(title: "Find a Local Group", icon: "map.fill") { GroupLocatorView() }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(title: "All", isOn: filter == nil) { filter = nil }
                        ForEach(EventKind.allCases) { kind in
                            Chip(title: kind.title, icon: kind.icon, isOn: filter == kind) { filter = kind }
                        }
                    }
                }

                SectionHeader("Upcoming")
                if upcoming.isEmpty {
                    EmptyStateView(icon: "calendar.badge.clock", title: "Nothing scheduled",
                                   message: "Check back soon – new gatherings are added often.")
                }
                ForEach(upcoming) { event in
                    NavigationLink { EventDetailView(event: event) } label: { EventRow(event: event) }
                        .buttonStyle(.plain)
                }

                if !past.isEmpty {
                    SectionHeader("Behind Us")
                    ForEach(past) { event in
                        NavigationLink { EventDetailView(event: event) } label: { EventRow(event: event) }
                            .buttonStyle(.plain)
                            .opacity(0.7)
                    }
                }
            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle("Events")
    }
}

struct FeatureLink<Destination: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            HStack {
                Image(systemName: icon).foregroundStyle(Theme.ember)
                Text(title.themedCase).font(Theme.heading(17))
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.canvasDim)
            }
            .ruggedCard(padding: 14, fill: Theme.timber.opacity(0.5))
        }
        .buttonStyle(.plain)
    }
}

struct EventRow: View {
    @Environment(CommunityStore.self) private var store
    let event: MinistryEvent

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            DateStamp(date: event.start)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    PatchBadge(text: event.kind.title, icon: event.kind.icon)
                    if event.isSample { PatchBadge(text: "Sample", color: Theme.stone) }
                    if store.isGoing(event.id) { PatchBadge(text: "Going", icon: "checkmark", color: Theme.canvas) }
                }
                Text(event.title).font(.headline)
                Text(event.summary)
                    .font(.subheadline)
                    .foregroundStyle(Theme.canvasDim)
                    .lineLimit(2)
                Label(event.city, systemImage: "mappin.and.ellipse")
                    .font(.caption)
                    .foregroundStyle(Theme.canvasDim)
            }
            Spacer(minLength: 0)
        }
        .ruggedCard(padding: 14)
    }
}

// MARK: - Event detail

struct EventDetailView: View {
    @Environment(CommunityStore.self) private var store
    let event: MinistryEvent

    private var mapsURL: URL? {
        let q = "\(event.venue), \(event.city)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: "http://maps.apple.com/?q=\(q)")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                RidgelineHeader(height: 150, icon: event.kind.icon)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        PatchBadge(text: event.kind.title, icon: event.kind.icon)
                        if event.isSample { PatchBadge(text: "Sample", color: Theme.stone) }
                    }
                    Text(event.title.themedCase).font(Theme.heading(30))
                }

                VStack(alignment: .leading, spacing: 10) {
                    InfoRow(icon: "calendar", text: DateText.range(event.start, event.end))
                    if event.end == nil {
                        InfoRow(icon: "clock", text: event.start.formatted(date: .omitted, time: .shortened))
                    }
                    InfoRow(icon: "mappin.and.ellipse", text: "\(event.venue) · \(event.city)")
                }
                .ruggedCard()

                Text(event.details)
                    .font(Theme.reading)
                    .foregroundStyle(Theme.canvas)

                if let retreatID = event.linkedRetreatID, let retreat = SeedData.retreat(id: retreatID) {
                    NavigationLink("View Retreat Details") { RetreatDetailView(retreat: retreat) }
                        .buttonStyle(SecondaryButtonStyle())
                }
                if event.kind == .conference {
                    NavigationLink("Conference Details") { ConferenceView() }
                        .buttonStyle(SecondaryButtonStyle())
                }

                if !event.isPast {
                    Button {
                        store.toggleRSVP(event.id)
                    } label: {
                        Label(store.isGoing(event.id) ? "I'm Going ✓" : "Count Me In",
                              systemImage: store.isGoing(event.id) ? "checkmark.circle.fill" : "hand.raised.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }

                HStack(spacing: 12) {
                    if let mapsURL, event.city != "Online", event.city != "TBA" {
                        Link(destination: mapsURL) { Label("Directions", systemImage: "car.fill") }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    ShareLink(item: "\(event.title) – \(DateText.range(event.start, event.end)), \(event.city). Join us with Refuge Widowers.") {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding()
        }
        .refugeScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Retreats

struct RetreatsListView: View {
    private var upcoming: [Retreat] { SeedData.retreats.filter { !$0.isPast }.sorted { $0.start < $1.start } }
    private var past: [Retreat] { SeedData.retreats.filter { $0.isPast }.sorted { $0.start > $1.start } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ZStack(alignment: .bottomLeading) {
                    RidgelineHeader(height: 170)
                    Text("Signature Retreats".themedCase)
                        .font(Theme.heading(28))
                        .padding(16)
                }

                Text("Days on the shores of Lake Lanier in North Georgia, built for Christian widowers who still have kids at home. Every guest spot is sponsored by ministry partners.")
                    .font(Theme.reading)

                SectionHeader("Upcoming")
                ForEach(upcoming) { retreat in
                    NavigationLink { RetreatDetailView(retreat: retreat) } label: { RetreatCard(retreat: retreat) }
                        .buttonStyle(.plain)
                }

                if !past.isEmpty {
                    SectionHeader("Past Retreats", subtitle: "Attendees: open the private basecamp for photos & messages")
                    ForEach(past) { retreat in
                        NavigationLink { RetreatDetailView(retreat: retreat) } label: { RetreatCard(retreat: retreat) }
                            .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 12) {
                    Link("Apply", destination: SeedData.Links.apply).buttonStyle(PrimaryButtonStyle())
                    Link("Sponsor a Man", destination: SeedData.Links.sponsor).buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle("Retreats")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RetreatCard: View {
    @Environment(CommunityStore.self) private var store
    let retreat: Retreat

    var body: some View {
        HStack(spacing: 14) {
            DateStamp(date: retreat.start)
            VStack(alignment: .leading, spacing: 5) {
                Text("\(retreat.title) · \(retreat.season)".themedCase).font(Theme.heading(18))
                Text(DateText.range(retreat.start, retreat.end)).font(.subheadline).foregroundStyle(Theme.canvasDim)
                HStack(spacing: 6) {
                    Label("\(retreat.venue), \(retreat.region)", systemImage: "mappin.and.ellipse")
                        .font(.caption).foregroundStyle(Theme.canvasDim)
                }
                if store.isUnlocked(retreat) {
                    PatchBadge(text: "Basecamp unlocked", icon: "lock.open.fill", color: Theme.canvas)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Theme.canvasDim)
        }
        .ruggedCard(padding: 14)
    }
}

struct RetreatDetailView: View {
    @Environment(CommunityStore.self) private var store
    let retreat: Retreat

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ZStack(alignment: .bottomLeading) {
                    RidgelineHeader(height: 200)
                    VStack(alignment: .leading, spacing: 4) {
                        PatchBadge(text: retreat.isPast ? "Completed" : "\(DateText.daysUntil(retreat.start)) days out",
                                   icon: "tent.fill", color: Theme.canvas)
                        Text("\(retreat.title)".themedCase).font(Theme.heading(34))
                        Text(retreat.season.themedCase).font(Theme.label(14)).foregroundStyle(Theme.ember)
                    }
                    .padding(16)
                }

                VStack(alignment: .leading, spacing: 10) {
                    InfoRow(icon: "calendar", text: DateText.range(retreat.start, retreat.end))
                    InfoRow(icon: "mappin.and.ellipse", text: "\(retreat.venue), \(retreat.region)")
                    InfoRow(icon: "person.fill.checkmark", text: retreat.whoFor)
                    InfoRow(icon: "gift.fill", text: "Guest spots sponsored by ministry partners")
                }
                .ruggedCard()

                Text(retreat.summary).font(Theme.reading)

                SectionHeader("What to Expect")
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(retreat.focuses, id: \.self) { focus in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.ember)
                            Text(focus)
                        }
                        .font(.subheadline)
                    }
                }
                .ruggedCard()

                NavigationLink {
                    RetreatSpaceView(retreat: retreat)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: store.isUnlocked(retreat) ? "lock.open.fill" : "lock.fill")
                            .font(.title2)
                            .foregroundStyle(Theme.ember)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Retreat Basecamp".themedCase).font(Theme.heading(19))
                            Text("Private photos, highlights & messages for attendees")
                                .font(.caption).foregroundStyle(Theme.canvasDim)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Theme.canvasDim)
                    }
                    .ruggedCard(fill: Theme.timber.opacity(0.55))
                }
                .buttonStyle(.plain)

                if !retreat.isPast {
                    if store.hasProfile {
                        NavigationLink { RetreatApplicationView() } label: {
                            Label(store.application?.submittedAt == nil ? "Apply for a Retreat" : "View My Application",
                                  systemImage: "pencil.and.list.clipboard")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    } else {
                        Link(destination: SeedData.Links.apply) { Label("Apply for This Retreat", systemImage: "pencil.and.list.clipboard") }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }
                Link(destination: SeedData.Links.sponsor) { Label("Sponsor a Widower", systemImage: "heart.fill") }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding()
        }
        .refugeScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - National Conference

struct ConferenceView: View {
    @Environment(CommunityStore.self) private var store
    private let info = SeedData.conference

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ZStack(alignment: .bottomLeading) {
                    RidgelineHeader(height: 220)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("National".themedCase).font(Theme.heading(20)).foregroundStyle(Theme.ember)
                        Text("Conference".themedCase).font(Theme.heading(40))
                        Text(DateText.range(info.start, info.end).themedCase).font(Theme.label(15))
                    }
                    .padding(16)
                }

                HStack(spacing: 12) {
                    countdownBlock(value: DateText.daysUntil(info.start), label: "Days to go")
                    countdownBlock(value: 2, label: "Days together")
                }

                Text(info.summary).font(Theme.reading)

                SectionHeader("What We're Building Toward")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(info.pillars) { pillar in
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: pillar.icon).font(.title2).foregroundStyle(Theme.ember)
                            Text(pillar.title.themedCase).font(Theme.heading(17))
                            Text(pillar.detail).font(.caption).foregroundStyle(Theme.canvasDim)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxHeight: .infinity, alignment: .top)
                        .ruggedCard(padding: 14)
                    }
                }

                InfoRow(icon: "info.circle.fill", text: info.venueNote)
                    .ruggedCard(fill: Theme.pineDeep)

                Button {
                    store.toggleRSVP(SeedData.conferenceEventID)
                } label: {
                    Label(store.isGoing(SeedData.conferenceEventID) ? "You're on the list ✓" : "I'm Interested",
                          systemImage: store.isGoing(SeedData.conferenceEventID) ? "checkmark.circle.fill" : "bell.fill")
                }
                .buttonStyle(PrimaryButtonStyle())

                Link(destination: SeedData.Links.contact) { Label("Ask About the Conference", systemImage: "envelope.fill") }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding()
        }
        .refugeScreen()
        .navigationBarTitleDisplayMode(.inline)
    }

    private func countdownBlock(value: Int, label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)").font(Theme.heading(30)).foregroundStyle(Theme.ember)
            Text(label.themedCase).font(Theme.label(10)).foregroundStyle(Theme.canvasDim)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .ruggedCard(padding: 12)
    }
}
