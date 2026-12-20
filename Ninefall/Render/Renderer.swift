import MetalKit
import simd

/// Must match QuadInstance in Shaders.metal.
struct QuadInstance {
    var center: SIMD2<Float>
    var size: SIMD2<Float>
    var color: SIMD4<Float>
    var glyphColor: SIMD4<Float> = .zero
    var radius: Float = 0
    var glyph: Float = -1
    var stroke: Float = 0
    var pad: Float = 0
}

struct Uniforms { var viewSize: SIMD2<Float> }

/// Maps board coordinates (y up, 0…rows) to view points (top-left origin).
struct BoardLayout {
    var cell: Float = 0
    var origin: SIMD2<Float> = .zero

    init() {}
    init(size: CGSize) {
        let w = Float(size.width), h = Float(size.height)
        cell = max(1, floor(min((w - 24) / Float(Game.cols), (h - 16) / Float(Game.rows))))
        let bw = cell * Float(Game.cols), bh = cell * Float(Game.rows)
        origin = SIMD2((w - bw) / 2, (h - bh) / 2)
    }

    var boardSize: SIMD2<Float> { SIMD2(cell * Float(Game.cols), cell * Float(Game.rows)) }

    func point(_ bx: Float, _ by: Float) -> SIMD2<Float> {
        SIMD2(origin.x + bx * cell, origin.y + (Float(Game.rows) - by) * cell)
    }

    func cellCenter(_ x: Int, _ y: Int) -> SIMD2<Float> {
        point(Float(x) + 0.5, Float(y) + 0.5)
    }
}

/// Draws the whole board as instanced SDF quads in one draw call per frame.
final class Renderer: NSObject, MTKViewDelegate {
    static let maxInstances = 4096
    static let framesInFlight = 3

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let atlas: MTLTexture
    private var buffers: [MTLBuffer] = []
    private var bufferIndex = 0
    private let inFlight = DispatchSemaphore(value: Renderer.framesInFlight)
    private var instances: [QuadInstance] = []
    private var lastTime = CACurrentMediaTime()
    private var clock: Float = 0

    let game: Game
    private(set) var layout = BoardLayout()

    init?(view: MTKView, game: Game) {
        guard let device = view.device ?? MTLCreateSystemDefaultDevice() else { print("[Ninefall] no device"); return nil }
        guard let queue = device.makeCommandQueue() else { print("[Ninefall] no queue"); return nil }
        guard let library = device.makeDefaultLibrary() else { print("[Ninefall] no library"); return nil }
        guard let atlas = GlyphAtlas.make(device: device, queue: queue) else { print("[Ninefall] no atlas"); return nil }

        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = library.makeFunction(name: "quadVertex")
        desc.fragmentFunction = library.makeFunction(name: "quadFragment")
        let ca = desc.colorAttachments[0]!
        ca.pixelFormat = view.colorPixelFormat
        ca.isBlendingEnabled = true
        ca.rgbBlendOperation = .add
        ca.alphaBlendOperation = .add
        ca.sourceRGBBlendFactor = .one
        ca.sourceAlphaBlendFactor = .one
        ca.destinationRGBBlendFactor = .oneMinusSourceAlpha
        ca.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        let pipeline: MTLRenderPipelineState
        do { pipeline = try device.makeRenderPipelineState(descriptor: desc) } catch { print("[Ninefall] pipeline: \(error)"); return nil }

        self.device = device
        self.queue = queue
        self.pipeline = pipeline
        self.atlas = atlas
        self.game = game
        let length = MemoryLayout<QuadInstance>.stride * Renderer.maxInstances
        for _ in 0..<Renderer.framesInFlight {
            guard let b = device.makeBuffer(length: length, options: .storageModeShared) else { return nil }
            buffers.append(b)
        }
        instances.reserveCapacity(1024)
        super.init()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = min(now - lastTime, 1.0 / 20.0)
        lastTime = now
        clock += Float(dt)
        game.update(dt)

        let size = view.bounds.size
        guard size.width > 0, size.height > 0 else { return }
        let bg = Palette.background
        view.clearColor = MTLClearColor(red: Double(bg.x), green: Double(bg.y), blue: Double(bg.z), alpha: 1)
        layout = BoardLayout(size: size)
        buildScene()

        inFlight.wait()
        guard let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let cmd = queue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else {
            inFlight.signal()
            return
        }

        let buffer = buffers[bufferIndex]
        bufferIndex = (bufferIndex + 1) % Renderer.framesInFlight
        let count = min(instances.count, Renderer.maxInstances)
        instances.withUnsafeBytes { raw in
            buffer.contents().copyMemory(from: raw.baseAddress!, byteCount: count * MemoryLayout<QuadInstance>.stride)
        }

        var uniforms = Uniforms(viewSize: SIMD2(Float(size.width), Float(size.height)))
        enc.setRenderPipelineState(pipeline)
        enc.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        enc.setVertexBuffer(buffer, offset: 0, index: 1)
        enc.setFragmentTexture(atlas, index: 0)
        if count > 0 {
            enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: count)
        }
        enc.endEncoding()

