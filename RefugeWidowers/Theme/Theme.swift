import SwiftUI
import UIKit

/// The app's style sheet: every color and type decision the views use.
/// Standard iOS only – Apple semantic colors and San Francisco type, following the
/// device's Light/Dark Mode, Dynamic Type and Increase Contrast settings.
struct StyleSheet {
    // Surfaces
    let pineDeep: Color     // bars, composers, deepest cards
    let pine: Color         // screen background
    let moss: Color         // card fill, fields, unselected chips
    let mossLight: Color    // secondary decorative fill
    let timber: Color       // featured / highlighted card tint
    // Text
    let canvas: Color       // primary text
    let canvasDim: Color    // secondary text
    let stone: Color        // tertiary text
    // Accents
    let ember: Color        // accent and buttons
    let onAccent: Color     // text and icons drawn on the accent color
    let rust: Color         // errors / destructive

    // Type and decoration
    let headingWeight: Font.Weight
    let headingScale: CGFloat
    let condensed: Bool
    let uppercaseHeadings: Bool
    let readingDesign: Font.Design
    let decorativeBackgrounds: Bool   // topo lines + ridgeline headers
    let colorScheme: ColorScheme?     // nil = follow the device

    /// System: Apple's semantic colors and San Francisco type. Adapts to Light/Dark Mode
    /// and Increase Contrast automatically.
    static let system = StyleSheet(
        pineDeep:  Color(.secondarySystemBackground),
        pine:      Color(.systemGroupedBackground),
        moss:      Color(.secondarySystemGroupedBackground),
        mossLight: Color(.tertiarySystemFill),
        timber:    Color(.systemBlue).opacity(0.3),
        canvas:    Color(.label),
        canvasDim: Color(.secondaryLabel),
        stone:     Color(.tertiaryLabel),
        ember:     Color(.systemBlue),
        onAccent:  .white,
        rust:      Color(.systemRed),
        headingWeight: .bold,
        headingScale: 0.82,
        condensed: false,
        uppercaseHeadings: false,
        readingDesign: .default,
        decorativeBackgrounds: false,
        colorScheme: nil)
}

/// Global access to the style sheet.
enum Theme {
    static let sheet = StyleSheet.system
    /// Always true: the app uses the standard iOS look.
    static let isSystem = true

    static var pineDeep: Color  { sheet.pineDeep }
    static var pine: Color      { sheet.pine }
    static var moss: Color      { sheet.moss }
    static var mossLight: Color { sheet.mossLight }
    static var timber: Color    { sheet.timber }
    static var canvas: Color    { sheet.canvas }
    static var canvasDim: Color { sheet.canvasDim }
    static var stone: Color     { sheet.stone }
    static var ember: Color     { sheet.ember }
    static var onAccent: Color  { sheet.onAccent }
    static var rust: Color      { sheet.rust }

    /// Display headings: San Francisco bold.
    static func heading(_ size: CGFloat) -> Font {
        let font = Font.system(size: size * sheet.headingScale, weight: sheet.headingWeight)
        return sheet.condensed ? font.width(.condensed) : font
    }

    /// Small labels, badges and buttons.
    static func label(_ size: CGFloat = 12) -> Font {
        sheet.condensed
            ? .system(size: size, weight: .bold).width(.condensed)
            : .system(size: size + 1, weight: .semibold)
    }

    /// Long-form reading text (blog, scripture).
    static var reading: Font { .system(.body, design: sheet.readingDesign) }

    /// Letter spacing for labels; none in the system look.
    static func tracking(_ value: CGFloat) -> CGFloat { sheet.uppercaseHeadings ? value : 0 }

    /// Text case for headings (normal case in the standard iOS look).
    static var textCase: Text.Case? { sheet.uppercaseHeadings ? .uppercase : nil }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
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
