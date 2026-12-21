import StoreKit
import SwiftUI

/// The Ninefall Plus page: perks, one-time price, restore.
struct PlusView: View {
    let store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GameSheet {
            VStack(spacing: 8) {
                Text(verbatim: "NINEFALL")
                    .font(GameStyle.font(34, .black)).tracking(5)
                Text(verbatim: "PLUS")
                    .font(GameStyle.font(16, .black)).tracking(6)
                    .padding(.horizontal, 14).padding(.vertical, 4)
                    .background(Capsule().fill(GameStyle.gold))
                    .foregroundStyle(GameStyle.ink)
                tileRow.padding(.top, 14)
            }
            .padding(.bottom, 12)

            VStack(alignment: .leading, spacing: 18) {
                perk("arrow.counterclockwise", 2, "A free Continue every game",
                     "Keep a great run going without spending Continues.")
                perk("calendar", 6, "Daily archive",
                     "Replay any of the last 30 Dailies and beat your best.")
                perk("paintpalette.fill", 8, "Board themes",
                     "Forest, Plum and Graphite, on top of Midnight.")
                perk("heart.fill", 9, "Support an indie game",
                     "One purchase, no ads, no subscription. Shared with Family Sharing.")
            }
            .gamePanel(padding: 20)

            VStack(spacing: 10) {
                if store.isPlus {
                    Label("You have Plus. Thank you!", systemImage: "checkmark.seal.fill")
                        .font(GameStyle.font(17, .heavy))
                        .foregroundStyle(GameStyle.gold)
                        .padding(.vertical, 8)
                } else {
                    Button {
                        if let p = store.plus { Task { await store.buy(p) } }
                    } label: {
                        if store.state == .purchasing {
                            ProgressView().tint(GameStyle.ink)
                        } else {
                            Text("Get Plus · \(store.price(Store.plusID) ?? "…")")
                        }
                    }
                    .buttonStyle(.game(.gold))
                    .disabled(store.price(Store.plusID) == nil || store.state == .purchasing)

                    Text("One-time purchase.")
                        .font(GameStyle.font(13, .semibold)).foregroundStyle(GameStyle.dim)
                }

                if case .failed(let message) = store.state {
                    Text(message).font(GameStyle.font(13, .semibold))
                        .foregroundStyle(Palette.color(Palette.conflict))
                        .multilineTextAlignment(.center)
                } else if store.state == .pending {
                    Text("Waiting for approval…").font(GameStyle.font(13, .semibold)).foregroundStyle(GameStyle.dim)
                }

                Button("Restore Purchases") { Task { await store.restore() } }
                    .buttonStyle(.game(.secondary, compact: true))
                    .padding(.top, 4)
            }
            .padding(.top, 8)
        }
        .onChange(of: store.isPlus) { _, owned in if owned { dismiss() } }
    }

    /// Nine digit tiles: the game's signature, in miniature.
    private var tileRow: some View {
        HStack(spacing: 5) {
            ForEach(1...9, id: \.self) { d in
                Text(verbatim: "\(d)")
                    .font(GameStyle.font(15, .heavy))
                    .foregroundStyle(GameStyle.ink)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Palette.color(Palette.digits[d])))
            }
        }
        .accessibilityHidden(true)
    }

    private func perk(_ icon: String, _ color: Int, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(GameStyle.ink)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Palette.color(Palette.digits[color])))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(GameStyle.font(17, .heavy))
                Text(detail).font(GameStyle.font(14, .medium)).foregroundStyle(GameStyle.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The last 30 Dailies. Today's is free; earlier days need Plus.
struct DailyArchiveView: View {
    let isPlus: Bool
    let onPlay: (Date?) -> Void
    let onGetPlus: () -> Void

    private var days: [Date] {
        let today = Game.utcCalendar.startOfDay(for: Date())
        return (0..<30).compactMap { Game.utcCalendar.date(byAdding: .day, value: -$0, to: today) }
    }

    var body: some View {
        GameSheet(title: "Daily archive") {
            if !isPlus {
                Button(action: onGetPlus) {
                    Label("Unlock past Dailies with Plus", systemImage: "lock.open.fill")
                }
                .buttonStyle(.game(.gold, compact: true))
            }

            VStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    if index > 0 { PanelDivider() }
                    row(index: index, day: day)
                }
            }
            .gamePanel(padding: 12)

            Text("Past Dailies don't count for your streak or the leaderboard.")
                .font(GameStyle.font(12, .semibold))
                .foregroundStyle(.white.opacity(0.35))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
        }
    }

    private func row(index: Int, day: Date) -> some View {
        let best = UserDefaults.standard.integer(forKey: "bestScore.Daily.\(Game.dailySeed(for: day))")
        let locked = index > 0 && !isPlus
        return Button {
            onPlay(index == 0 ? nil : day)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if index == 0 { Text("Today") } else { Text(label(for: day)) }
                    }
                    .font(GameStyle.font(16, .bold))
                    Group {
                        if best > 0 { Text("Best \(best.formatted())") } else { Text("Not played") }
                    }
                    .font(GameStyle.font(12, .semibold))
                    .foregroundStyle(GameStyle.dim)
                }
                Spacer()
                Image(systemName: locked ? "lock.fill" : "play.fill")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(locked ? GameStyle.dim : GameStyle.ink)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(locked ? GameStyle.slot : GameMode.daily.color))
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.6 : 1)
    }

    private func label(for day: Date) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        style.timeZone = Game.utcCalendar.timeZone
        return day.formatted(style)
    }
}
