import Foundation
import Testing
@testable import Ninefall

/// Builds a grid from 9 strings, top play row first. "." is empty.
private func board(_ lines: [String]) -> [[Int]] {
    precondition(lines.count == 9)
    var g = Rules.emptyGrid()
    for (i, line) in lines.enumerated() {
        let y = 8 - i
        for (x, ch) in line.enumerated() where ch != "." {
            g[y][x] = Int(String(ch))!
        }
    }
    return g
}

private let empty = String(repeating: ".", count: 9)

private func mono(_ d: Int, x: Int, y: Int) -> Piece {
    Piece(blocks: [Block(dx: 0, dy: 0, digit: d)], x: x, y: y)
}

struct ClearTests {
    @Test func sudokuRowClearsAndCollapses() {
        var g = board([empty, empty, empty, empty, empty, empty, empty,
                       "5........",
                       "123456789"])
        let r = Rules.findClears(in: g, sudokuOnly: false)
        #expect(r.regions == 1)
        #expect(r.sudokus == 1)
        #expect(r.rows == [0])
        Rules.apply(r, to: &g)
        #expect(g[0][0] == 5)          // the 5 above fell into row 0
        #expect(g[1].allSatisfy { $0 == 0 })
    }

    @Test func fullRowWithRepeatClearsOnlyInAnyFullMode() {
        let g = board([empty, empty, empty, empty, empty, empty, empty, empty,
                       "123456788"])
        let any = Rules.findClears(in: g, sudokuOnly: false)
        #expect(any.regions == 1)
        #expect(any.sudokus == 0)
        let strict = Rules.findClears(in: g, sudokuOnly: true)
        #expect(strict.regions == 0)
        #expect(strict.cleared.isEmpty)
    }

    @Test func crossingRowAndColumnShareACell() {
        // Column 0 is 1–9 top to bottom and row 0 is 9,1,2,…,8: they share (0,0).
        let g = board(["1........", "2........", "3........", "4........", "5........",
                       "6........", "7........", "8........", "912345678"])
        let r = Rules.findClears(in: g, sudokuOnly: false)
        #expect(r.regions == 2)
        #expect(r.sudokus == 2)
        #expect(r.cleared.count == 17)  // 9 + 9 − 1 shared
    }

    @Test func boxClearLeavesHoles() {
        var g = board([empty, empty, empty, empty, empty,
                       "7........",
                       "123......",
                       "456......",
                       "789......"])
        let r = Rules.findClears(in: g, sudokuOnly: false)
        #expect(r.regions == 1)
        #expect(r.rows.isEmpty)
        Rules.apply(r, to: &g)
        #expect(g[3][0] == 7)          // the block above the box stays put
        #expect(g[0][0] == 0 && g[2][2] == 0)
    }
}

struct ConflictTests {
    @Test func detectsRowColumnAndBoxRepeats() {
        let g = board([empty, empty, empty, empty, empty, empty,
                       "........4",
                       ".........",
                       "5........"])
        #expect(Rules.digitConflicts(5, x: 8, y: 0, in: g))   // same row
        #expect(Rules.digitConflicts(5, x: 0, y: 5, in: g))   // same column
        #expect(Rules.digitConflicts(5, x: 2, y: 2, in: g))   // same box
        #expect(Rules.digitConflicts(4, x: 6, y: 1, in: g))   // box of the 4
        #expect(!Rules.digitConflicts(5, x: 4, y: 4, in: g))
        #expect(Rules.conflicts(in: g).isEmpty)
    }

    @Test func conflictsListsBothRepeats() {
        let g = board([empty, empty, empty, empty, empty, empty, empty, empty, "3.......3"])
        #expect(Rules.conflicts(in: g) == [Pt(x: 0, y: 0), Pt(x: 8, y: 0)])
    }
}

struct PlacementTests {
    @Test func emptyBoardAlwaysHasACleanLanding() {
        let piece = Piece(blocks: [Block(dx: 0, dy: 0, digit: 1), Block(dx: 1, dy: 0, digit: 2)], x: 0, y: 0)
        #expect(Rules.hasCleanLanding(piece, in: Rules.emptyGrid()))
    }

