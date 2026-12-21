import Foundation
import Observation

enum GameMode: String, CaseIterable, Identifiable {
    case classic = "Classic"
    case zen = "Zen"
    case expert = "Expert"
    case daily = "Daily"
    var id: Self { self }

    var hasGravity: Bool { self != .zen }
    var sudokuOnly: Bool { self == .expert }
    /// Daily games use one fixed piece sequence per date, so the board doesn't steer digits.
    var isSeeded: Bool { self == .daily }

    var blurb: String {
        switch self {
        case .classic: String(localized: "Pieces fall on a timer that speeds up. Any full region clears; 1–9 scores 5×.")
        case .zen: String(localized: "No timer: line up each piece, then drop it yourself.")
        case .expert: String(localized: "Pieces fall on a timer. Only regions holding 1–9 exactly once clear.")
        case .daily: String(localized: "Classic rules with today's piece sequence: the same for every player, new each day.")
        }
    }
}

struct Pt: Hashable { var x: Int; var y: Int }

struct Region {
    enum Kind { case row, column, box }
    let kind: Kind
    let index: Int
    let cells: [Pt]
}

struct ClearEffect { var x: Int; var y: Int; var digit: Int; var perfect: Bool; var age: Float }

struct Particle {
    var pos: SIMD2<Float>   // board units, y up
    var vel: SIMD2<Float>
    var digit: Int
    var life: Float
    var maxLife: Float
    var size: Float
}

/// Things the game tells the outside world about, for sound and haptics.
enum GameEvent: Equatable {
    case move, rotate, cycle, hold, softDrop
    case lock
    case clear(regions: Int, sudokus: Int, combo: Int)
    case levelUp(Int)
    case gameOver
    case continued
}

/// Game state and timing. Board rules live in `Rules`; see DESIGN.md.
@Observable
final class Game {
    static let cols = Rules.cols
    static let playRows = Rules.playRows
    static let rows = Rules.rows
    static let effectDuration: Float = 0.45
    static let lockDelay = 0.5
    static let maxLockResets = 15

    struct Banner: Equatable { let id: Int; let text: String; let perfect: Bool }

    // MARK: Observed by SwiftUI
    private(set) var score = 0
    private(set) var level = 1
    private(set) var regionsCleared = 0
    private(set) var sudokus = 0
    private(set) var next: [Piece] = []
    private(set) var held: Piece?
    private(set) var isGameOver = false
    private(set) var banner: Banner?
    private(set) var bestScore = 0
    private(set) var mode: GameMode = .classic
    private(set) var dailyDate = Date()
    private(set) var maxCombo = 0
    /// Continues used this game (at most one).
    private(set) var continuesUsed = 0
    var isPaused = false
    var showConflicts: Bool {
        didSet { defaults.set(showConflicts, forKey: "showConflicts") }
    }

    // MARK: Engine state (read every frame by the renderer, not observed)
    @ObservationIgnored private(set) var grid: [[Int]] = Rules.emptyGrid()
    @ObservationIgnored private(set) var current: Piece?
    @ObservationIgnored private(set) var effects: [ClearEffect] = []
    @ObservationIgnored private(set) var particles: [Particle] = []
    @ObservationIgnored private(set) var conflicts: Set<Pt> = []
    @ObservationIgnored private(set) var lockProgress: Double = 0
    @ObservationIgnored private var fallTimer: Double = 0
    @ObservationIgnored private var lockTimer: Double?
    @ObservationIgnored private var lockResets = 0
    @ObservationIgnored private var canHold = true
    @ObservationIgnored private var combo = 0
    @ObservationIgnored private var bannerCounter = 0
    @ObservationIgnored private var rng = SplitMix64(seed: UInt64.random(in: .min ... .max))
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored var onEvent: ((GameEvent) -> Void)?

    /// - Parameters:
    ///   - mode: nil restores the last mode played.
    ///   - date: pins the day a Daily game uses (tests); nil means today.
    init(mode: GameMode? = nil, date: Date? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.mode = mode ?? defaults.string(forKey: "mode").flatMap(GameMode.init(rawValue:)) ?? .classic
        self.showConflicts = defaults.object(forKey: "showConflicts") as? Bool ?? true
        self.fixedDate = date
        reset()
    }

    /// UTC calendar, so every player worldwide shares the same Daily, and it lines up with
    /// Game Center's daily leaderboard.
    static let utcCalendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    /// Same number for everyone on a UTC day, e.g. 20261220.
    static func dailySeed(for date: Date) -> UInt64 {
        let c = utcCalendar.dateComponents([.year, .month, .day], from: date)
        return UInt64(c.year! * 10_000 + c.month! * 100 + c.day!)
    }

