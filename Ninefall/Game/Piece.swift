import Foundation

/// One square of a piece, positioned relative to the piece origin. y points up.
struct Block: Hashable {
    var dx: Int
    var dy: Int
    var digit: Int
}

struct Piece {
    var blocks: [Block]
    var x: Int
    var y: Int

    var cells: [(x: Int, y: Int, digit: Int)] {
        blocks.map { (x + $0.dx, y + $0.dy, $0.digit) }
    }

    /// Clockwise rotation in a y-up coordinate system.
    func rotatedCW() -> Piece {
        var p = self
        p.blocks = blocks.map { Block(dx: $0.dy, dy: -$0.dx, digit: $0.digit) }
        return p
    }

    func withDigits(_ digits: [Int]) -> Piece {
        var p = self
        for i in p.blocks.indices where i < digits.count { p.blocks[i].digit = digits[i] }
        return p
    }

    /// Shifts digits one step through the piece's blocks, keeping the shape.
    func digitsCycled() -> Piece {
        guard blocks.count > 1 else { return self }
        var p = self
        let digits = blocks.map(\.digit)
        for i in p.blocks.indices {
            p.blocks[i].digit = digits[(i + 1) % digits.count]
        }
        return p
    }
}

/// Generic polyomino set (1–4 cells). Smaller pieces are common because
/// each one has to fit sudoku constraints, not just space.
enum Shapes {
    static let all: [(offsets: [(Int, Int)], weight: Int)] = [
        ([(0, 0)], 3),                                  // mono
        ([(0, 0), (1, 0)], 5),                          // domino
        ([(-1, 0), (0, 0), (1, 0)], 4),                 // line 3
        ([(0, 0), (1, 0), (0, 1)], 4),                  // corner 3
        ([(-1, 0), (0, 0), (1, 0), (2, 0)], 2),         // line 4
        ([(0, 0), (1, 0), (0, 1), (1, 1)], 2),          // square
        ([(-1, 0), (0, 0), (1, 0), (0, 1)], 2),         // tee
        ([(-1, 0), (0, 0), (1, 0), (1, 1)], 2),         // ell
        ([(-1, 0), (0, 0), (1, 0), (-1, 1)], 2),        // jay
        ([(-1, 0), (0, 0), (0, 1), (1, 1)], 2),         // ess
        ([(-1, 1), (0, 1), (0, 0), (1, 0)], 2),         // zed
    ]
}
