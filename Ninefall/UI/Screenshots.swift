#if DEBUG
import Foundation

/// Still scenes for App Store screenshots. Launch with `-screenshot <1-4>`;
/// Tools/screenshots.sh does this on the simulator and frames the results.
enum Screenshots {
    static var scene: Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screenshot"), i + 1 < args.count else { return nil }
        return Int(args[i + 1])
    }

    /// Scene 4 is the tutorial's last page; the others are staged boards.
    static let tutorialScene = 4
    /// In-app purchase review screenshots: the Plus page and the "Keep going?" offer.
    static let plusScene = 5
    static let continueScene = 6

    /// Ends a Classic game by topping out, which brings up the continue offer.
    static func topOut(_ game: Game) {
        game.setMode(.classic)
        var g = board(holes: [(2, 0), (5, 1), (0, 2), (6, 2), (3, 3)], rows: 4)
        for y in 4..<Rules.playRows { g[y][4] = [3, 8, 1, 5, 2][y - 4] }
        game.loadForTesting(grid: g, current: Piece(blocks: [Block(dx: 0, dy: 0, digit: 7)], x: 4, y: 10))
        game.hardDrop()
    }

    // Rows of a solved sudoku (bottom row first); 0 marks a hole.
    private static let solution: [[Int]] = [
        [5, 3, 4, 6, 7, 8, 9, 1, 2],
        [6, 7, 2, 1, 9, 5, 3, 4, 8],
        [1, 9, 8, 3, 4, 2, 5, 6, 7],
        [8, 5, 9, 7, 6, 1, 4, 2, 3],
        [4, 2, 6, 8, 5, 3, 7, 9, 1],
        [7, 1, 3, 9, 2, 4, 8, 5, 6],
    ]

    private static func board(holes: [(Int, Int)], rows: Int) -> [[Int]] {
        var g = Rules.emptyGrid()
        for y in 0..<rows { g[y] = solution[y] }
        for (x, y) in holes { g[y][x] = 0 }
        return g
    }

    private static func piece(_ cells: [(Int, Int, Int)], x: Int, y: Int) -> Piece {
        Piece(blocks: cells.map { Block(dx: $0.0, dy: $0.1, digit: $0.2) }, x: x, y: y)
    }

    static func stage(_ scene: Int, _ game: Game) {
        switch scene {
        case 1:   // mid-game: a domino about to fill two holes cleanly
            game.setMode(.classic)
            let g = board(holes: [(2, 0), (5, 1), (0, 2), (6, 2), (0, 3), (3, 3), (8, 3),
                                  (2, 4), (3, 4), (5, 4), (7, 4), (8, 4)], rows: 5)
            game.stageForScreenshot(grid: g, current: piece([(0, 0, 6), (1, 0, 8)], x: 2, y: 7),
                                    next: piece([(-1, 0, 3), (0, 0, 5), (0, 1, 1)], x: 0, y: 0),
                                    held: piece([(0, 0, 9)], x: 0, y: 0),
                                    score: 4_860, level: 3, sudokus: 2, banner: nil)
        case 2:   // a Sudoku: the 2 completes the bottom row with 1–9
            game.setMode(.classic)
            var g = board(holes: [(4, 3), (1, 3), (6, 2)], rows: 4)
            for y in 0..<4 { g[y][8] = 0 }
            game.stageForScreenshot(grid: g, current: piece([(0, 0, 2)], x: 8, y: 6),
                                    next: piece([(0, 0, 7), (1, 0, 3)], x: 0, y: 0),
                                    held: nil,
                                    score: 12_340, level: 5, sudokus: 6, banner: "SUDOKU!  COMBO 2  +2,250")
        case 3:   // Daily: the landing preview flags a repeated 7 in red
            game.startDaily(date: nil)
            let g = board(holes: [(2, 0), (5, 1), (0, 2), (6, 2), (5, 3), (6, 3), (7, 3), (8, 3)], rows: 4)
            game.stageForScreenshot(grid: g, current: piece([(0, 0, 7), (1, 0, 2)], x: 6, y: 7),
                                    next: piece([(0, 0, 1), (1, 0, 6), (1, 1, 2)], x: 0, y: 0),
                                    held: piece([(0, 0, 3), (0, 1, 8)], x: 0, y: 0),
                                    score: 7_215, level: 4, sudokus: 3, banner: nil)
        default:
            break
        }
    }
}
#endif