    var gravityInterval: Double { Rules.gravityInterval(level: level) }

    // MARK: Lifecycle

    func setMode(_ m: GameMode) {
        guard m != mode else { return }
        mode = m
        fixedDate = nil
        defaults.set(m.rawValue, forKey: "mode")
        reset()
    }

    func reset() {
        grid = Rules.emptyGrid()
        score = 0; level = 1; regionsCleared = 0; sudokus = 0; combo = 0; maxCombo = 0; continuesUsed = 0
        held = nil; isGameOver = false; banner = nil
        effects = []; particles = []; conflicts = []
        if mode.isSeeded {
            dailyDate = fixedDate ?? Date()
            rng = SplitMix64(seed: Self.dailySeed(for: dailyDate))
        } else {
            rng = SplitMix64(seed: UInt64.random(in: .min ... .max))
        }
        bestScore = defaults.integer(forKey: bestKey)
        next = [makePiece(), makePiece()]
        spawn()
    }

    func update(_ dt: Double) {
        let fdt = Float(dt)
        for i in effects.indices { effects[i].age += fdt }
        effects.removeAll { $0.age > Self.effectDuration }
        for i in particles.indices {
            particles[i].vel.y -= 22 * fdt
            particles[i].pos += particles[i].vel * fdt
            particles[i].life -= fdt
        }
        particles.removeAll { $0.life <= 0 }

        guard !isGameOver, !isPaused, !isFrozen, current != nil else { return }
        guard mode.hasGravity else { lockProgress = 0; return }

        if let t = lockTimer {
            if canMove(dx: 0, dy: -1) {
                lockTimer = nil
            } else {
                let nt = t + dt
                lockTimer = nt
                lockProgress = nt / Self.lockDelay
                if nt >= Self.lockDelay { lock() }
                return
            }
        }
        lockProgress = 0
        fallTimer += dt
        if fallTimer >= gravityInterval {
            fallTimer = 0
            if !step(dy: -1) { lockTimer = 0 }
        }
    }

    // MARK: Player actions

    func move(_ dx: Int) {
        guard isActive else { return }
        if step(dx: dx) { touchedLock(); onEvent?(.move) }
    }

    func rotate() {
        guard isActive, let cur = current else { return }
        let r = cur.rotatedCW()
        for (kx, ky) in [(0, 0), (-1, 0), (1, 0), (-2, 0), (2, 0), (0, 1)] {
            var q = r
            q.x += kx; q.y += ky
            if Rules.fits(q, in: grid) { current = q; touchedLock(); onEvent?(.rotate); return }
        }
    }

    func cycleDigits() {
        guard isActive, let cur = current else { return }
        current = cur.digitsCycled()
        touchedLock()
        onEvent?(.cycle)
    }

    @discardableResult
    func softDrop() -> Bool {
        guard isActive else { return false }
        if step(dy: -1) { fallTimer = 0; score += 1; onEvent?(.softDrop); return true }
        if mode.hasGravity, lockTimer == nil { lockTimer = 0 }
        return false
    }

    func hardDrop() {
        guard isActive else { return }
        var dropped = 0
        while step(dy: -1) { dropped += 1 }
        score += dropped * 2
        lock()
    }

    func hold() {
        guard isActive, canHold, let cur = current else { return }
        let stored = Piece(blocks: cur.blocks, x: 0, y: 0)
        onEvent?(.hold)
        if let h = held {
            held = stored
            let p = positionedForSpawn(h)
            guard Rules.fits(p, in: grid) else { gameOver(); return }
            current = p
            fallTimer = 0; lockTimer = nil; lockResets = 0
        } else {
            held = stored
            spawn()
        }
        canHold = false
    }

    /// Plays the Daily of a given day (the archive); nil means today.
    func startDaily(date: Date?) {
        if mode != .daily {
            mode = .daily
            defaults.set(GameMode.daily.rawValue, forKey: "mode")
        }
        fixedDate = date
        reset()
    }

    /// A Daily from an earlier day: it doesn't count for the streak or the leaderboard.
    var isArchiveDaily: Bool {
        mode == .daily && Self.dailySeed(for: dailyDate) != Self.dailySeed(for: Date())
    }

    /// One continue per game; never in Daily, so its leaderboard stays fair.
    var canContinue: Bool { isGameOver && continuesUsed == 0 && mode != .daily }

