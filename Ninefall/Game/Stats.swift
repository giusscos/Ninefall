import Foundation
import Observation

/// Lifetime statistics and the Daily streak, saved as JSON in UserDefaults.
struct StatsData: Codable, Equatable {
    struct ModeStats: Codable, Equatable {
        var games = 0
        var best = 0
        var totalScore = 0
        var average: Int { games == 0 ? 0 : totalScore / games }
    }

    var modes: [String: ModeStats] = [:]
    var regions = 0
    var sudokus = 0
    var bestCombo = 0
    /// Days since 1970 (UTC) of the last finished Daily.
    var lastDailyDay: Int?
    var dailyStreak = 0
    var bestDailyStreak = 0

    var games: Int { modes.values.reduce(0) { $0 + $1.games } }

    /// Counts one finished game. Returns true if it was a new best for that mode.
    @discardableResult
    mutating func record(mode: GameMode, score: Int, regions r: Int, sudokus s: Int, maxCombo: Int, day: Int) -> Bool {
        var m = modes[mode.rawValue] ?? ModeStats()
        let isBest = score > m.best
        m.games += 1
        m.totalScore += score
        m.best = max(m.best, score)
        modes[mode.rawValue] = m
        regions += r
        sudokus += s
        bestCombo = max(bestCombo, maxCombo)
        if mode == .daily { recordDaily(day: day) }
        return isBest
    }

    /// Streak = consecutive UTC days with at least one finished Daily.
    mutating func recordDaily(day: Int) {
        switch lastDailyDay {
        case day?: break                        // already counted today
        case (day - 1)?: dailyStreak += 1
        default: dailyStreak = 1
        }
        lastDailyDay = day
        bestDailyStreak = max(bestDailyStreak, dailyStreak)
    }

    /// The streak as it stands today: it's broken if yesterday was missed.
    func currentStreak(today: Int) -> Int {
        guard let last = lastDailyDay, last >= today - 1 else { return 0 }
        return dailyStreak
    }

    func playedDaily(today: Int) -> Bool { lastDailyDay == today }

    static func dayNumber(_ date: Date) -> Int {
        Int(floor(date.timeIntervalSince1970 / 86_400))
    }
}

@Observable
final class Stats {
    private(set) var data: StatsData
    @ObservationIgnored private let defaults: UserDefaults
    private static let key = "stats.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let raw = defaults.data(forKey: Self.key), let d = try? JSONDecoder().decode(StatsData.self, from: raw) {
            data = d
        } else {
            data = StatsData()
        }
    }

    @discardableResult
    func record(_ game: Game, at date: Date = Date()) -> Bool {
        let best = data.record(mode: game.mode, score: game.score, regions: game.regionsCleared,
                               sudokus: game.sudokus, maxCombo: game.maxCombo, day: StatsData.dayNumber(date))
        if let raw = try? JSONEncoder().encode(data) { defaults.set(raw, forKey: Self.key) }
        return best
    }

    var todayStreak: Int { data.currentStreak(today: StatsData.dayNumber(Date())) }
}