    @Test func fullBoardHasNoCleanLanding() {
        var g = Rules.emptyGrid()
        for y in 0..<Rules.playRows { for x in 0..<Rules.cols { g[y][x] = ((x + y) % 9) + 1 } }
        #expect(!Rules.hasCleanLanding(mono(1, x: 0, y: 0), in: g))
    }

    @Test func landingChecksTheDigitAgainstTheBoard() {
        let g = board([empty, empty, empty, empty, empty, empty, empty, empty, "712345689"])
        // Dropped in column 0, a 7 lands on the 7 and repeats in its column.
        #expect(!Rules.isClean(Rules.landed(mono(7, x: 0, y: 9), in: g), in: g))
        // Column 4 (row 1) has no 7 in its column or box, so a clean landing exists.
        #expect(Rules.isClean(Rules.landed(mono(7, x: 4, y: 9), in: g), in: g))
        #expect(Rules.hasCleanLanding(mono(7, x: 0, y: 0), in: g))
    }
}

struct ScoringTests {
    @Test func designDocExample() {
        // Level 2: one Sudoku row + one plain box = (450 + 90) × 2 regions × 2.
        #expect(Rules.points(regions: 2, sudokus: 1, combo: 1, level: 2) == 2160)
    }

    @Test func comboBonus() {
        #expect(Rules.points(regions: 1, sudokus: 0, combo: 3, level: 1) == 90 + 100)
        #expect(Rules.points(regions: 0, sudokus: 0, combo: 3, level: 1) == 0)
    }

    @Test func levelsAndGravity() {
        #expect(Rules.level(forRegionsCleared: 0) == 1)
        #expect(Rules.level(forRegionsCleared: 8) == 2)
        #expect(Rules.gravityInterval(level: 1) == 1.3)
        #expect(Rules.gravityInterval(level: 50) == 0.2)
    }
}

struct GameTests {
    @Test func hardDropCompletesASudokuRow() {
        let game = Game(mode: .zen)
        let g = board([empty, empty, empty, empty, empty, empty, empty, empty, "12345678."])
        game.loadForTesting(grid: g, current: mono(9, x: 8, y: 9))
        let before = game.score
        game.hardDrop()
        #expect(game.sudokus == 1)
        #expect(game.regionsCleared == 1)
        #expect(game.score == before + 9 * 2 + 450)   // 9 rows dropped × 2 + one Sudoku at level 1
        #expect(game.grid[0].allSatisfy { $0 == 0 })
        #expect(!game.isGameOver)
    }

    @Test func expertModeKeepsARowWithARepeat() {
        let game = Game(mode: .expert)
        let g = board([empty, empty, empty, empty, empty, empty, empty, empty, "12345678."])
        game.loadForTesting(grid: g, current: mono(8, x: 8, y: 9))
        game.hardDrop()
        #expect(game.regionsCleared == 0)
        #expect(game.grid[0][8] == 8)
    }

    @Test func lockingInDangerRowsEndsTheGame() {
        // Expert mode, so the full column of 1s does not clear.
        let game = Game(mode: .expert)
        var g = Rules.emptyGrid()
        for y in 0..<Rules.playRows { g[y][4] = 1 }
        game.loadForTesting(grid: g, current: mono(1, x: 4, y: 10))
        game.hardDrop()
        #expect(game.isGameOver)
    }
}

struct Phase2Tests {
    private func freshDefaults() -> UserDefaults {
        let name = "ninefall.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    private func dealt(_ g: Game) -> [[Block]] {
        [g.current?.blocks ?? []] + g.next.map(\.blocks)
    }