    /// Clears the top 3 rows of the board and the danger rows, then play resumes.
    func continueGame() {
        guard canContinue else { return }
        for y in (Self.playRows - 3)..<Self.rows {
            for x in 0..<Self.cols where grid[y][x] != 0 {
                if y < Self.playRows {
                    effects.append(ClearEffect(x: x, y: y, digit: grid[y][x], perfect: false, age: 0))
                }
                grid[y][x] = 0
            }
        }
        conflicts = Rules.conflicts(in: grid)
        continuesUsed += 1
        isGameOver = false
        isPaused = false
        combo = 0
        onEvent?(.continued)
        spawn()
    }

    func clearBanner(id: Int) {
        if banner?.id == id { banner = nil }
    }

    // MARK: Queries for rendering

    func ghost() -> Piece? {
        current.map { Rules.landed($0, in: grid) }
    }

    /// Indices of blocks in `piece` whose digit already appears in the same row, column or box.
    func conflictingBlocks(of piece: Piece) -> Set<Int> {
        var out = Set<Int>()
        for (i, c) in piece.cells.enumerated() where Rules.digitConflicts(c.digit, x: c.x, y: c.y, in: grid) {
            out.insert(i)
        }
        return out
    }

    // MARK: Test hooks

    /// Stops gravity without showing the pause screen (App Store screenshots).
    @ObservationIgnored var isFrozen = false

    #if DEBUG
    /// Sets up a still scene for App Store screenshots.
    func stageForScreenshot(grid: [[Int]], current: Piece?, next: Piece, held: Piece?,
                            score: Int, level: Int, sudokus: Int, banner: String?) {
        loadForTesting(grid: grid, current: current)
        self.next = [next, next]
        self.held = held
        self.score = score
        self.level = level
        self.sudokus = sudokus
        self.regionsCleared = (level - 1) * 8
        if let banner { bannerCounter += 1; self.banner = Banner(id: bannerCounter, text: banner, perfect: true) }
        isFrozen = true
    }
    #endif

    /// Replaces the board and active piece; for unit tests.
    func loadForTesting(grid: [[Int]], current: Piece?) {
        self.grid = grid
        self.current = current
        conflicts = Rules.conflicts(in: grid)
        isGameOver = false
    }

    // MARK: Internals

    @ObservationIgnored private var fixedDate: Date?

    private var bestKey: String {
        mode.isSeeded ? "bestScore.Daily.\(Self.dailySeed(for: dailyDate))" : "bestScore.\(mode.rawValue)"
    }
    private var isActive: Bool { !isGameOver && !isPaused && current != nil }

    private func makePiece() -> Piece {
        let total = Shapes.all.reduce(0) { $0 + $1.weight }
        var r = Int.random(in: 0..<total, using: &rng)
        var shape = Shapes.all[0].offsets
        for s in Shapes.all {
            if r < s.weight { shape = s.offsets; break }
            r -= s.weight
        }
        return Piece(blocks: shape.map { Block(dx: $0.0, dy: $0.1, digit: 0) }, x: 0, y: 0).withDigits(rolledDigits(count: shape.count))
    }

    private func rolledDigits(count: Int) -> [Int] {
        var w = digitWeights()
        return (0..<count).map { _ in pickDigit(&w) }
    }

    /// Digits missing from nearly-full rows are more likely, so Sudokus are reachable.
    private func digitWeights() -> [Double] {
        var w = [Double](repeating: 1, count: 10)
        w[0] = 0
        guard !mode.isSeeded else { return w }
        for y in 0..<Self.playRows {
            let row = grid[y]
            let filled = row.filter { $0 != 0 }.count
            guard filled >= 4 && filled < 9 else { continue }
            let present = Set(row)
            for d in 1...9 where !present.contains(d) { w[d] += Double(filled) * 0.4 }
        }
        return w
    }

    /// Picks a digit by weight and removes it, so a piece never repeats a digit.
    private func pickDigit(_ w: inout [Double]) -> Int {
        let total = w.reduce(0, +)
        var r = Double.random(in: 0..<max(total, 0.0001), using: &rng)
        for d in 1...9 where w[d] > 0 {
            if r < w[d] { w[d] = 0; return d }
            r -= w[d]
        }
        let d = (1...9).last { w[$0] > 0 } ?? 1
        w[d] = 0
        return d
    }

