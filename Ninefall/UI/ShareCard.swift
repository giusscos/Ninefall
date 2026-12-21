import SwiftUI

/// Spoiler-free summary of a finished game, mainly for Daily results.
struct GameSummary: Equatable {
    var mode: GameMode
    var date: Date
    var score: Int
    var sudokus: Int
    var regions: Int
    var maxCombo: Int
    var streak: Int

    var dateText: String {
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        style.timeZone = Game.utcCalendar.timeZone
        return date.formatted(style)
    }

    var title: String {
        "Ninefall \(mode.title)" + (mode == .daily ? " · \(dateText)" : "")
    }

    /// The text sent along with the image: works on its own in plain-text apps too.
    var shareText: String {
        var lines = [title,
                     "🏆 \(score.formatted())   ⭐️ SUDOKU ×\(sudokus)",
                     tiles]
        if mode == .daily && streak > 1 { lines.append(String(localized: "🔥 \(streak)-day streak")) }
        return lines.joined(separator: "\n")
    }

    /// Nine squares, one lit per Sudoku (up to 9): a quick brag, no spoilers.
    var tiles: String {
        let lit = ["🟥", "🟧", "🟨", "🟩", "🟩", "🟦", "🟦", "🟪", "🟪"]
        return (0..<9).map { $0 < min(sudokus, 9) ? lit[$0] : "⬛️" }.joined()
    }
}

struct ShareCardView: View {
    let summary: GameSummary

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 4) {
                Text(verbatim: "NINEFALL \(summary.mode.title.uppercased())")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .tracking(3)
                if summary.mode == .daily {
                    Text(summary.dateText.uppercased())
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }

            Text(summary.score.formatted())
                .font(.system(size: 64, weight: .heavy, design: .rounded))
                .monospacedDigit()

            // Lit tile per Sudoku, in digit colors.
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(0..<3, id: \.self) { r in
                    GridRow {
                        ForEach(0..<3, id: \.self) { c in
                            let i = r * 3 + c
                            let lit = i < min(summary.sudokus, 9)
                            RoundedRectangle(cornerRadius: 9)
                                .fill(lit ? Palette.color(Palette.digits[i + 1]) : Palette.color(Palette.slotB))
                                .frame(width: 44, height: 44)
                                .overlay {
                                    if lit {
                                        Text(verbatim: "\(i + 1)")
                                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                                            .foregroundStyle(Palette.color(Palette.ink))
                                    }
                                }
                        }
                    }
                }
            }

            HStack(spacing: 22) {
                stat("\(summary.sudokus)", "Sudokus")
                stat("\(summary.regions)", "Clears")
                stat("×\(summary.maxCombo)", "Best combo")
                if summary.mode == .daily { stat("🔥\(summary.streak)", "Streak") }
            }
        }
        .foregroundStyle(.white)
        .padding(28)
        .frame(width: 360)
        .background(
            LinearGradient(colors: [Palette.color(Palette.rgb(0x1B2040)), Palette.color(Palette.background)],
                           startPoint: .top, endPoint: .bottom)
        )
        .clipShape(RoundedRectangle(cornerRadius: 28))
    }

    private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).font(.system(size: 20, weight: .heavy, design: .rounded)).monospacedDigit()
            Text(label).font(.system(size: 9, weight: .bold, design: .rounded)).textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.55))
        }
    }

    @MainActor
    static func render(_ summary: GameSummary) -> Image? {
        let renderer = ImageRenderer(content: ShareCardView(summary: summary))
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}
