import SwiftUI

/// Shared look for every sheet, card and button outside the board, so menus feel like the game:
/// the theme's dark panels, rounded heavy type and buttons colored like the digit tiles.
enum GameStyle {
    static func font(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static var accent: Color { Palette.color(Palette.digits[6]) }
    static var gold: Color { Palette.color(Palette.gold) }
    static var ink: Color { Palette.color(Palette.ink) }
    static var panel: Color { Palette.color(Palette.panel) }
    static var slot: Color { Palette.color(Palette.slotB) }
    static var background: Color { Palette.color(Palette.background) }
    static let hairline = Color.white.opacity(0.07)
    static let dim = Color.white.opacity(0.55)
}

extension GameMode {
    /// The mode's name in the player's language.
    var title: String {
        switch self {
        case .classic: String(localized: "Classic")
        case .zen: String(localized: "Zen")
        case .expert: String(localized: "Expert")
        case .daily: String(localized: "Daily")
        }
    }

    /// Each mode borrows a digit color, so it reads the same in Settings and Stats.
    var color: Color {
        switch self {
        case .classic: Palette.color(Palette.digits[6])
        case .zen: Palette.color(Palette.digits[5])
        case .expert: Palette.color(Palette.digits[1])
        case .daily: Palette.color(Palette.digits[3])
        }
    }
}

// MARK: - Buttons

/// A chunky rounded button, filled like a digit tile.
struct GameButtonStyle: ButtonStyle {
    enum Kind { case primary, gold, secondary, destructive }
    var kind: Kind = .primary
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        GameButtonBody(configuration: configuration, kind: kind, compact: compact)
    }

    private struct GameButtonBody: View {
        let configuration: Configuration
        let kind: Kind
        let compact: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(GameStyle.font(compact ? 15 : 17, .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: compact ? 42 : 52)
                .foregroundStyle(foreground)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(fill))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(kind == .secondary || kind == .destructive ? 0.06 : 0), lineWidth: 1))
                .scaleEffect(configuration.isPressed ? 0.96 : 1)
                .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
                .animation(.snappy(duration: 0.15), value: configuration.isPressed)
        }

        private var fill: Color {
            switch kind {
            case .primary: GameStyle.accent
            case .gold: GameStyle.gold
            case .secondary, .destructive: GameStyle.slot
            }
        }

        private var foreground: Color {
            switch kind {
            case .primary, .gold: GameStyle.ink
            case .secondary: .white
            case .destructive: Palette.color(Palette.digits[1])
            }
        }
    }
}

extension ButtonStyle where Self == GameButtonStyle {
    static var game: GameButtonStyle { GameButtonStyle() }
    static func game(_ kind: GameButtonStyle.Kind, compact: Bool = false) -> GameButtonStyle {
        GameButtonStyle(kind: kind, compact: compact)
    }
}

/// A round icon button for sheet headers.
struct CircleIconButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .heavy))
                .frame(width: 34, height: 34)
                .background(Circle().fill(GameStyle.slot))
        }
        .foregroundStyle(.white)
        .accessibilityLabel(label)
    }
}

// MARK: - Panels and sheets

extension View {
    /// A board-colored card.
    func gamePanel(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(GameStyle.panel))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(GameStyle.hairline, lineWidth: 1))
    }

    /// A floating card over the board (pause, game over, continue).
    func gameCard() -> some View {
        self
            .foregroundStyle(.white)
            .padding(24)
            .frame(maxWidth: 340)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(GameStyle.panel))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.09), lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 30, y: 12)
            .padding(.horizontal, 24)
    }

    /// Colors and corner radius for a sheet that shows a `GameSheet`.
    func gameSheetPresentation() -> some View {
        self
            .presentationBackground(GameStyle.background)
            .presentationCornerRadius(30)
            .presentationDragIndicator(.visible)
    }
}

/// Small spaced-out caps above a group, like the HOLD and NEXT labels.
struct SectionLabel: View {
    let text: LocalizedStringKey
    var body: some View {
        Text(text)
            .font(GameStyle.font(12, .heavy))
            .tracking(1.5)
            .textCase(.uppercase)
            .foregroundStyle(GameStyle.dim)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
    }
}

/// A full-height sheet with a game-style header and a close button.
struct GameSheet<Content: View>: View {
    var title: LocalizedStringKey?
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Group { if let title { Text(title) } }
                    .font(GameStyle.font(22, .black))
                    .tracking(2.5)
                    .textCase(.uppercase)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer()
                CircleIconButton(systemImage: "xmark", label: "Close") { dismiss() }
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 12)

            ScrollView {
                VStack(spacing: 12) { content }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(.white)
        .background(GameStyle.background.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

/// One line in a panel: icon, title, optional detail, trailing content.
struct PanelRow<Trailing: View>: View {
    var icon: String? = nil
    var iconColor: Color = .white
    let title: LocalizedStringKey
    var detail: Text? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(iconColor)
                    .frame(width: 30, height: 30)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(GameStyle.slot))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(GameStyle.font(16, .bold))
                if let detail { detail.font(GameStyle.font(13, .medium)).foregroundStyle(GameStyle.dim) }
            }
            Spacer(minLength: 8)
            trailing
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

extension PanelRow where Trailing == EmptyView {
    init(icon: String? = nil, iconColor: Color = .white, title: LocalizedStringKey, detail: Text? = nil) {
        self.init(icon: icon, iconColor: iconColor, title: title, detail: detail) { EmptyView() }
    }
}

struct PanelDivider: View {
    var body: some View { Rectangle().fill(GameStyle.hairline).frame(height: 1).padding(.vertical, 4) }
}

/// A big number over a small caps label, as on the share card.
struct StatTile: View {
    let value: String
    let label: LocalizedStringKey
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(GameStyle.font(22, .heavy)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(GameStyle.font(9, .heavy)).tracking(0.8).textCase(.uppercase)
                .foregroundStyle(GameStyle.dim)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameStyle.slot.opacity(0.6)))
    }
}

/// Toggle tinted with the accent and set in the game's type.
struct GameToggle: View {
    let title: LocalizedStringKey
    let icon: String
    let color: Color
    @Binding var isOn: Bool
    var body: some View {
        PanelRow(icon: icon, iconColor: color, title: title) {
            Toggle(isOn: $isOn) { EmptyView() }.labelsHidden().tint(GameStyle.accent)
        }
    }
}
