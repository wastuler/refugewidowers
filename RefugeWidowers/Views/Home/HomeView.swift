import SwiftUI

struct HomeView: View {
    @Environment(CommunityStore.self) private var store

    private var nextRetreat: Retreat? {
        SeedData.retreats.filter { !$0.isPast }.min { $0.start < $1.start }
    }

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero

                inboxCard

                if let retreat = nextRetreat {
                    NavigationLink {
                        RetreatDetailView(retreat: retreat)
                    } label: {
                        NextRetreatCard(retreat: retreat)
                    }
                    .buttonStyle(.plain)
                }

                SectionHeader("Trailheads", subtitle: "Find your way around the brotherhood")
                LazyVGrid(columns: columns, spacing: 12) {
                    TrailheadTile(title: "Events", caption: "Gatherings & dates", icon: "calendar") { EventsListView() }
                    TrailheadTile(title: "Retreats", caption: "Lake Lanier, GA", icon: "tent.fill") { RetreatsListView() }
                    TrailheadTile(title: "Conference", caption: "July 30–31, 2027", icon: "person.3.fill") { ConferenceView() }
                    TrailheadTile(title: "Community", caption: "Message board", icon: "bubble.left.and.bubble.right.fill") { CommunityBoardView() }
                    TrailheadTile(title: "Field Notes", caption: "Blog & devotions", icon: "book.closed.fill") { BlogListView() }
                    TrailheadTile(title: "Media", caption: "Videos & photo albums", icon: "play.rectangle.on.rectangle.fill") { MediaView() }
                }

                ScriptureCard(text: SeedData.verseOfTheDay.text, reference: SeedData.verseOfTheDay.ref)

                latestPosts

                SectionHeader("The Ministry")
                MinistrySection()

                founderQuote
            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle("Refuge")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { InboxButton() }
        }
    }

    /// Always-visible Inbox: shows the newest unread message, or the latest one.
    private var inboxCard: some View {
        let unread = store.unreadCount
        let latest = store.inbox.first(where: { !store.isRead($0) }) ?? store.inbox.first
        return NavigationLink { InboxView() } label: {
            HStack(spacing: 12) {
                Image(systemName: unread > 0 ? "tray.full.fill" : "tray.fill")
                    .foregroundStyle(unread > 0 ? Theme.onAccent : Theme.ember)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(unread > 0 ? Theme.ember : Theme.pineDeep))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Inbox".themedCase).font(Theme.heading(17))
                        if unread > 0 {
                            Text("\(unread) new")
                                .font(Theme.label(11))
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .foregroundStyle(Theme.onAccent)
                                .background(Capsule().fill(Theme.ember))
                        }
                    }
                    Text(latest?.title ?? "Messages from the Refuge team show up here")
                        .font(unread > 0 ? .subheadline.weight(.semibold) : .subheadline)
                        .foregroundStyle(unread > 0 ? Theme.canvas : Theme.canvasDim)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.canvasDim)
            }
            .ruggedCard(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            RidgelineHeader(height: 210)
            VStack(alignment: .leading, spacing: 6) {
                Text("Refuge Widowers".themedCase)
                    .font(Theme.heading(34))
                    .tracking(Theme.tracking(1.5))
                Text("A brotherhood of men who understand – pointing each other to the hope we have in Jesus.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.canvas.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
        }
    }

    @ViewBuilder
    private var latestPosts: some View {
        let latest = Array(store.visiblePosts.prefix(2))
        if !latest.isEmpty {
            SectionHeader("Around the Fire", subtitle: "Latest from the community board")
            ForEach(latest) { post in
                NavigationLink {
                    PostDetailView(postID: post.id)
                } label: {
                    PostCard(post: post, compact: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var founderQuote: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("“Don't tell them it's going to be ok…stay with them until they can say it.”")
                .font(.system(.headline, design: .serif).italic())
            Text("— Daniel Brooker, Founder".themedCase)
                .font(Theme.label(12))
                .foregroundStyle(Theme.ember)
        }
        .ruggedCard(fill: Theme.pineDeep)
    }
}

struct NextRetreatCard: View {
    let retreat: Retreat

    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 0) {
                Text("\(DateText.daysUntil(retreat.start))")
                    .font(Theme.heading(40))
                    .foregroundStyle(Theme.ember)
                Text("Days out".themedCase)
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.canvasDim)
            }
            .frame(width: 84)

            VStack(alignment: .leading, spacing: 6) {
                PatchBadge(text: "Next Retreat", icon: "tent.fill")
                Text("\(retreat.season) · \(retreat.venue)".themedCase)
                    .font(Theme.heading(20))
                Text(DateText.range(retreat.start, retreat.end))
                    .font(.subheadline)
                    .foregroundStyle(Theme.canvasDim)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Theme.canvasDim)
        }
        .ruggedCard()
    }
}

struct TrailheadTile<Destination: View>: View {
    let title: String
    let caption: String
    let icon: String
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Theme.ember)
                    .frame(height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.themedCase)
                        .font(Theme.heading(18))
                        .foregroundStyle(Theme.canvas)
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(Theme.canvasDim)
                        .lineLimit(1)
                }
            }
            .ruggedCard(padding: 14)
        }
        .buttonStyle(.plain)
    }
}

/// About Refuge Widowers plus links to resources, guides, applying, giving and contact.
struct MinistrySection: View {
    @Environment(CommunityStore.self) private var store

    var body: some View {
        VStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Refuge Widowers is a faith-based 501(c)(3) ministry walking with widowed men through grief in Gospel-centered community.")
                    .font(Theme.reading)
                Text("Founder Daniel Brooker lost his wife Lyndsie to cancer at 30, leaving him with two small kids. When he went looking for a faith-based ministry for widowers and couldn't find one, he gathered widowers, mentors, pastors and friends and held the first Refuge retreat in fall 2020.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.canvasDim)
            }
            .ruggedCard()

            NavigationLink { ResourcesView() } label: {
                row("Pack List: Resources", icon: "backpack.fill")
            }
            Link(destination: SeedData.Links.guides) { row("Meet Our Guides", icon: "person.2.fill", external: true) }
            if store.hasProfile {
                NavigationLink { RetreatApplicationView() } label: {
                    row(store.application?.submittedAt == nil ? "Apply for a Retreat" : "My Retreat Application",
                        icon: "tent.fill")
                }
            } else {
                Link(destination: SeedData.Links.apply) { row("Apply for a Retreat", icon: "tent.fill", external: true) }
            }
            Link(destination: SeedData.Links.sponsor) { row("Sponsor / Donate", icon: "heart.fill", external: true) }
            Link(destination: SeedData.Links.contact) { row("Contact Refuge", icon: "envelope.fill", external: true) }
        }
        .buttonStyle(.plain)
    }

    private func row(_ title: String, icon: String, external: Bool = false) -> some View {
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