    /// Placeable guarantee (DESIGN.md §2): re-roll digits until the piece has a clean landing,
    /// then fall back to a single square.
    private func ensurePlaceable(_ piece: Piece) -> Piece {
        if mode.isSeeded || Rules.hasCleanLanding(piece, in: grid) { return piece }
        for _ in 0..<24 {
            let p = piece.withDigits(rolledDigits(count: piece.blocks.count))
            if Rules.hasCleanLanding(p, in: grid) { return p }
        }
        for d in (1...9).shuffled(using: &rng) {
            let mono = Piece(blocks: [Block(dx: 0, dy: 0, digit: d)], x: 0, y: 0)
            if Rules.hasCleanLanding(mono, in: grid) { return mono }
        }
        return piece   // board is too full for anything clean; let the player decide
    }

    private func positionedForSpawn(_ p: Piece) -> Piece {
        var q = p
        let minDy = p.blocks.map(\.dy).min() ?? 0
        q.x = 4
        q.y = Self.playRows - minDy
        return q
    }

    private func spawn() {
        let piece = positionedForSpawn(ensurePlaceable(next.removeFirst()))
        next.append(makePiece())
        fallTimer = 0; lockTimer = nil; lockResets = 0; canHold = true
        if Rules.fits(piece, in: grid) { current = piece } else { current = nil; gameOver() }
    }

    private func canMove(dx: Int, dy: Int) -> Bool {
        guard var p = current else { return false }
        p.x += dx; p.y += dy
        return Rules.fits(p, in: grid)
    }

    @discardableResult
    private func step(dx: Int = 0, dy: Int = 0) -> Bool {
        guard var p = current else { return false }
        p.x += dx; p.y += dy
        guard Rules.fits(p, in: grid) else { return false }
        current = p
        return true
    }

    private func touchedLock() {
        if lockTimer != nil, lockResets < Self.maxLockResets {
            lockTimer = 0
            lockResets += 1
        }
    }

    private func lock() {
        guard let p = current else { return }
        for c in p.cells where c.y < Self.rows { grid[c.y][c.x] = c.digit }
        current = nil; lockTimer = nil; lockProgress = 0
        onEvent?(.lock)
        resolveClears()
        conflicts = Rules.conflicts(in: grid)
        // Anything left in the danger rows after clearing means the stack topped out.
        for y in Self.playRows..<Self.rows where grid[y].contains(where: { $0 != 0 }) {
            gameOver(); return
        }
        spawn()
    }

    private func resolveClears() {
        let result = Rules.findClears(in: grid, sudokuOnly: mode.sudokuOnly)
        guard result.regions > 0 else { combo = 0; return }
        combo += 1
        maxCombo = max(maxCombo, combo)

        for pt in result.cleared {
            let d = grid[pt.y][pt.x]
            let perfect = result.sudokuCells.contains(pt)
            effects.append(ClearEffect(x: pt.x, y: pt.y, digit: d, perfect: perfect, age: 0))
            for _ in 0..<(perfect ? 6 : 3) {
                let a = Float.random(in: 0..<(2 * .pi))
                let s = Float.random(in: 2...7)
                particles.append(Particle(
                    pos: SIMD2(Float(pt.x) + 0.5, Float(pt.y) + 0.5),
                    vel: SIMD2(cos(a) * s, sin(a) * s + 4),
                    digit: d, life: 0.7, maxLife: 0.7,
                    size: Float.random(in: 0.12...0.28)))
            }
        }
        Rules.apply(result, to: &grid)

        let gained = Rules.points(regions: result.regions, sudokus: result.sudokus, combo: combo, level: level)
        score += gained
        regionsCleared += result.regions
        sudokus += result.sudokus
        let oldLevel = level
        level = Rules.level(forRegionsCleared: regionsCleared)

        var parts: [String] = []
        if result.sudokus > 0 { parts.append(result.sudokus > 1 ? "SUDOKU ×\(result.sudokus)" : "SUDOKU!") }
        else if result.regions > 1 { parts.append(String(localized: "\(result.regions)× CLEAR")) }
        if combo > 1 { parts.append(String(localized: "COMBO \(combo)")) }
        parts.append("+\(gained.formatted())")
        bannerCounter += 1
        banner = Banner(id: bannerCounter, text: parts.joined(separator: "  "), perfect: result.sudokus > 0)
        onEvent?(.clear(regions: result.regions, sudokus: result.sudokus, combo: combo))
        if level > oldLevel { onEvent?(.levelUp(level)) }
    }

    private func gameOver() {
        isGameOver = true
        current = nil
        onEvent?(.gameOver)
        if score > bestScore {
            bestScore = score
            defaults.set(score, forKey: bestKey)
        }
    }
}

/// Small, fast, seedable PRNG so a Daily game deals the same pieces on every device.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
