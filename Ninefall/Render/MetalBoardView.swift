import MetalKit
import SwiftUI

/// SwiftUI host for the Metal board, plus touch controls:
/// drag sideways = move, drag down = soft drop, flick down = hard drop,
/// tap = rotate, swipe up = cycle digits.
struct MetalBoardView: UIViewRepresentable {
    let game: Game

    func makeCoordinator() -> Coordinator { Coordinator(game: game) }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        let bg = Palette.background
        view.clearColor = MTLClearColor(red: Double(bg.x), green: Double(bg.y), blue: Double(bg.z), alpha: 1)
        view.preferredFramesPerSecond = 120
        view.framebufferOnly = true
        view.isMultipleTouchEnabled = false

        if let renderer = Renderer(view: view, game: game) {
            context.coordinator.renderer = renderer
            view.delegate = renderer
        }

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap))
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        tap.require(toFail: pan)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(pan)
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}

    final class Coordinator: NSObject {
        let game: Game
        var renderer: Renderer?
        private enum Axis { case horizontal, vertical }
        private var axis: Axis?
        private var movedCols = 0
        private var softSteps = 0
        private var cycled = false

        init(game: Game) { self.game = game }

        @objc func handleTap() { game.rotate() }

        @objc func handlePan(_ g: UIPanGestureRecognizer) {
            guard let view = g.view else { return }
            let cell = CGFloat(renderer?.layout.cell ?? 40)
            let t = g.translation(in: view)

            switch g.state {
            case .began:
                axis = nil; movedCols = 0; softSteps = 0; cycled = false
            case .changed:
                if axis == nil, hypot(t.x, t.y) > 10 {
                    axis = abs(t.x) > abs(t.y) ? .horizontal : .vertical
                }
                switch axis {
                case .horizontal:
                    let target = Int((t.x / (cell * 0.85)).rounded(.towardZero))
                    while movedCols < target { game.move(1); movedCols += 1 }
                    while movedCols > target { game.move(-1); movedCols -= 1 }
                case .vertical:
                    if t.y > 0 {
                        let target = Int(t.y / cell)
                        while softSteps < target { game.softDrop(); softSteps += 1 }
                    } else if t.y < -cell, !cycled {
                        game.cycleDigits(); cycled = true
                    }
                case nil:
                    break
                }
            case .ended:
                if axis == .vertical, g.velocity(in: view).y > 1100 { game.hardDrop() }
                axis = nil
            default:
                axis = nil
            }
        }
    }
}
