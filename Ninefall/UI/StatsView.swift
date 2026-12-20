import SwiftUI

struct StatsView: View {
    let stats: Stats
    let gameCenter: GameCenter

    var body: some View {
        let d = stats.data
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 0) {
                        tile("\(d.games)", "GAMES")
                        tile("\(d.sudokus)", "SUDOKUS")
                        tile("\(d.regions)", "CLEARS")
                        tile("×\(d.bestCombo)", "BEST COMBO")
                    }
                    .listRowInsets(EdgeInsets(top: 12, leading: 8, bottom: 12, trailing: 8))
                }

                Section("Daily") {
                    LabeledContent("Current streak", value: "🔥 \(stats.todayStreak)")
                    LabeledContent("Best streak", value: "\(d.bestDailyStreak)")
                    LabeledContent("Played today",
                                   value: d.playedDaily(today: StatsData.dayNumber(Date())) ? "Yes" : "Not yet")
                }

                Section("Best scores") {
                    ForEach(GameMode.allCases) { mode in
                        let m = d.modes[mode.rawValue] ?? .init()
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.rawValue).font(.headline)
                                Text("\(m.games) games · avg \(m.average.formatted())")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(m.best.formatted()).font(.title3.bold()).monospacedDigit()
                        }
                    }
                }

                Section {
                    ForEach(GameMode.allCases) { mode in
                        Button {
                            gameCenter.showLeaderboard(for: mode)
                        } label: {
                            Label("\(mode.rawValue) leaderboard", systemImage: "trophy")
                        }
                    }
                } header: {
                    Text("Game Center")
                } footer: {
                    Text(gameCenter.isAuthenticated
                         ? "Signed in as \(gameCenter.playerName ?? "you")."
                         : "Sign in to Game Center in the Settings app to post scores.")
                }
            }
            .navigationTitle("Stats")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 22, weight: .heavy, design: .rounded)).monospacedDigit()
            Text(label).font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
