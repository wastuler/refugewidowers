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

                if SeedData.conference.end >= Calendar.current.startOfDay(for: .now) {
                    NavigationLink { ConferenceView() } label: { ConferenceHighlightCard() }
                        .buttonStyle(.plain)
                }

                SectionHeader("Trailheads", subtitle: "Find your way around the brotherhood")
                LazyVGrid(columns: columns, spacing: 12) {
                    TrailheadTile(title: "Events", caption: "Gatherings & dates", icon: "calendar") { EventsListView() }
                    TrailheadTile(title: "Retreats", caption: "Lake Lanier, GA", icon: RetreatSeason.icon) { RetreatsListView() }
                    TrailheadTile(title: "Conference", caption: "July 30–31, 2027", icon: "person.3.fill") { ConferenceView() }
                    TrailheadTile(title: "Community", caption: "Message board", icon: "bubble.left.and.bubble.right.fill") { CommunityBoardView() }
                    TrailheadTile(title: "Field Notes", caption: "Blog & devotions", icon: "book.closed.fill") { BlogListView() }
                    TrailheadTile(title: "Media", caption: "Videos & photo albums", icon: "play.rectangle.on.rectangle.fill") { MediaView() }
                }

                ScriptureCard(text: "God is our refuge and strength, a very present help in trouble.", reference: "Psalm 46:1")

                latestPosts

                SectionHeader("The Ministry")
                MinistrySection()

                founderQuote

                NavigationLink { AppInfoView() } label: {
                    HStack {
                        Image(systemName: "info.circle.fill").foregroundStyle(Theme.accent).frame(width: 24)
                        Text("About This App").font(.body).foregroundStyle(Theme.text)
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                    .cardStyle(padding: 14)
                }
                .buttonStyle(.plain)

                Text("Version \(AppInfo.current.version) (\(AppInfo.current.build))")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
                    .frame(maxWidth: .infinity)
            }
            .padding()
        }
        .appScreen()
        .navigationTitle("Refuge")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { InboxButton() }
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            BannerHeader(height: 210, showsLogo: true)
            VStack(alignment: .leading, spacing: 6) {
                Text("Refuge Widowers")
                    .font(Theme.lightHeading(34))
                Text("A brotherhood of men who understand – pointing each other to the hope we have in Jesus.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.text.opacity(0.9))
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

    /// Founder's quote over a retreat campfire photo.
    private var founderQuote: some View {
        Color.clear
            .frame(height: 230)
            .background {
                Image("QuoteBackground")
                    .resizable()
                    .scaledToFill()
            }
            .overlay {
                // Darken toward the bottom so the white text stays readable.
                LinearGradient(colors: [.black.opacity(0.15), .black.opacity(0.75)],
                               startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("“Don't tell them it's going to be ok…stay with them until they can say it.”")
                        .font(.title3.weight(.medium).italic())
                        .fixedSize(horizontal: false, vertical: true)
                    Text("— Daniel Brooker, Founder")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.5), radius: 4, y: 1)
                .padding(18)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Quote from Daniel Brooker, founder: Don't tell them it's going to be ok, stay with them until they can say it.")
    }
}

struct NextRetreatCard: View {
    let retreat: Retreat

    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 0) {
                Text("\(DateText.daysUntil(retreat.start))")
                    .font(Theme.lightHeading(40))
                    .foregroundStyle(Theme.accent)
                Text("Days out")
                    .font(Theme.lightLabel(11))
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(width: 84)

            VStack(alignment: .leading, spacing: 6) {
                PatchBadge(text: "Next Retreat", icon: RetreatSeason.icon)
                Text("\(retreat.season) · \(retreat.venue)")
                    .font(Theme.lightHeading(20))
                Text(DateText.range(retreat.start, retreat.end))
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
        }
        .cardStyle()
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
                    .foregroundStyle(Theme.accent)
                    .frame(height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.lightHeading(18))
                        .foregroundStyle(Theme.text)
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
            }
            .cardStyle(padding: 14)
        }
        .buttonStyle(.plain)
    }
}

/// About Refuge Widowers plus links to resources, guides, applying, giving and contact.
struct MinistrySection: View {
    @Environment(CommunityStore.self) private var store

    var body: some View {
        VStack(spacing: 10) {
            NavigationLink { WhoWeAreView() } label: {
                row("Who We Are", icon: "info.circle.fill")
            }
            NavigationLink { ResourcesView() } label: {
                row("Pack List: Resources", icon: "backpack.fill")
            }
            NavigationLink { GroupLocatorView() } label: {
                row("Find a Local Group", icon: "map.fill")
            }
            Link(destination: SeedData.Links.guides) { row("Meet Our Guides", icon: "person.2.fill", external: true) }
            if store.hasProfile {
                NavigationLink { RetreatApplicationView() } label: {
                    row(store.application?.submittedAt == nil ? "Apply for a Retreat" : "My Retreat Application",
                        icon: RetreatSeason.icon)
                }
            } else {
                Link(destination: SeedData.Links.apply) { row("Apply for a Retreat", icon: RetreatSeason.icon, external: true) }
            }
            Link(destination: SeedData.Links.sponsor) { row("Sponsor / Donate", icon: "heart.fill", external: true) }
            Link(destination: SeedData.Links.contact) { row("Contact Refuge", icon: "envelope.fill", external: true) }
        }
        .buttonStyle(.plain)
    }

