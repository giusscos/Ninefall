import SwiftUI

struct SettingsView: View {
    @Bindable var game: Game
    @Bindable var feedback: Feedback
    let store: Store
    @Binding var themeRaw: String
    var showTutorial: () -> Void
    var playDaily: (Date?) -> Void
    @State private var showPlus = false
    @State private var showArchive = false
    @State private var confirmRestart = false

    var body: some View {
        GameSheet(title: "Settings") {
            plusCard

            SectionLabel(text: "Mode").padding(.top, 8)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(GameMode.allCases) { mode in modeChip(mode) }
                }
                Text(game.mode.blurb)
                    .font(GameStyle.font(14, .medium))
                    .foregroundStyle(GameStyle.dim)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Switching mode starts a new game.")
                    .font(GameStyle.font(12, .semibold))
                    .foregroundStyle(.white.opacity(0.35))
                PanelDivider()
                Button { showArchive = true } label: {
                    PanelRow(icon: "calendar", iconColor: GameMode.daily.color, title: "Daily archive",
                             detail: Text(store.isPlus ? "Replay the last 30 Dailies" : "Today's Daily is free")) {
                        Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(GameStyle.dim)
                    }
                }
                .buttonStyle(.plain)
            }
            .gamePanel()

            SectionLabel(text: "Board theme").padding(.top, 8)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ForEach(Palette.Theme.allCases) { theme in themeSwatch(theme) }
                }
                if !store.isPlus {
                    Text("Forest, Plum and Graphite come with Plus.")
                        .font(GameStyle.font(12, .semibold))
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
            .gamePanel()

            SectionLabel(text: "Feel").padding(.top, 8)
            VStack(spacing: 0) {
                GameToggle(title: "Sound", icon: "speaker.wave.2.fill", color: Palette.color(Palette.digits[2]),
                           isOn: $feedback.soundOn)
                PanelDivider()
                GameToggle(title: "Haptics", icon: "iphone.radiowaves.left.and.right",
                           color: Palette.color(Palette.digits[8]), isOn: $feedback.hapticsOn)
                PanelDivider()
                GameToggle(title: "Highlight repeated digits", icon: "exclamationmark.square.fill",
                           color: Palette.color(Palette.conflict), isOn: $game.showConflicts)
            }
            .gamePanel(padding: 12)

            SectionLabel(text: "Help").padding(.top, 8)
            VStack(alignment: .leading, spacing: 12) {
                Button(action: showTutorial) {
                    PanelRow(icon: "questionmark", iconColor: GameStyle.accent, title: "How to play") {
                        Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(GameStyle.dim)
                    }
                }
                .buttonStyle(.plain)
                PanelDivider()
                gestureHint("hand.draw.fill", "Drag sideways to move")
                gestureHint("hand.tap.fill", "Tap to rotate")
                gestureHint("arrow.up", "Swipe up to cycle digits")
                gestureHint("arrow.down", "Drag down to soft drop")
                gestureHint("arrow.down.to.line", "Flick down to hard drop")
            }
            .gamePanel()

            HStack(spacing: 10) {
                Button("Restore Purchases") { Task { await store.restore() } }
                    .buttonStyle(.game(.secondary, compact: true))
                Button("Restart") { confirmRestart = true }
                    .buttonStyle(.game(.destructive, compact: true))
            }
            .padding(.top, 12)
        }
        .confirmationDialog("Restart this game?", isPresented: $confirmRestart, titleVisibility: .visible) {
            Button("Restart", role: .destructive) { game.reset(); game.isPaused = true }
        }
        .sheet(isPresented: $showPlus) { PlusView(store: store).gameSheetPresentation() }
        .sheet(isPresented: $showArchive) {
            DailyArchiveView(isPlus: store.isPlus,
                             onPlay: { date in
                                 showArchive = false
                                 playDaily(date)
                             },
                             onGetPlus: {
                                 showArchive = false
                                 // Let the archive sheet finish closing before opening Plus.
                                 DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { showPlus = true }
                             })
            .gameSheetPresentation()
        }
    }

    @ViewBuilder private var plusCard: some View {
        if store.isPlus {
            Button { showPlus = true } label: {
                PanelRow(icon: "checkmark.seal.fill", iconColor: GameStyle.gold, title: "Ninefall Plus",
                         detail: Text("Thank you for your support!")) {
                    Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(GameStyle.dim)
                }
            }
            .buttonStyle(.plain)
            .gamePanel(padding: 12)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Text(verbatim: "NINEFALL").font(GameStyle.font(18, .black)).tracking(3)
                    Text(verbatim: "PLUS")
                        .font(GameStyle.font(12, .black)).tracking(3)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(GameStyle.gold))
                        .foregroundStyle(GameStyle.ink)
                }
                Text("A free Continue every game, the Daily archive and three new board themes.")
                    .font(GameStyle.font(14, .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
                Button { showPlus = true } label: {
                    if let price = store.price(Store.plusID) {
                        Text("Get Plus · \(price)")
                    } else {
                        Text("Get Plus")
                    }
                }
                .buttonStyle(.game(.gold, compact: true))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [GameStyle.gold.opacity(0.22), GameStyle.panel],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(GameStyle.gold.opacity(0.35), lineWidth: 1))
        }
    }

    private func modeChip(_ mode: GameMode) -> some View {
        let selected = game.mode == mode
        return Button {
            if !selected { game.setMode(mode) }
        } label: {
            Text(mode.title)
                .font(GameStyle.font(14, .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: 40)
                .foregroundStyle(selected ? GameStyle.ink : .white)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? mode.color : GameStyle.slot))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(.snappy(duration: 0.2), value: selected)
    }

    private func themeSwatch(_ theme: Palette.Theme) -> some View {
        let locked = theme.needsPlus && !store.isPlus
        let selected = themeRaw == theme.rawValue
        let c = theme.colors
        return Button {
            if locked { showPlus = true } else { themeRaw = theme.rawValue }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.color(Palette.rgb(c.background)))
                    VStack(spacing: 3) {
                        HStack(spacing: 3) { mini(c.slotA); mini(c.slotB); mini(nil, 4) }
                        HStack(spacing: 3) { mini(nil, 7); mini(c.slotA); mini(c.slotB) }
                    }
                    .opacity(locked ? 0.45 : 1)
                    if locked {
                        Image(systemName: "lock.fill").font(.system(size: 13, weight: .bold))
                    }
                }
                .frame(height: 52)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? .white : GameStyle.hairline, lineWidth: selected ? 2 : 1))
                Text(theme.rawValue)
                    .font(GameStyle.font(11, .bold))
                    .foregroundStyle(selected ? .white : GameStyle.dim)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(Text(theme.rawValue))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func mini(_ hex: UInt32?, _ digit: Int = 0) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(hex.map { Palette.color(Palette.rgb($0)) } ?? Palette.color(Palette.digits[digit]))
            .frame(width: 11, height: 11)
    }

    private func gestureHint(_ icon: String, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(GameStyle.dim)
                .frame(width: 30)
            Text(text).font(GameStyle.font(14, .medium)).foregroundStyle(.white.opacity(0.8))
        }
    }
}
