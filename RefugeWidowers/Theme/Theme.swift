import SwiftUI
import UIKit

/// Rugged, outdoors palette: pine forest, moss, timber, canvas tent and campfire ember.
enum Theme {
    static let pineDeep  = Color(hex: 0x111914)
    static let pine      = Color(hex: 0x18231C)
    static let moss      = Color(hex: 0x26372B)
    static let mossLight = Color(hex: 0x445C49)
    static let timber    = Color(hex: 0x7A5A3E)
    static let canvas    = Color(hex: 0xEDE3CC)
    static let canvasDim = Color(hex: 0xB3A88F)
    static let ember     = Color(hex: 0xE07B2C)
    static let rust      = Color(hex: 0xA3482A)
    static let stone     = Color(hex: 0x8E958C)

    /// Heavy condensed display type – stencil / trail-sign feel.
    static func heading(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.condensed)
    }

    /// Small uppercase labels and buttons.
    static func label(_ size: CGFloat = 12) -> Font {
        .system(size: size, weight: .bold).width(.condensed)
    }

    /// Long-form reading text (blog, scripture).
    static let reading = Font.system(.body, design: .serif)

    static func configureAppearance() {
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