    private func row(_ title: String, icon: String, external: Bool = false) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(Theme.accent).frame(width: 24)
            Text(title).font(.body).foregroundStyle(Theme.text)
            Spacer()
            Image(systemName: external ? "arrow.up.right" : "chevron.right")
                .font(.caption).foregroundStyle(Theme.secondaryText)
        }
        .cardStyle(padding: 14)
    }
}

/// Featured card for the National Conference with a countdown.
struct ConferenceHighlightCard: View {
    @Environment(CommunityStore.self) private var store
    private let info = SeedData.conference

    private var interested: Bool { store.isGoing(SeedData.conferenceEventID) }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            BannerHeader(height: 190)
            HStack(alignment: .bottom, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    PatchBadge(text: interested ? "You're on the list" : "Save the date",
                               icon: interested ? "checkmark.circle.fill" : "calendar.badge.plus",
                               color: Theme.text)
                    Text("National")
                        .font(Theme.lightHeading(16))
                        .foregroundStyle(Theme.accent)
                    Text("Conference")
                        .font(Theme.lightHeading(32))
                    Text(DateText.range(info.start, info.end))
                        .font(.subheadline.weight(.medium))
                    Text("Widowers from across the country, under one roof")
                        .font(.caption)
                        .foregroundStyle(Theme.text.opacity(0.85))
                }
                Spacer(minLength: 0)
                VStack(spacing: 0) {
                    Text("\(DateText.daysUntil(info.start))")
                        .font(Theme.lightHeading(36))
                        .foregroundStyle(Theme.accent)
                    Text("Days")
                        .font(Theme.lightLabel(11))
                        .foregroundStyle(Theme.secondaryText)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.secondaryBackground.opacity(0.85)))
            }
            .foregroundStyle(Theme.text)
            .padding(16)
        }
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Theme.accent.opacity(0.6), lineWidth: 1.5))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("National Conference, \(DateText.range(info.start, info.end)), \(DateText.daysUntil(info.start)) days away")
    }
}

/// About the ministry: mission and founder story. Opened from "Who We Are" on the Refuge tab.
struct WhoWeAreView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ZStack(alignment: .bottomLeading) {
                    BannerHeader(height: 190, showsLogo: true)
                    Text("Who We Are")
                        .font(Theme.lightHeading(32))
                        .foregroundStyle(Theme.text)
                        .padding(16)
                }

                Text("Refuge Widowers is a faith-based 501(c)(3) ministry walking with widowed men through grief in Gospel-centered community.")
                    .font(.title3)

                SectionHeader("Our Story")
                Text("Founder Daniel Brooker lost his wife Lyndsie to cancer at 30, leaving him with two small kids. When he went looking for a faith-based ministry for widowers and couldn't find one, he gathered widowers, mentors, pastors and friends and held the first Refuge retreat in fall 2020.")
                    .font(Theme.reading)
                    .lineSpacing(4)

                SectionHeader("Who We Serve")
                Text("Christian widowers, especially men still raising children at home. Every retreat guest spot is sponsored by ministry partners.")
                    .font(Theme.reading)
                    .lineSpacing(4)

                VStack(alignment: .leading, spacing: 8) {
                    Text("“Don't tell them it's going to be ok…stay with them until they can say it.”")
                        .font(.body.italic())
                    Text("— Daniel Brooker, Founder")
                        .font(Theme.lightLabel(12))
                        .foregroundStyle(Theme.accent)
                }
                .cardStyle(fill: Theme.secondaryBackground)

                SectionHeader("Frequently Asked Questions")
                FAQList()

                HStack(spacing: 12) {
                    Link(destination: SeedData.Links.about) { Label("Learn More", systemImage: "arrow.up.right.square") }
                        .buttonStyle(SecondaryButtonStyle())
                    Link(destination: SeedData.Links.contact) { Label("Contact", systemImage: "envelope.fill") }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding()
        }
        .appScreen()
        .navigationTitle("Who We Are")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Expandable FAQ list (one open at a time).
struct FAQList: View {
    @State private var expanded: String?

    var body: some View {
        VStack(spacing: 8) {
            ForEach(SeedData.faqs) { faq in
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            expanded = expanded == faq.id ? nil : faq.id
                        }
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Text(faq.question)
                                .font(.body)
                                .foregroundStyle(Theme.text)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.down")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Theme.accent)
                                .rotationEffect(.degrees(expanded == faq.id ? 180 : 0))
                                .padding(.top, 4)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(expanded == faq.id ? "Collapses the answer" : "Shows the answer")

                    if expanded == faq.id {
                        Text(faq.answer)
                            .font(Theme.reading)
                            .foregroundStyle(Theme.text.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity)
                    }
                }
                .cardStyle(padding: 14)
            }
        }
    }
}
