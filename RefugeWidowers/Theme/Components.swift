import SwiftUI

// MARK: - Backgrounds

/// Topographic contour lines over deep pine – the app's signature backdrop.
struct TopoBackground: View {
    var lineColor: Color = Theme.canvas.opacity(0.045)

    var body: some View {
        if Theme.sheet.decorativeBackgrounds {
            topo
        } else {
            Theme.pine.ignoresSafeArea()
        }
    }

    private var topo: some View {
        Canvas { ctx, size in
            let centers = [
                CGPoint(x: size.width * 0.12, y: size.height * 0.18),
                CGPoint(x: size.width * 0.92, y: size.height * 0.72)
            ]
            for (ci, c) in centers.enumerated() {
                for r in 1...16 {
                    var path = Path()
                    let base = CGFloat(r) * 36
                    let steps = 96
                    for s in 0...steps {
                        let t = Double(s) / Double(steps) * .pi * 2
                        let wobble = 1
                            + 0.10 * sin(3 * t + Double(r) * 0.6 + Double(ci))
                            + 0.06 * cos(5 * t - Double(r) * 0.3)
                        let rad = base * CGFloat(wobble)
                        let p = CGPoint(x: c.x + rad * CGFloat(cos(t)),
                                        y: c.y + rad * 0.8 * CGFloat(sin(t)))
                        if s == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    path.closeSubpath()
                    ctx.stroke(path, with: .color(lineColor), lineWidth: 1)
                }
            }
        }
        .background(Theme.pine)
        .ignoresSafeArea()
    }
}

/// Layered mountain ridges with a setting sun – used as a hero header.
struct RidgelineHeader: View {
    var height: CGFloat = 190
    var icon: String? = nil
    /// Shows the Refuge logo in the sky instead of the sun.
    var showsLogo = false

    var body: some View {
        if Theme.sheet.decorativeBackgrounds {
            ridges
        } else {
            systemBanner
        }
    }

    /// Plain banner for the system look: soft fill, faint mountain glyph.
    private var systemBanner: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Theme.ember.opacity(0.18), Theme.moss],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
            Group {
                if showsLogo {
                    Image("RefugeMark")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: height * 0.6, height: height * 0.6)
                        .foregroundStyle(Theme.ember.opacity(0.18))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(16)
                } else {
                    Image(systemName: "mountain.2.fill")
                        .font(.system(size: height * 0.55))
                        .foregroundStyle(Theme.ember.opacity(0.12))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .offset(x: 10, y: height * 0.08)
                }
            }
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Theme.ember)
                    .padding(.bottom, 18)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var ridges: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Theme.rust.opacity(0.65), Theme.ember.opacity(0.35), Theme.pine],
                           startPoint: .top, endPoint: .bottom)
            Group {
                if showsLogo {
                    Image("RefugeMark")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 72)
                        .foregroundStyle(Theme.ember.opacity(0.95))
                } else {
                    Circle()
                        .fill(Theme.ember.opacity(0.9))
                        .frame(width: 64, height: 64)
                }
            }
            .offset(x: 70, y: -height * 0.42)
            Ridge(seed: 1, peak: 0.62).fill(Theme.mossLight.opacity(0.75))
            Ridge(seed: 2.4, peak: 0.46).fill(Theme.moss)
            Ridge(seed: 4.1, peak: 0.28).fill(Theme.pineDeep)
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Theme.canvas)
                    .padding(.bottom, 18)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct Ridge: Shape {
    var seed: Double
    var peak: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: rect.maxY))
        let steps = 48
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let n = 0.55 + 0.28 * sin(t * 6.0 + seed * 1.7)
                + 0.14 * sin(t * 13 + seed * 3.1)
                + 0.06 * sin(t * 31 + seed)
            let x = rect.width * CGFloat(t)
            let y = rect.maxY - rect.height * peak * CGFloat(n)
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Cards & headers

struct RuggedCard: ViewModifier {
    var padding: CGFloat = 16
    var fill: Color = Theme.moss

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(fill.opacity(0.94)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.canvas.opacity(0.12), lineWidth: 1))
    }
}

extension View {
    func ruggedCard(padding: CGFloat = 16, fill: Color = Theme.moss) -> some View {
        modifier(RuggedCard(padding: padding, fill: fill))
    }

    /// Standard screen chrome: topo backdrop, light text.
    func refugeScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(TopoBackground())
            .foregroundStyle(Theme.canvas)
    }
}

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Rectangle().fill(Theme.ember).frame(width: 18, height: 3)
                Text(title.themedCase)
                    .font(Theme.heading(20))
                    .tracking(Theme.tracking(1.2))
                    .foregroundStyle(Theme.canvas)
            }
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Theme.canvasDim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PatchBadge: View {
    let text: String
    var icon: String? = nil
    var color: Color = Theme.ember

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon) }
            Text(text.themedCase)
                .lineLimit(1)
        }
        .fixedSize()
        .font(Theme.label(11))
        .tracking(Theme.tracking(0.8))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(color)
        .overlay(Capsule().strokeBorder(color.opacity(0.8), lineWidth: 1.2))
    }
}

