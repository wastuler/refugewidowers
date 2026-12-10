import SwiftUI
import UIKit

/// The two looks the app can wear. Chosen in Profile → Appearance.
enum AppStyle: String, CaseIterable, Identifiable {
    case outdoors
    case system

    var id: String { rawValue }
    var title: String { self == .outdoors ? "Outdoors" : "System" }
    var subtitle: String {
        self == .outdoors
            ? "Dark pine and campfire look with trail-sign type."
            : "Standard iOS look. Follows Light and Dark Mode."
    }

    static let storageKey = "appStyle"
}

/// A style sheet: every color and type decision the views use.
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

    /// Outdoors: pine forest, moss, timber, canvas tent and campfire ember.
    static let outdoors = StyleSheet(
        pineDeep:  Color(hex: 0x111914),
        pine:      Color(hex: 0x18231C),
        moss:      Color(hex: 0x26372B),
        mossLight: Color(hex: 0x445C49),
        timber:    Color(hex: 0x7A5A3E),
        canvas:    Color(hex: 0xEDE3CC),
        canvasDim: Color(hex: 0xB3A88F),
        stone:     Color(hex: 0x8E958C),
        ember:     Color(hex: 0xE07B2C),
        onAccent:  Color(hex: 0x111914),
        rust:      Color(hex: 0xA3482A),
        headingWeight: .black,
        headingScale: 1,
        condensed: true,
        uppercaseHeadings: true,
        readingDesign: .serif,
        decorativeBackgrounds: true,
        colorScheme: .dark)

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

/// Global access to the active style sheet. `RefugeWidowersApp` sets it from the saved
/// preference and rebuilds the view tree when it changes.
enum Theme {
    private(set) static var style: AppStyle = .outdoors
    static var sheet: StyleSheet { style == .outdoors ? .outdoors : .system }
    static var isSystem: Bool { style == .system }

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

    /// Display headings. Outdoors: heavy condensed trail-sign type. System: SF bold.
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

    /// Uppercase for Outdoors, normal case for System.
    static var textCase: Text.Case? { sheet.uppercaseHeadings ? .uppercase : nil }

    static func apply(_ newStyle: AppStyle) {
        style = newStyle
        configureAppearance()
        // preferredColorScheme(nil) doesn't always release a previous .dark override,
        // so set the windows directly too.
        let interfaceStyle: UIUserInterfaceStyle = sheet.colorScheme == .dark ? .dark : .unspecified
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            scene.windows.forEach { $0.overrideUserInterfaceStyle = interfaceStyle }
        }
    }

    static func configureAppearance() {
        if isSystem {
            configureSystemAppearance()
        } else {
            configureOutdoorsAppearance()
        }
    }

    private static func configureSystemAppearance() {
        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = edge
        UINavigationBar.appearance().tintColor = nil

        let tab = UITabBarAppearance()
        tab.configureWithDefaultBackground()
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
        UITabBar.appearance().unselectedItemTintColor = nil

        let seg = UISegmentedControl.appearance()
        seg.selectedSegmentTintColor = nil
        seg.backgroundColor = nil
        seg.setTitleTextAttributes(nil, for: .selected)
        seg.setTitleTextAttributes(nil, for: .normal)
    }

    private static func configureOutdoorsAppearance() {
        let canvasUI = UIColor(canvas)
        let emberUI = UIColor(ember)

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(pineDeep)
        nav.shadowColor = UIColor(canvas.opacity(0.08))
        nav.largeTitleTextAttributes = [
            .foregroundColor: canvasUI,
            .font: UIFont.systemFont(ofSize: 36, weight: .black, width: .condensed)
        ]
        nav.titleTextAttributes = [
            .foregroundColor: canvasUI,
            .font: UIFont.systemFont(ofSize: 19, weight: .heavy, width: .condensed)
        ]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = emberUI

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(pineDeep)
        tab.shadowColor = UIColor(canvas.opacity(0.08))
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
        UITabBar.appearance().unselectedItemTintColor = UIColor(canvasDim)

        let seg = UISegmentedControl.appearance()
        seg.selectedSegmentTintColor = emberUI
        seg.backgroundColor = UIColor(moss)
        seg.setTitleTextAttributes([
            .foregroundColor: UIColor(pineDeep),
            .font: UIFont.systemFont(ofSize: 14, weight: .heavy, width: .condensed)
        ], for: .selected)
        seg.setTitleTextAttributes([
            .foregroundColor: canvasUI,
            .font: UIFont.systemFont(ofSize: 14, weight: .semibold, width: .condensed)
        ], for: .normal)
    }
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
