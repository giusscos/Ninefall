// Renders the artwork layers for the Icon Composer icon (Ninefall/AppIcon.icon).
// Usage: swift Tools/make_icon.swift <output-dir>
//   writes Tiles.png   – the 8 settled tiles and the empty slot (back layer)
//          Falling.png – the falling "3" tile and its motion streaks (front layer)
//          Preview.png – everything flattened on the background, for a quick look
// The background is the .icon's own fill, not a layer. Layers are 1024×1024, transparent,
// so they line up with the Icon Composer canvas at translation 0.
import AppKit

let size = 1024
let outDir = CommandLine.arguments.dropFirst().first ?? "."

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

// Same digit colors as the game (Palette.digits).
let digitColors: [UInt32] = [0xFF6B6B, 0xFFA94D, 0xFFD43B, 0x69DB7C, 0x38D9A9, 0x4DABF7, 0x748FFC, 0xB197FC, 0xF783AC]
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

let tile: CGFloat = 196, gap: CGFloat = 20, corner: CGFloat = 42
let grid = tile * 3 + gap * 2
let originX = (CGFloat(size) - grid) / 2
let originY = (CGFloat(size) - grid) / 2 + 60
let fallOffset: CGFloat = -130
let fallingIndex = 2   // top-right tile, the "3"

let baseFont = NSFont.systemFont(ofSize: 138, weight: .heavy)
let font = baseFont.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 138) } ?? baseFont
let ink = NSColor(srgbRed: 0x10 / 255, green: 0x13 / 255, blue: 0x1F / 255, alpha: 0.92)

func tileRect(_ i: Int) -> CGRect {
    CGRect(x: originX + CGFloat(i % 3) * (tile + gap), y: originY + CGFloat(i / 3) * (tile + gap), width: tile, height: tile)
}

func makeContext(opaqueBackground: Bool) -> CGContext {
    let info = opaqueBackground ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info)!
    ctx.translateBy(x: 0, y: CGFloat(size))   // top-left origin, like UIKit
    ctx.scaleBy(x: 1, y: -1)
    if opaqueBackground {
        let bg = CGGradient(colorsSpace: cs, colors: [rgb(0x1B2040), rgb(0x0B0E1A)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(bg, start: .zero, end: CGPoint(x: 0, y: CGFloat(size)), options: [])
    }
    return ctx
}

func drawTile(_ ctx: CGContext, index i: Int, rect: CGRect) {
    ctx.setFillColor(rgb(digitColors[i]))
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil))
    ctx.fillPath()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    let str = NSAttributedString(string: "\(i + 1)", attributes: [.font: font, .foregroundColor: ink])
    let s = str.size()
    str.draw(at: CGPoint(x: rect.midX - s.width / 2, y: rect.midY - s.height / 2))
    NSGraphicsContext.current = nil
}

func drawSettled(_ ctx: CGContext) {
    // Empty slot the falling tile is heading for.
    ctx.setFillColor(rgb(0x2A3260))
    ctx.addPath(CGPath(roundedRect: tileRect(fallingIndex), cornerWidth: corner, cornerHeight: corner, transform: nil))
    ctx.fillPath()
    for i in 0..<9 where i != fallingIndex { drawTile(ctx, index: i, rect: tileRect(i)) }
}

func drawFalling(_ ctx: CGContext) {
    var rect = tileRect(fallingIndex)
    rect.origin.y += fallOffset
    for (k, alpha) in [(0, 0.6), (1, 0.35)] {
        let streak = CGRect(x: rect.midX - tile * 0.32 + CGFloat(k) * tile * 0.38, y: rect.minY - 92 + CGFloat(k) * 16,
                            width: 24, height: 70 - CGFloat(k) * 16)
        ctx.setFillColor(rgb(digitColors[fallingIndex], alpha))
        ctx.addPath(CGPath(roundedRect: streak, cornerWidth: 12, cornerHeight: 12, transform: nil))
        ctx.fillPath()
    }
    drawTile(ctx, index: fallingIndex, rect: rect)
}

func write(_ ctx: CGContext, _ name: String) throws {
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    let url = URL(fileURLWithPath: outDir).appendingPathComponent(name)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    print("wrote \(url.path)")
}

try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
let tiles = makeContext(opaqueBackground: false); drawSettled(tiles); try write(tiles, "Tiles.png")
let falling = makeContext(opaqueBackground: false); drawFalling(falling); try write(falling, "Falling.png")
let preview = makeContext(opaqueBackground: true); drawSettled(preview); drawFalling(preview); try write(preview, "Preview.png")
