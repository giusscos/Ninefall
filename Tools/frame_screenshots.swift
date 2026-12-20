// Frames raw simulator screenshots for the App Store: caption on top, screenshot below
// with rounded corners, on the Ninefall gradient. Output keeps the input's pixel size.
// Usage: swift Tools/frame_screenshots.swift <raw-dir> <out-dir>
import AppKit

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: frame_screenshots <raw-dir> <out-dir>"); exit(1) }
let rawDir = URL(fileURLWithPath: args[1]), outDir = URL(fileURLWithPath: args[2])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

// Scene number → caption (two lines) and accent digit color.
let captions: [Int: (String, UInt32)] = [
    1: ("Falling blocks.\nSudoku rules.", 0x4DABF7),
    2: ("Fill 1–9 once\nfor a SUDOKU", 0xFFD43B),
    3: ("A new Daily\nevery day", 0xF783AC),
    4: ("Learn it in\n30 seconds", 0x69DB7C),
]

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

for (scene, (caption, accent)) in captions.sorted(by: { $0.key < $1.key }) {
    let src = rawDir.appendingPathComponent("\(scene).png")
    guard let img = NSImage(contentsOf: src)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
    let W = img.width, H = img.height
    let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(H)); ctx.scaleBy(x: 1, y: -1)   // top-left origin

    let grad = CGGradient(colorsSpace: cs, colors: [rgb(0x1B2040), rgb(0x0B0E1A)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: CGFloat(H)), options: [])

    // Caption.
    let w = CGFloat(W), h = CGFloat(H)
    let fontSize = min(w, h * 0.75) * 0.085
    let base = NSFont.systemFont(ofSize: fontSize, weight: .black)
    let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: fontSize) } ?? base
    let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineSpacing = fontSize * 0.08
    let text = NSAttributedString(string: caption, attributes: [.font: font, .foregroundColor: NSColor.white, .paragraphStyle: para])
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    let top = h * 0.055
    let textRect = CGRect(x: w * 0.06, y: top, width: w * 0.88, height: fontSize * 2.6)
    text.draw(in: textRect)
    NSGraphicsContext.current = nil
    // Accent bar under the caption.
    ctx.setFillColor(rgb(accent))
    let bar = CGRect(x: w / 2 - w * 0.06, y: textRect.maxY + fontSize * 0.15, width: w * 0.12, height: fontSize * 0.16)
    ctx.addPath(CGPath(roundedRect: bar, cornerWidth: bar.height / 2, cornerHeight: bar.height / 2, transform: nil))
    ctx.fillPath()

    // Screenshot, scaled to fit below the caption.
    let areaTop = bar.maxY + h * 0.035
    let scale = min((h - areaTop - h * 0.03) / h, 0.9)
    let sw = w * scale, sh = h * scale
    let shot = CGRect(x: (w - sw) / 2, y: areaTop, width: sw, height: sh)
    let radius = sw * 0.075
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 50, color: rgb(0x000000, 0.55))
    ctx.setFillColor(rgb(0x000000))
    ctx.addPath(CGPath(roundedRect: shot, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: shot, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()
    // Undo the flip locally so the image isn't drawn upside down.
    ctx.translateBy(x: 0, y: shot.minY + shot.maxY); ctx.scaleBy(x: 1, y: -1)
    ctx.draw(img, in: shot)
    ctx.restoreGState()
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.12)); ctx.setLineWidth(max(2, w * 0.002))
    ctx.addPath(CGPath(roundedRect: shot, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.strokePath()

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    let out = outDir.appendingPathComponent("\(scene).png")
    try rep.representation(using: .png, properties: [:])!.write(to: out)
    print("framed \(out.path) (\(W)×\(H))")
}
