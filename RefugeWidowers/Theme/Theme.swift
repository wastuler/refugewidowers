import SwiftUI
import UIKit

/// App-wide colors and fonts: Apple's standard system colors and San Francisco type.
/// Everything adapts to Light/Dark Mode, Dynamic Type and Increase Contrast.
enum Theme {
    // MARK: Surfaces
    /// Screen background.
    static let background = Color(.systemGroupedBackground)
    /// Cards, text fields, unselected chips.
    static let card = Color(.secondarySystemGroupedBackground)
    /// Bars, composers and inset panels.
    static let secondaryBackground = Color(.secondarySystemBackground)
    /// Placeholder fills behind images.
    static let fill = Color(.tertiarySystemFill)
    /// Tint for featured cards and date stamps.
    static let highlight = Color(.systemBlue).opacity(0.3)

    // MARK: Text
    static let text = Color(.label)
    static let secondaryText = Color(.secondaryLabel)
    static let tertiaryText = Color(.tertiaryLabel)

    // MARK: Accent
    static let accent = Color(.systemBlue)
    /// Text and icons drawn on the accent color.
    static let onAccent = Color.white
    static let destructive = Color(.systemRed)

    // MARK: Type (all scale with Dynamic Type)

    /// Bold headings. `size` picks the nearest text style.
    static func heading(_ size: CGFloat) -> Font {
        switch size {
        case 32...: .title.bold()
        case 26..<32: .title2.bold()
        case 20..<26: .title3.bold()
        default: .headline
        }
    }

    /// Small semibold labels, badges and button titles.
    static func label(_ size: CGFloat = 12) -> Font {
        switch size {
        case 15...: .subheadline.weight(.semibold)
        case 12..<15: .caption.weight(.semibold)
        default: .caption2.weight(.semibold)
        }
    }

    /// Long-form reading text (blog posts, stories, scripture).
    static let reading = Font.body
}

extension Date {
    static func ymd(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9) -> Date {
        Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: hour)) ?? .now
    }
    var monthAbbrev: String { formatted(.dateTime.month(.abbreviated)).uppercased() }
    var dayNumber: String { formatted(.dateTime.day()) }
}

enum DateText {
    static func range(_ start: Date, _ end: Date?) -> String {
        let cal = Calendar.current
        guard let end, !cal.isDate(start, inSameDayAs: end) else {
            return start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
        }
        if cal.isDate(start, equalTo: end, toGranularity: .month) {
            return "\(start.formatted(.dateTime.month(.abbreviated).day()))–\(end.formatted(.dateTime.day())), \(end.formatted(.dateTime.year()))"
        }
        return "\(start.formatted(.dateTime.month(.abbreviated).day())) – \(end.formatted(.dateTime.month(.abbreviated).day().year()))"
    }

    static func daysUntil(_ date: Date) -> Int {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: date)).day ?? 0
        return max(0, days)
    }

    static func relative(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named))
    }
}