        let sem = inFlight
        cmd.addCompletedHandler { @Sendable _ in sem.signal() }
        cmd.present(drawable)
        cmd.commit()
    }

    // MARK: Scene

    private func buildScene() {
        instances.removeAll(keepingCapacity: true)
        let L = layout
        let c = L.cell
        let inset: Float = max(1.5, c * 0.05)
        let blockSize = SIMD2<Float>(repeating: c - inset * 2)
        let radius = c * 0.2

        // Board panel and buffer zone.
        let boardCenter = L.origin + L.boardSize / 2
        add(QuadInstance(center: boardCenter, size: L.boardSize + 14, color: Palette.panel, radius: 16))
        let bufferRows = Float(Game.rows - Game.playRows)
        add(QuadInstance(center: L.point(Float(Game.cols) / 2, Float(Game.playRows) + bufferRows / 2),
                         size: SIMD2(L.boardSize.x, bufferRows * c), color: Palette.buffer, radius: radius))

        // Empty slots, shaded per 3×3 box.
        for y in 0..<Game.playRows {
            for x in 0..<Game.cols {
                let alt = ((x / 3) + (y / 3)) % 2 == 0
                add(QuadInstance(center: L.cellCenter(x, y), size: blockSize,
                                 color: alt ? Palette.slotA : Palette.slotB, radius: radius))
            }
        }

        // Box separators and the danger line.
        let lineColor = Palette.rgb(0xFFFFFF, 0.10)
        for i in [3, 6] {
            add(QuadInstance(center: L.point(Float(i), Float(Game.playRows) / 2),
                             size: SIMD2(2, c * Float(Game.playRows)), color: lineColor, radius: 1))
            add(QuadInstance(center: L.point(Float(Game.cols) / 2, Float(i)),
                             size: SIMD2(c * Float(Game.cols), 2), color: lineColor, radius: 1))
        }
        let pulse = 0.35 + 0.25 * sin(clock * 3)
        add(QuadInstance(center: L.point(Float(Game.cols) / 2, Float(Game.playRows)),
                         size: SIMD2(c * Float(Game.cols), 2), color: Palette.rgb(0xFF3B5C, pulse), radius: 1))

        // Locked blocks.
        let grid = game.grid
        for y in 0..<Game.rows {
            for x in 0..<Game.cols {
                let d = grid[y][x]
                guard d != 0 else { continue }
                let bad = game.showConflicts && game.conflicts.contains(Pt(x: x, y: y))
                addBlock(at: L.cellCenter(x, y), size: blockSize, digit: d, radius: radius, dim: bad ? 0.55 : 1)
                if bad {
                    add(QuadInstance(center: L.cellCenter(x, y), size: blockSize + inset, color: Palette.conflict,
                                     radius: radius + inset * 0.5, stroke: max(2, c * 0.07)))
                }
            }
        }

        // Ghost and active piece.
        if let piece = game.current {
            if let ghost = game.ghost(), ghost.y != piece.y {
                let bad = game.showConflicts ? game.conflictingBlocks(of: ghost) : []
                for (i, cell) in ghost.cells.enumerated() where cell.y < Game.rows {
                    let col = bad.contains(i) ? Palette.conflict : Palette.digits[cell.digit]
                    var outline = col; outline.w = 0.7
                    var ink = col; ink.w = 0.6
                    add(QuadInstance(center: L.cellCenter(cell.x, cell.y), size: blockSize, color: outline,
                                     glyphColor: ink, radius: radius, glyph: Float(cell.digit - 1), stroke: max(2, c * 0.06)))
                }
            }
            let bad = game.showConflicts ? game.conflictingBlocks(of: piece) : []
            let lockFade = Float(1 - game.lockProgress * 0.35)
            for (i, cell) in piece.cells.enumerated() where cell.y < Game.rows {
                let center = L.cellCenter(cell.x, cell.y)
                addBlock(at: center, size: blockSize, digit: cell.digit, radius: radius, dim: lockFade)
                add(QuadInstance(center: center, size: blockSize,
                                 color: bad.contains(i) ? Palette.conflict : Palette.rgb(0xFFFFFF, 0.55),
                                 radius: radius, stroke: max(1.5, c * 0.045)))
            }
        }

        // Clear flashes.
        for e in game.effects {
            let t = e.age / Game.effectDuration
            var col = e.perfect ? Palette.gold : Palette.white
            col.w = 1 - t
            var ink = Palette.ink; ink.w *= (1 - t)
            add(QuadInstance(center: L.cellCenter(e.x, e.y), size: blockSize * (1 + 0.3 * t), color: col,
                             glyphColor: ink, radius: radius, glyph: e.perfect ? 9 : Float(e.digit - 1)))
        }

        // Particles.
        for p in game.particles {
            let k = p.life / p.maxLife
            var col = Palette.digits[p.digit]; col.w = k
            add(QuadInstance(center: L.point(p.pos.x, p.pos.y), size: SIMD2(repeating: p.size * c * k),
                             color: col, radius: p.size * c * k * 0.3))
        }
    }

    private func addBlock(at center: SIMD2<Float>, size: SIMD2<Float>, digit: Int, radius: Float, dim: Float) {
        var col = Palette.digits[digit]
        col.x *= dim; col.y *= dim; col.z *= dim
        add(QuadInstance(center: center, size: size, color: col, glyphColor: Palette.ink,
                         radius: radius, glyph: Float(digit - 1)))
    }

    @inline(__always) private func add(_ q: QuadInstance) {
        if instances.count < Renderer.maxInstances { instances.append(q) }
    }
}