    @Test func dailySeedIsTheCalendarDate() {
        // Seeds follow the UTC date: 23:30 UTC on Dec 20 is still the 20th everywhere.
        let date = Game.utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 23, minute: 30))!
        #expect(Game.dailySeed(for: date) == 20261220)
    }

    @Test func dailyDealsTheSamePiecesForTheSameDay() {
        let day = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 9))!
        let other = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 9))!
        let a = Game(mode: .daily, date: day, defaults: freshDefaults())
        let b = Game(mode: .daily, date: day, defaults: freshDefaults())
        let c = Game(mode: .daily, date: other, defaults: freshDefaults())
        #expect(dealt(a) == dealt(b))
        #expect(dealt(a) != dealt(c))
        // A restart deals the day's sequence again.
        a.hardDrop()
        a.reset()
        #expect(dealt(a) == dealt(b))
    }

    @Test func modeAndSettingsAreRemembered() {
        let d = freshDefaults()
        let g = Game(mode: .classic, defaults: d)
        g.setMode(.zen)
        g.showConflicts = false
        let restored = Game(defaults: d)
        #expect(restored.mode == .zen)
        #expect(restored.showConflicts == false)
    }

    @Test func eventsFireForLockAndClear() {
        let g = Game(mode: .zen, defaults: freshDefaults())
        var events: [GameEvent] = []
        g.onEvent = { events.append($0) }
        var grid = Rules.emptyGrid()
        for x in 0..<8 { grid[0][x] = x + 1 }
        g.loadForTesting(grid: grid, current: Piece(blocks: [Block(dx: 0, dy: 0, digit: 9)], x: 8, y: 9))
        g.hardDrop()
        #expect(events.contains(.lock))
        #expect(events.contains(.clear(regions: 1, sudokus: 1, combo: 1)))
    }
}

struct Phase3Tests {
    @Test func streakCountsConsecutiveDays() {
        var s = StatsData()
        s.recordDaily(day: 100)
        #expect(s.dailyStreak == 1)
        s.recordDaily(day: 100)            // second game the same day
        #expect(s.dailyStreak == 1)
        s.recordDaily(day: 101)
        s.recordDaily(day: 102)
        #expect(s.dailyStreak == 3)
        #expect(s.currentStreak(today: 103) == 3)   // still alive until today ends
        #expect(s.currentStreak(today: 104) == 0)   // missed a day
        s.recordDaily(day: 105)
        #expect(s.dailyStreak == 1)
        #expect(s.bestDailyStreak == 3)
    }

    @Test func recordTracksBestsAndTotals() {
        var s = StatsData()
        let first = s.record(mode: .classic, score: 500, regions: 3, sudokus: 1, maxCombo: 2, day: 10)
        let second = s.record(mode: .classic, score: 300, regions: 1, sudokus: 0, maxCombo: 4, day: 10)
        #expect(first)
        #expect(!second)
        s.record(mode: .daily, score: 900, regions: 5, sudokus: 2, maxCombo: 1, day: 10)
        #expect(s.games == 3)
        #expect(s.modes["Classic"]?.best == 500)
        #expect(s.modes["Classic"]?.average == 400)
        #expect(s.regions == 9 && s.sudokus == 3 && s.bestCombo == 4)
        #expect(s.dailyStreak == 1)
    }

    @Test func statsSurviveRelaunch() {
        let name = "ninefall.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        let game = Game(mode: .zen, defaults: d)
        game.loadForTesting(grid: Rules.emptyGrid(), current: Piece(blocks: [Block(dx: 0, dy: 0, digit: 1)], x: 0, y: 9))
        Stats(defaults: d).record(game)
        #expect(Stats(defaults: d).data.games == 1)
        d.removePersistentDomain(forName: name)
    }

    @Test func shareTextIsSpoilerFree() {
        let s = GameSummary(mode: .daily, date: Game.utcCalendar.date(from: DateComponents(year: 2026, month: 12, day: 20))!,
                            score: 12_340, sudokus: 3, regions: 11, maxCombo: 2, streak: 5)
        #expect(s.tiles == "🟥🟧🟨⬛️⬛️⬛️⬛️⬛️⬛️")
        #expect(s.shareText.contains("🔥 5-day streak"))
        #expect(s.title.hasPrefix("Ninefall Daily"))
    }