/// Date "stamp" like a burned wood tag.
struct DateStamp: View {
    let date: Date

    var body: some View {
        VStack(spacing: 0) {
            Text(date.monthAbbrev)
                .font(Theme.label(12))
                .foregroundStyle(Theme.ember)
            Text(date.dayNumber)
                .font(Theme.heading(26))
                .foregroundStyle(Theme.canvas)
        }
        .frame(width: 54, height: 58)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.timber.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.canvas.opacity(0.15)))
    }
}

struct AvatarView: View {
    let name: String
    var imageData: Data? = nil
    var size: CGFloat = 40

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map { String($0) }.joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    var body: some View {
        ZStack {
            if let imageData, let ui = UIImage(data: imageData) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                Circle().fill(LinearGradient(colors: Theme.isSystem ? [Color(.systemGray2), Color(.systemGray)] : [Theme.timber, Theme.rust],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                Text(initials)
                    .font(.system(size: size * 0.38, weight: .black).width(.condensed))
                    .foregroundStyle(Theme.isSystem ? .white : Theme.canvas)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Theme.canvas.opacity(0.2), lineWidth: 1))
    }
}

struct Chip: View {
    let title: String
    var icon: String? = nil
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon) }
                Text(title.themedCase)
            }
            .font(Theme.label(12))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(isOn ? Theme.onAccent : Theme.canvas)
            .background(Capsule().fill(isOn ? Theme.ember : Theme.moss))
            .overlay(Capsule().strokeBorder(Theme.canvas.opacity(isOn ? 0 : 0.15)))
        }
        .buttonStyle(.plain)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 36, weight: .semibold))
                .foregroundStyle(Theme.ember)
            Text(title.themedCase)
                .font(Theme.heading(18))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.canvasDim)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 20)
    }
}

struct InfoRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Theme.ember)
                .frame(width: 20)
            Text(text)
                .foregroundStyle(Theme.canvas)
        }
        .font(.subheadline)
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label(16))
            .textCase(Theme.textCase)
            .tracking(Theme.tracking(1))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(Theme.onAccent)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.ember))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label(15))
            .textCase(Theme.textCase)
            .tracking(Theme.tracking(1))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .foregroundStyle(Theme.canvas)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.moss))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.canvas.opacity(0.25), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Scripture block used on the home screen and in blog posts.
struct ScriptureCard: View {
    let text: String
    let reference: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "quote.opening")
                .font(.title2)
                .foregroundStyle(Theme.ember)
            Text(text)
                .font(.system(.title3, design: .serif).italic())
                .foregroundStyle(Theme.canvas)
            Text("— \(reference) (KJV)")
                .font(Theme.label(13))
                .foregroundStyle(Theme.canvasDim)
        }
        .ruggedCard(fill: Theme.timber.opacity(0.45))
    }
}

extension String {
    /// Uppercased in the Refuge look, unchanged in the System look.
    var themedCase: String { Theme.sheet.uppercaseHeadings ? uppercased() : self }
}

// MARK: - Role tags

extension MemberRole {
    var color: Color {
        switch self {
        case .admin: Theme.rust
        case .staff: Theme.ember
        case .guide: Theme.isSystem ? Color(.systemGreen) : Color(hex: 0x6E9B5B)
        case .attendee: Theme.isSystem ? Color(.systemIndigo) : Color(hex: 0x4F7CAC)
        case .invited: Color(hex: 0xA97C1E)
        case .prospect: Theme.isSystem ? Color(.systemGray) : Color(hex: 0x6F766E)
        }
    }
}

/// Filled tags for Admin / Staff / Guide. `compact` is for name lines on posts and messages.
struct RoleTags: View {
    let roles: [MemberRole]
    var compact = true

    var body: some View {
        if !roles.isEmpty {
            HStack(spacing: 4) {
                ForEach(roles) { role in
                    HStack(spacing: 3) {
                        if !compact { Image(systemName: role.icon) }
                        Text(compact ? role.title : role.title.themedCase)
                            .lineLimit(1)
                    }
                    .fixedSize()
                    .font(Theme.label(compact ? 10 : 11))
                    .padding(.horizontal, compact ? 6 : 8)
                    .padding(.vertical, compact ? 2 : 4)
                    .foregroundStyle(.white)
                    .background(Capsule().fill(role.color))
                    .accessibilityLabel(role.title)
                }
            }
        }
    }
}
