import SwiftUI

struct BlogListView: View {
    private var posts: [BlogPost] { SeedData.blogPosts.sorted { $0.date > $1.date } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let featured = posts.first {
                    NavigationLink { BlogPostView(post: featured) } label: { featuredCard(featured) }
                        .buttonStyle(.plain)
                }
                SectionHeader("More Field Notes")
                ForEach(posts.dropFirst()) { post in
                    NavigationLink { BlogPostView(post: post) } label: { BlogRow(post: post) }
                        .buttonStyle(.plain)
                }
            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle("Field Notes")
    }

    private func featuredCard(_ post: BlogPost) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RidgelineHeader(height: 150, icon: post.icon)
            VStack(alignment: .leading, spacing: 8) {
                PatchBadge(text: "Latest · \(post.tag)")
                Text(post.title.uppercased()).font(Theme.heading(26))
                Text(post.subtitle).font(Theme.reading).foregroundStyle(Theme.canvasDim)
                Text("\(post.author) · \(post.date.formatted(date: .abbreviated, time: .omitted)) · \(post.readMinutes) min read")
                    .font(.caption).foregroundStyle(Theme.canvasDim)
            }
            .padding(.top, 12)
        }
        .ruggedCard(padding: 12)
    }
}

struct BlogRow: View {
    let post: BlogPost

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: post.icon)
                .font(.title2)
                .foregroundStyle(Theme.ember)
                .frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.timber.opacity(0.5)))
            VStack(alignment: .leading, spacing: 4) {
                Text(post.tag.uppercased()).font(Theme.label(11)).foregroundStyle(Theme.ember)
                Text(post.title).font(.headline)
                Text(post.subtitle).font(.subheadline).foregroundStyle(Theme.canvasDim).lineLimit(2)
                Text("\(post.date.formatted(date: .abbreviated, time: .omitted)) · \(post.readMinutes) min")
                    .font(.caption).foregroundStyle(Theme.canvasDim)
            }
            Spacer(minLength: 0)
        }
        .ruggedCard(padding: 14)
    }
}

struct BlogPostView: View {
    let post: BlogPost

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                RidgelineHeader(height: 170, icon: post.icon)
                PatchBadge(text: post.tag)
                Text(post.title.uppercased()).font(Theme.heading(32))
                Text(post.subtitle).font(.system(.title3, design: .serif)).foregroundStyle(Theme.canvasDim)
                HStack(spacing: 8) {
                    AvatarView(name: post.author, size: 28)
                    Text("\(post.author) · \(post.date.formatted(date: .long, time: .omitted)) · \(post.readMinutes) min read")
                        .font(.caption).foregroundStyle(Theme.canvasDim)
                }

                ScriptureCard(text: post.scripture, reference: post.scriptureRef)

                ForEach(Array(post.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph)
                        .font(Theme.reading)
                        .lineSpacing(5)
                }

                ShareLink(item: "\(post.title) – \(post.subtitle)\n\n“\(post.scripture)” \(post.scriptureRef)") {
                    Label("Share This", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(SecondaryButtonStyle())
                .padding(.top, 8)
            }
            .padding()
        }
        .refugeScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ResourcesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Trusted reading and partner ministries for you and your kids.")
                    .font(Theme.reading)
                ForEach(ResourceItem.Category.allCases, id: \.self) { category in
                    SectionHeader(category.rawValue)
                    ForEach(SeedData.resources.filter { $0.category == category }) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: icon(for: category))
                                .foregroundStyle(Theme.ember)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title).font(.headline)
                                if let author = item.author {
                                    Text(author.uppercased()).font(Theme.label(11)).foregroundStyle(Theme.ember)
                                }
                                Text(item.note).font(.subheadline).foregroundStyle(Theme.canvasDim)
                            }
                        }
                        .ruggedCard(padding: 14)
                    }
                }
            }
            .padding()
        }
        .refugeScreen()
        .navigationTitle("Pack List")
    }

    private func icon(for category: ResourceItem.Category) -> String {
        switch category {
        case .ministries: "hands.and.sparkles.fill"
        case .adults: "book.fill"
        case .kids: "book.closed.fill"
        }
    }
}
