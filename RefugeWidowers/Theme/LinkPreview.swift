import SwiftUI
import UIKit
import LinkPresentation
import Observation

// MARK: - Finding links in text

enum LinkDetector {
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    /// Every http(s) link in the text, in order, without duplicates.
    static func urls(in text: String) -> [URL] {
        guard let detector else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var seen = Set<String>()
        return detector.matches(in: text, range: range).compactMap { match in
            guard let url = match.url,
                  let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
                  seen.insert(url.absoluteString).inserted else { return nil }
            return url
        }
    }

    static func firstURL(in text: String) -> URL? { urls(in: text).first }

    /// The text with the given links taken out (their preview cards show them instead).
    /// Leftover blank lines and spaces are tidied up. `nil` removes every link.
    static func removingLinks(_ text: String, only urls: [URL]? = nil) -> String {
        guard let detector else { return text }
        let wanted = urls.map { Set($0.map(\.absoluteString)) }
        var result = text
        let matches = detector.matches(in: text, range: NSRange(text.startIndex..., in: text))
        for match in matches.reversed() {
            guard let url = match.url, wanted?.contains(url.absoluteString) ?? true,
                  let range = Range(match.range, in: result) else { continue }
            result.removeSubrange(range)
        }
        let lines = result.components(separatedBy: .newlines)
            .map { $0.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces) }
        var tidy: [String] = []
        for line in lines where !(line.isEmpty && (tidy.last?.isEmpty ?? true)) { tidy.append(line) }
        return tidy.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Text minus its first link, for places that show one preview card.
    static func removingFirstLink(_ text: String) -> String {
        guard let first = firstURL(in: text) else { return text }
        return removingLinks(text, only: [first])
    }

    /// The text with its links made tappable (styled in the accent color).
    static func linkified(_ text: String) -> AttributedString {
        var attributed = AttributedString(text)
        guard let detector else { return attributed }
        let ns = text as NSString
        for match in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            guard let url = match.url,
                  let swiftRange = Range(match.range, in: text),
                  let lower = AttributedString.Index(swiftRange.lowerBound, within: attributed),
                  let upper = AttributedString.Index(swiftRange.upperBound, within: attributed) else { continue }
            attributed[lower..<upper].link = url
            attributed[lower..<upper].foregroundColor = Theme.accent
        }
        return attributed
    }
}

// MARK: - Fetching previews

/// Loads and caches page metadata (title, image, icon) for links, like Messages does.
@MainActor
@Observable
final class LinkPreviewStore {
    static let shared = LinkPreviewStore()

    struct Preview {
        let title: String?
        let host: String
        let image: UIImage?
        let icon: UIImage?
    }

    private(set) var previews: [URL: Preview] = [:]
    @ObservationIgnored private var inFlight = Set<URL>()
    @ObservationIgnored private var failed = Set<URL>()

    func preview(for url: URL) -> Preview? { previews[url] }

    func load(_ url: URL) async {
        guard previews[url] == nil, !inFlight.contains(url), !failed.contains(url) else { return }
        inFlight.insert(url)
        defer { inFlight.remove(url) }

        let provider = LPMetadataProvider()
        provider.timeout = 12
        do {
            let meta = try await provider.startFetchingMetadata(for: url)
            async let image = Self.loadImage(meta.imageProvider)
            async let icon = Self.loadImage(meta.iconProvider)
            let host = (meta.url ?? url).host?.replacingOccurrences(of: "www.", with: "") ?? url.absoluteString
            previews[url] = Preview(title: meta.title, host: host, image: await image, icon: await icon)
        } catch {
            failed.insert(url)
        }
    }

    private static func loadImage(_ provider: NSItemProvider?) async -> UIImage? {
        guard let provider, provider.canLoadObject(ofClass: UIImage.self) else { return nil }
        return await withCheckedContinuation { continuation in
            provider.loadObject(ofClass: UIImage.self) { object, _ in
                continuation.resume(returning: object as? UIImage)
            }
        }
    }
}

// MARK: - Preview card

/// Rich preview for a link: page image, title and site.
/// `interactive: false` when the card already sits inside another button (e.g. a post in the feed).
struct LinkPreviewCard: View {
    let url: URL
    var interactive = true
    /// Small thumbnail on the side instead of a full-width image (replies, chat, inbox rows).
    var compact = false

    @State private var store = LinkPreviewStore.shared

    private var preview: LinkPreviewStore.Preview? { store.preview(for: url) }
    private var host: String { preview?.host ?? url.host?.replacingOccurrences(of: "www.", with: "") ?? url.absoluteString }

    var body: some View {
        Group {
            if interactive {
                Link(destination: url) { card }
                    .buttonStyle(.plain)
            } else {
                card
            }
        }
        .task(id: url) { await store.load(url) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Link: \(preview?.title ?? host)")
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !compact, let image = preview?.image {
                Color.clear
                    .aspectRatio(1.91, contentMode: .fit)
                    .overlay { Image(uiImage: image).resizable().scaledToFill() }
                    .clipped()
            }
            HStack(spacing: 10) {
                if compact, let image = preview?.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                } else if let icon = preview?.icon {
                    Image(uiImage: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                } else {
                    Image(systemName: "link")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 22, height: 22)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if let title = preview?.title, !title.isEmpty {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.text)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    Text(host)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if interactive {
                    Image(systemName: "arrow.up.right")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .padding(10)
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.secondaryBackground.opacity(0.6)))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.text.opacity(0.12)))
    }
}
