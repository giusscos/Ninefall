import SwiftUI

struct StatsView: View {
    let stats: Stats
    let gameCenter: GameCenter

    var body: some View {
        let d = stats.data
        GameSheet(title: "Stats") {
            HStack(spacing: 8) {
                StatTile(value: d.games.formatted(), label: "Games")
                StatTile(value: d.sudokus.formatted(), label: "Sudokus")
                StatTile(value: d.regions.formatted(), label: "Clears")
                StatTile(value: "×\(d.bestCombo)", label: "Best combo")
            }
            .gamePanel(padding: 10)

            SectionLabel(text: "Daily").padding(.top, 8)
            VStack(spacing: 0) {
                PanelRow(icon: "flame.fill", iconColor: Palette.color(Palette.digits[2]), title: "Current streak") {
                    value(stats.todayStreak.formatted())
                }
                PanelDivider()
                PanelRow(icon: "crown.fill", iconColor: GameStyle.gold, title: "Best streak") {
                    value(d.bestDailyStreak.formatted())
                }
                PanelDivider()
                PanelRow(icon: "calendar", iconColor: GameMode.daily.color, title: "Played today") {
                    let played = d.playedDaily(today: StatsData.dayNumber(Date()))
                    Group { if played { Text("Yes") } else { Text("Not yet") } }
                        .font(GameStyle.font(16, .heavy))
                        .foregroundStyle(played ? Palette.color(Palette.digits[4]) : GameStyle.dim)
                }
            }
            .gamePanel(padding: 12)

            SectionLabel(text: "Best scores").padding(.top, 8)
            VStack(spacing: 0) {
                ForEach(Array(GameMode.allCases.enumerated()), id: \.offset) { i, mode in
                    let m = d.modes[mode.rawValue] ?? .init()
                    if i > 0 { PanelDivider() }
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 4).fill(mode.color).frame(width: 8, height: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mode.title).font(GameStyle.font(16, .bold))
                            Text("Games: \(m.games) · avg \(m.average.formatted())")
                                .font(GameStyle.font(12, .semibold)).foregroundStyle(GameStyle.dim)
                        }
                        Spacer()
                        Text(m.best.formatted()).font(GameStyle.font(22, .heavy)).monospacedDigit()
                    }
                    .frame(minHeight: 44)
                }
            }
            .gamePanel(padding: 12)

            SectionLabel(text: "Game Center").padding(.top, 8)
            VStack(spacing: 8) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(GameMode.allCases) { mode in
                        Button {
                            gameCenter.showLeaderboard(for: mode)
                        } label: {
                            Label(mode.title, systemImage: "trophy.fill")
                        }
                        .buttonStyle(.game(.secondary, compact: true))
                    }
                }
                Group {
                    if gameCenter.isAuthenticated, let name = gameCenter.playerName {
                        Text("Signed in as \(name).")
                    } else if gameCenter.isAuthenticated {
                        Text("Signed in to Game Center.")
                    } else {
                        Text("Sign in to Game Center in the Settings app to post scores.")
                    }
                }
                .font(GameStyle.font(12, .semibold))
                .foregroundStyle(.white.opacity(0.35))
                .multilineTextAlignment(.center)
                .padding(.top, 4)
            }
            .gamePanel(padding: 12)
        }
    }

    private func value(_ s: String) -> some View {
        Text(s).font(GameStyle.font(20, .heavy)).monospacedDigit()
    }
}
