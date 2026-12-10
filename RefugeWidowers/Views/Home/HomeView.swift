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
                    TrailheadTile(title: "Local Groups", caption: "Find brothers near you", icon: "map.fill") { GroupLocatorView() }
                }

                ScriptureCard(text: SeedData.verseOfTheDay.text, reference: SeedData.verseOfTheDay.ref)

                latestPosts

                NavigationLink {
                    ResourcesView()
                } label: {
                    HStack {
                        Image(systemName: "backpack.fill").font(.title2).foregroundStyle(Theme.ember)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Pack List".themedCase).font(Theme.heading(18))
                            Text("Books & ministries for you and your kids")
                                .font(.subheadline).foregroundStyle(Theme.canvasDim)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Theme.canvasDim)
                    }
                    .ruggedCard()
                }
                .buttonStyle(.plain)

                founderQuote
            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle("Basecamp")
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
