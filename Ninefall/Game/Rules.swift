import Foundation

/// Pure board rules, with no UIKit or timing, so they can be unit-tested.
/// `grid[y][x]`, y = 0 is the bottom row, 0 means empty.
enum Rules {
    static let cols = 9
    static let playRows = 9
    static let rows = 11   // play area + 2 danger rows

    static func emptyGrid() -> [[Int]] {
        Array(repeating: Array(repeating: 0, count: cols), count: rows)
    }

    // MARK: Regions

    static let regions: [Region] = {
        var r: [Region] = []
        for y in 0..<9 { r.append(Region(kind: .row, index: y, cells: (0..<9).map { Pt(x: $0, y: y) })) }
        for x in 0..<9 { r.append(Region(kind: .column, index: x, cells: (0..<9).map { Pt(x: x, y: $0) })) }
        for b in 0..<9 {
            let bx = (b % 3) * 3, by = (b / 3) * 3
            var cells: [Pt] = []
            for dy in 0..<3 { for dx in 0..<3 { cells.append(Pt(x: bx + dx, y: by + dy)) } }
            r.append(Region(kind: .box, index: b, cells: cells))
        }
        return r
    }()

    // MARK: Placement

    static func fits(_ p: Piece, in grid: [[Int]]) -> Bool {
        for c in p.cells {
            if c.x < 0 || c.x >= cols || c.y < 0 { return false }
            if c.y < rows && grid[c.y][c.x] != 0 { return false }
        }
        return true
    }

    /// Drops the piece straight down until it rests.
    static func landed(_ p: Piece, in grid: [[Int]]) -> Piece {
        var p = p
        while true {
            var q = p; q.y -= 1
            if fits(q, in: grid) { p = q } else { return p }
        }
    }

    /// True if `d` already appears in the row, column or box of (x, y), ignoring (x, y) itself.
    static func digitConflicts(_ d: Int, x: Int, y: Int, in grid: [[Int]]) -> Bool {
        guard y >= 0 && y < playRows else { return false }
        for i in 0..<9 {
            if i != x && grid[y][i] == d { return true }
            if i != y && grid[i][x] == d { return true }
        }
        let bx = (x / 3) * 3, by = (y / 3) * 3
        for yy in by..<(by + 3) {
            for xx in bx..<(bx + 3) where !(xx == x && yy == y) && grid[yy][xx] == d { return true }
        }
        return false
    }

    static func conflicts(in grid: [[Int]]) -> Set<Pt> {
        var out = Set<Pt>()
        for y in 0..<playRows {
            for x in 0..<cols {
                let d = grid[y][x]
                if d != 0 && digitConflicts(d, x: x, y: y, in: grid) { out.insert(Pt(x: x, y: y)) }
            }
        }
        return out
    }

    /// A clean landing: some rotation, digit order and column where the piece rests fully inside
    /// the play area and none of its digits repeats in its row, column or box.
    static func hasCleanLanding(_ piece: Piece, in grid: [[Int]]) -> Bool {
        var shape = piece
        for _ in 0..<4 {
            var digits = shape
            for _ in 0..<max(1, shape.blocks.count) {
                for x in -2..<(cols + 2) {
                    var start = digits
                    start.x = x
                    let minDy = start.blocks.map(\.dy).min() ?? 0
                    start.y = playRows - minDy
                    guard fits(start, in: grid) else { continue }
                    let rest = landed(start, in: grid)
                    if isClean(rest, in: grid) { return true }
                }
                digits = digits.digitsCycled()
            }
            shape = shape.rotatedCW()
        }
        return false
    }

    static func isClean(_ p: Piece, in grid: [[Int]]) -> Bool {
        for c in p.cells {
            if c.y >= playRows { return false }
            if digitConflicts(c.digit, x: c.x, y: c.y, in: grid) { return false }
        }
        return true
    }

    // MARK: Clearing

    struct ClearResult: Equatable {
        var cleared: Set<Pt> = []
        var sudokuCells: Set<Pt> = []
        var rows: [Int] = []
        var regions = 0
        var sudokus = 0
    }

    static func findClears(in grid: [[Int]], sudokuOnly: Bool) -> ClearResult {
        var r = ClearResult()
        for region in regions {
            let digits = region.cells.map { grid[$0.y][$0.x] }
            guard !digits.contains(0) else { continue }
            let sudoku = Set(digits).count == 9
            if sudokuOnly && !sudoku { continue }
            r.regions += 1
            if sudoku { r.sudokus += 1; r.sudokuCells.formUnion(region.cells) }
            r.cleared.formUnion(region.cells)
            if region.kind == .row { r.rows.append(region.index) }
        }
        return r
    }

    /// Empties cleared cells, then collapses cleared rows (columns and boxes leave holes).
    static func apply(_ result: ClearResult, to grid: inout [[Int]]) {
        for pt in result.cleared { grid[pt.y][pt.x] = 0 }
        for r in result.rows.sorted(by: >) {
            grid.remove(at: r)
            grid.append(Array(repeating: 0, count: cols))
        }
    }

    // MARK: Scoring

    static func points(regions: Int, sudokus: Int, combo: Int, level: Int) -> Int {
        guard regions > 0 else { return 0 }
        let base = (regions - sudokus) * 90 + sudokus * 450
        return base * regions * level + max(0, combo - 1) * 50 * level
    }

    static func level(forRegionsCleared n: Int) -> Int { 1 + n / 8 }

    static func gravityInterval(level: Int) -> Double { max(0.2, 1.3 - Double(level - 1) * 0.1) }
}
