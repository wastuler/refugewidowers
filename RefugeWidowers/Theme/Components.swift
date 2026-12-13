import SwiftUI

// MARK: - Screen and card styling

extension View {
    /// Standard screen chrome: grouped background behind scrolling content.
    func appScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .foregroundStyle(Theme.text)
    }

    /// Rounded card used for every grouped block of content.
    func cardStyle(padding: CGFloat = 16, fill: Color = Theme.card) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(fill))
    }
}

/// Header banner: soft accent tint with a faint Refuge logo or mountain glyph, and an
/// optional centered SF Symbol.
struct BannerHeader: View {
    var height: CGFloat = 190
    var icon: String? = nil
    var showsLogo = false

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Theme.accent.opacity(0.18), Theme.card],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
            if showsLogo {
                Image("RefugeMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: height * 0.6, height: height * 0.6)
                    .foregroundStyle(Theme.accent.opacity(0.18))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(16)
            } else {
                Image(systemName: "mountain.2.fill")
                    .font(.system(size: height * 0.55))
                    .foregroundStyle(Theme.accent.opacity(0.12))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .offset(x: 10, y: height * 0.08)
            }
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.bottom, 18)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Building blocks

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Theme.tertiaryText)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PatchBadge: View {
    let text: String
    var icon: String? = nil
    var color: Color = Theme.accent

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon) }
            Text(text)
                .lineLimit(1)
        }
        .fixedSize()
        .font(Theme.label(11))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(color)
        .overlay(Capsule().strokeBorder(color.opacity(0.8), lineWidth: 1.2))
    }
}

/// Month / day block shown beside events and retreats.
struct DateStamp: View {
    let date: Date

    var body: some View {
        VStack(spacing: 0) {
            Text(date.monthAbbrev)
                .font(Theme.label(12))
                .foregroundStyle(Theme.accent)
            Text(date.dayNumber)
                .font(Theme.heading(26))
                .foregroundStyle(Theme.text)
        }
        .frame(width: 54, height: 58)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.highlight.opacity(0.55)))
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
                Circle().fill(LinearGradient(colors: [Color(.systemGray2), Color(.systemGray)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                Text(initials)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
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
                Text(title)
            }
            .font(Theme.label(12))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(isOn ? Theme.onAccent : Theme.text)
            .background(Capsule().fill(isOn ? Theme.accent : Theme.card))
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
                .foregroundStyle(Theme.accent)
            Text(title)
                .font(Theme.heading(18))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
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
                .foregroundStyle(Theme.accent)
                .frame(width: 20)
            Text(text)
                .foregroundStyle(Theme.text)
        }
        .font(.body)
    }
}

// MARK: - Buttons

// One family of buttons for the whole app, modeled on iOS's standard styles.
// Buttons with `role: .destructive` turn red automatically.

private func buttonTint(_ configuration: ButtonStyleConfiguration) -> Color {
    configuration.role == .destructive ? Theme.destructive : Theme.accent
}

/// Main action: iOS filled button (like `.borderedProminent`, large), full width.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(.white)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isEnabled ? buttonTint(configuration) : Color(.systemGray3)))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Secondary action: iOS tinted button (like `.bordered`, large), full width.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let tint = buttonTint(configuration)
        return configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(isEnabled ? tint : Theme.tertiaryText)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(isEnabled ? 0.12 : 0.05)))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Small inline action inside a row or card: iOS tinted button (like `.bordered`, small).
struct SmallButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let tint = buttonTint(configuration)
        return configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .foregroundStyle(isEnabled ? tint : Theme.tertiaryText)
            .background(Capsule().fill(tint.opacity(isEnabled ? 0.12 : 0.05)))
            .opacity(configuration.isPressed ? 0.7 : 1)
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
                .foregroundStyle(Theme.accent)
            Text(text)
                .font(.title3.italic())
                .foregroundStyle(Theme.text)
            Text("— \(reference) (KJV)")
                .font(Theme.label(13))
                .foregroundStyle(Theme.secondaryText)
        }
        .cardStyle(fill: Theme.highlight.opacity(0.45))
    }
}

// MARK: - Role tags

extension MemberRole {
    var color: Color {
        switch self {
        case .admin: Color(.systemRed)
        case .staff: Color(.systemOrange)
        case .guide: Color(.systemGreen)
        case .attendee: Color(.systemIndigo)
        case .invited: Color(.systemTeal)
        case .prospect: Color(.systemGray)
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
                        Text(compact ? role.title : role.title)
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
