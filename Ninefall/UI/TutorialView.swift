import SwiftUI

/// Three-page how-to-play, shown on first launch and from Settings.
struct TutorialView: View {
    var onDone: () -> Void
    @State private var page: Int

    init(startPage: Int = 0, onDone: @escaping () -> Void) {
        self.onDone = onDone
        _page = State(initialValue: startPage)
    }

    private struct Page {
        let title: String
        let body: String
        let rows: [[Int?]]          // little board, top row first; nil = empty
        let highlight: Set<Int>     // indices into the flattened board to outline
        let highlightColor: Color
    }

    private let pages: [Page] = [
        Page(title: "Numbered blocks fall",
             body: "Drag sideways to move, tap to rotate, flick down to drop. Swipe up to shift the digits around the piece.",
             rows: [[nil, 4, 7, nil, nil],
                    [nil, 2, nil, nil, nil],
                    [nil, nil, nil, nil, nil],
                    [3, nil, nil, 8, 1]],
             highlight: [1, 2, 6], highlightColor: .white),
        Page(title: "Fill it to clear it",
             body: "Fill any row, column or 3×3 box and it clears. Cleared rows drop the blocks above them.",
             rows: [[nil, nil, nil, nil, nil],
                    [nil, 6, nil, nil, nil],
                    [5, 2, 9, 1, 7]],
             highlight: [10, 11, 12, 13, 14], highlightColor: .white),
        Page(title: "1 to 9 = SUDOKU",
             body: "Fill a region with every digit exactly once for 5× points. A red outline means a digit is already used in that row, column or box.",
             rows: [[1, 2, 3],
                    [4, 5, 6],
                    [7, 8, 8]],
             highlight: [7, 8], highlightColor: Palette.color(Palette.conflict)),
    ]

    var body: some View {
        VStack(spacing: 24) {
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    pageView(pages[i]).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            Button {
                if page < pages.count - 1 { withAnimation { page += 1 } } else { onDone() }
            } label: {
                Text(page < pages.count - 1 ? "Next" : "Let's play")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.color(Palette.digits[6]))
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
        }
        .background(Palette.color(Palette.background).ignoresSafeArea())
        .preferredColorScheme(.dark)
        .statusBarHidden()
    }

    private func pageView(_ p: Page) -> some View {
        VStack(spacing: 28) {
            Spacer()
            MiniBoard(rows: p.rows, highlight: p.highlight, highlightColor: p.highlightColor)
            VStack(spacing: 12) {
                Text(p.title)
                    .font(.system(size: 28, weight: .black, design: .rounded))
                Text(p.body)
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 32)
            Spacer()
            Spacer()
        }
    }
}

private struct MiniBoard: View {
    let rows: [[Int?]]
    let highlight: Set<Int>
    let highlightColor: Color

    var body: some View {
        let cols = rows.first?.count ?? 0
        VStack(spacing: 4) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 4) {
                    ForEach(0..<cols, id: \.self) { c in
                        cell(rows[r][c], outlined: highlight.contains(r * cols + c))
                    }
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 16).fill(Palette.color(Palette.panel)))
    }

    private func cell(_ d: Int?, outlined: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        return ZStack {
            if let d {
                shape.fill(Palette.color(Palette.digits[d]))
                Text("\(d)")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.color(Palette.ink))
            } else {
                shape.fill(Palette.color(Palette.slotA))
            }
            if outlined { shape.strokeBorder(highlightColor, lineWidth: 3) }
        }
        .frame(width: 48, height: 48)
    }
}