    @Test func leaderboardIDsPerMode() {
        #expect(GameCenter.leaderboardID(for: .classic) == "com.giusscos.ninefall.classic")
        #expect(GameCenter.leaderboardID(for: .daily) == "com.giusscos.ninefall.daily")
    }
}

struct Phase4Tests {
    private func freshDefaults() -> UserDefaults {
        let name = "ninefall.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func walletRechargesOneEveryTwoHoursUpToThree() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var w = ContinueWallet()
        #expect(w.count == 3)
        let spent = (0..<4).map { _ in w.spend(now: t0) }
        #expect(spent == [true, true, true, false])
        #expect(w.nextRecharge() == t0.addingTimeInterval(7200))
        w.recharge(now: t0.addingTimeInterval(7199))
        #expect(w.count == 0)
        w.recharge(now: t0.addingTimeInterval(5 * 3600))     // 2 earned, half of the 3rd
        #expect(w.count == 2)
        #expect(w.nextRecharge() == t0.addingTimeInterval(6 * 3600))
        w.recharge(now: t0.addingTimeInterval(24 * 3600))
        #expect(w.count == 3)
        #expect(w.nextRecharge() == nil)
    }

    @Test func boughtContinuesGoPastTheCap() {
        let now = Date()
        var w = ContinueWallet()
        w.add(10, now: now)
        #expect(w.count == 13)
        let ok = w.spend(now: now)
        #expect(ok)
        #expect(w.count == 12)
        #expect(w.nextRecharge() == nil)       // nothing charges while above the cap
    }

    @Test func walletIsSaved() {
        let d = freshDefaults()
        let ok = Continues(defaults: d).spend()
        #expect(ok)
        #expect(Continues(defaults: d).count == 2)
    }

    private func toppedOut(_ mode: GameMode, defaults: UserDefaults) -> Game {
        let game = Game(mode: mode, defaults: defaults)
        var g = Rules.emptyGrid()
        for y in 0..<Rules.playRows { g[y][4] = 1 }     // a column of 1s: never clears
        g[0][0] = 5
        game.loadForTesting(grid: g, current: Piece(blocks: [Block(dx: 0, dy: 0, digit: 2)], x: 4, y: 10))
        game.hardDrop()
        return game
    }

    @Test func continueClearsTheTopAndResumes() {
        let game = toppedOut(.expert, defaults: freshDefaults())
        #expect(game.isGameOver)
        #expect(game.canContinue)
        game.continueGame()
        #expect(!game.isGameOver)
        #expect(game.current != nil)
        #expect(game.continuesUsed == 1)
        #expect((6..<Rules.rows).allSatisfy { game.grid[$0][4] == 0 })   // top 3 rows + danger rows cleared
        #expect(game.grid[5][4] == 1 && game.grid[0][0] == 5)            // the rest stays
    }

    @Test func onlyOneContinuePerGameAndNoneInDaily() {
        let game = toppedOut(.expert, defaults: freshDefaults())
        game.continueGame()
        var g = Rules.emptyGrid()
        for y in 0..<Rules.playRows { g[y][4] = 1 }
        game.loadForTesting(grid: g, current: Piece(blocks: [Block(dx: 0, dy: 0, digit: 2)], x: 4, y: 10))
        game.hardDrop()
        #expect(game.isGameOver)
        #expect(!game.canContinue)

        let daily = Game(mode: .daily, defaults: freshDefaults())
        daily.loadForTesting(grid: g, current: Piece(blocks: [Block(dx: 0, dy: 0, digit: 2)], x: 4, y: 10))
        daily.hardDrop()
        #expect(daily.isGameOver)
        #expect(!daily.canContinue)
    }

    @Test func archiveDailiesAreMarked() {
        let game = Game(mode: .classic, defaults: freshDefaults())
        game.startDaily(date: Date().addingTimeInterval(-3 * 86_400))
        #expect(game.mode == .daily)
        #expect(game.isArchiveDaily)
        game.startDaily(date: nil)
        #expect(!game.isArchiveDaily)
    }

    @Test func onlyMidnightIsFree() {
        #expect(Palette.Theme.allCases.filter { !$0.needsPlus } == [.midnight])
    }
}
