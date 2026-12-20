import StoreKit
import SwiftUI

/// The Ninefall Plus page: perks, one-time price, restore.
struct PlusView: View {
    let store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 6) {
                        Text("NINEFALL")
                            .font(.system(size: 30, weight: .black, design: .rounded)).tracking(4)
                        Text("PLUS")
                            .font(.system(size: 16, weight: .black, design: .rounded)).tracking(6)
                            .padding(.horizontal, 12).padding(.vertical, 4)
                            .background(Capsule().fill(Palette.color(Palette.gold)))
                            .foregroundStyle(Palette.color(Palette.background))
                    }
                    .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 18) {
                        perk("arrow.counterclockwise.circle.fill", 2, "A free Continue every game",
                             "Keep a great run going without spending Continues.")
                        perk("calendar", 6, "Daily archive",
                             "Replay any of the last 30 Dailies and beat your best.")
                        perk("paintpalette.fill", 8, "Board themes",
                             "Forest, Plum and Graphite, on top of Midnight.")
                        perk("heart.fill", 1, "Support an indie game",
                             "One purchase, no ads, no subscription. Shared with Family Sharing.")
                    }
                    .padding(20)
                    .background(RoundedRectangle(cornerRadius: 20).fill(Palette.color(Palette.panel)))

                    if store.isPlus {
                        Label("You have Plus. Thank you!", systemImage: "checkmark.seal.fill")
                            .font(.headline)
                            .foregroundStyle(Palette.color(Palette.digits[4]))
                    } else {
                        Button {
                            if let p = store.plus { Task { await store.buy(p) } }
                        } label: {
                            Group {
                                if store.state == .purchasing {
                                    ProgressView()
                                } else {
                                    Text("Get Plus · \(store.plus?.displayPrice ?? "…")")
                                }
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Palette.color(Palette.digits[6]))
                        .disabled(store.plus == nil || store.state == .purchasing)

                        Text("One-time purchase.").font(.footnote).foregroundStyle(.secondary)
                    }

                    if case .failed(let message) = store.state {
                        Text(message).font(.footnote).foregroundStyle(.red)
                    } else if store.state == .pending {
                        Text("Waiting for approval…").font(.footnote).foregroundStyle(.secondary)
                    }

                    Button("Restore Purchases") { Task { await store.restore() } }
                        .font(.subheadline)
                }
                .padding(24)
                .foregroundStyle(.white)
            }
            .background(Palette.color(Palette.background).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: store.isPlus) { _, owned in if owned { dismiss() } }
    }

    private func perk(_ icon: String, _ color: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(Palette.color(Palette.digits[color]))
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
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
        NavigationStack {
            List {
                if !isPlus {
                    Section {
                        Button(action: onGetPlus) {
                            Label("Unlock past Dailies with Plus", systemImage: "lock.open.fill")
                        }
                    }
                }
                Section {
                    ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                        let best = UserDefaults.standard.integer(forKey: "bestScore.Daily.\(Game.dailySeed(for: day))")
                        let locked = index > 0 && !isPlus
                        Button {
                            onPlay(index == 0 ? nil : day)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(index == 0 ? "Today" : label(for: day)).font(.headline)
                                    Text(best > 0 ? "Best \(best.formatted())" : "Not played")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: locked ? "lock.fill" : "play.fill")
                                    .foregroundStyle(locked ? .secondary : Palette.color(Palette.digits[6]))
                            }
                        }
                        .disabled(locked)
                        .foregroundStyle(.white)
                    }
                } footer: {
                    Text("Past Dailies don't count for your streak or the leaderboard.")
                }
            }
            .navigationTitle("Daily archive")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func label(for day: Date) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        style.timeZone = Game.utcCalendar.timeZone
        return day.formatted(style)
    }
}
