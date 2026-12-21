// Frames raw simulator screenshots for the App Store: caption on top, screenshot below
// with rounded corners, on the Ninefall gradient. Output keeps the input's pixel size.
// Usage: swift Tools/frame_screenshots.swift <raw-dir> <out-dir> [language] [iphone|ipad|duo]
import AppKit

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: frame_screenshots <raw-dir> <out-dir>"); exit(1) }
let rawDir = URL(fileURLWithPath: args[1]), outDir = URL(fileURLWithPath: args[2])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

// Language → scene captions (two lines each). Scene number → accent digit color.
let lang = args.count >= 4 ? args[3] : "en"
let device = args.count >= 5 ? args[4] : "iphone"   // iphone, ipad or duo: picks the frame
let allCaptions: [String: [String]] = [
    "en": ["Falling blocks.\nSudoku rules.", "Fill 1–9 once\nfor a SUDOKU", "A new Daily\nevery day", "Learn it in\n30 seconds"],
    "it": ["Blocchi che cadono.\nRegole del Sudoku.", "Metti 1–9 una volta\nper un SUDOKU", "Una nuova Daily\nogni giorno", "Si impara in\n30 secondi"],
    "de": ["Fallende Blöcke.\nSudoku-Regeln.", "Jede Ziffer 1–9 einmal:\nein SUDOKU", "Jeden Tag\nein neues Daily", "In 30 Sekunden\ngelernt"],
    "fr": ["Des blocs qui tombent.\nLes règles du Sudoku.", "Placez 1 à 9 une fois\npour un SUDOKU", "Un nouveau Daily\nchaque jour", "Appris en\n30 secondes"],
    "es": ["Bloques que caen.\nReglas de Sudoku.", "Del 1 al 9 una vez\npara un SUDOKU", "Un Daily nuevo\ncada día", "Se aprende en\n30 segundos"],
    "pt-BR": ["Blocos caindo.\nRegras do Sudoku.", "Use 1–9 uma vez\npara um SUDOKU", "Um Daily novo\ntodo dia", "Aprenda em\n30 segundos"],
    "ja": ["落ちるブロック。\nルールは数独。", "1〜9を1つずつ揃えて\nSUDOKU！", "毎日新しい\nデイリー", "30秒で\n覚えられる"],
    "ko": ["떨어지는 블록,\n스도쿠 규칙.", "1–9를 한 번씩 채우면\nSUDOKU", "매일 새로운\n데일리", "30초면\n배울 수 있어요"],
    "zh-Hans": ["方块落下，\n数独规则。", "1–9 各填一次\n即成 SUDOKU", "每天都有\n新的每日挑战", "30 秒\n即可上手"],
]
guard let texts = allCaptions[lang] else { print("unknown language \(lang)"); exit(1) }
let accents: [UInt32] = [0x4DABF7, 0xFFD43B, 0xF783AC, 0x69DB7C]
let captions = Dictionary(uniqueKeysWithValues: (1...4).map { ($0, (texts[$0 - 1], accents[$0 - 1])) })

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
    func roundedFont(_ size: CGFloat) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: .black)
        return base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    }
    // Shrink longer translations until every line fits on one row.
    var fontSize = min(w, h * 0.75) * 0.085
    while fontSize > 20, caption.split(separator: "\n").contains(where: {
        NSAttributedString(string: String($0), attributes: [.font: roundedFont(fontSize)]).size().width > w * 0.86
    }) { fontSize *= 0.95 }
    let font = roundedFont(fontSize)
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

    // Device, scaled to fit below the caption: a dark bezel with the screenshot as its screen.
    let areaTop = bar.maxY + h * 0.035
    let availH = h - areaTop - h * 0.03
    let bezelK: CGFloat = device == "ipad" ? 0.045 : 0.04            // bezel / screen width
    let devAspect = (w * (1 + 2 * bezelK)) / (h + 2 * w * bezelK)
    var dh = min(availH, h * 0.9), dw = dh * devAspect
    if dw > w * 0.86 { dw = w * 0.86; dh = dw / devAspect }
    let body = CGRect(x: (w - dw) / 2, y: areaTop, width: dw, height: dh)
    let b = dw * bezelK / (1 + 2 * bezelK)
    let shot = body.insetBy(dx: b, dy: b)
    let screenR = shot.width * (device == "ipad" ? 0.035 : device == "duo" ? 0.07 : 0.13)
    let bodyR = screenR + b
    func rr(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }

    // Side buttons, drawn first so the body overlaps their inner half.
    ctx.setFillColor(rgb(0x6A7080))
    let btnW = b * 0.55
    let buttons: [(Bool, CGFloat, CGFloat)] = device == "ipad"
        ? [(false, 0.05, 0.06), (false, 0.12, 0.06)]                     // right edge: volume
        : [(true, 0.16, 0.05), (true, 0.24, 0.09), (true, 0.35, 0.09), (false, 0.27, 0.14)]
    for (left, y0, len) in buttons {
        let x = left ? body.minX - btnW : body.maxX - b * 0.2
        let r = CGRect(x: x, y: body.minY + dh * y0, width: btnW + b * 0.2, height: dh * len)
        ctx.addPath(rr(r, btnW * 0.5)); ctx.fillPath()
    }
    // Body with a soft shadow and a metallic edge.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 22), blur: 60, color: rgb(0x000000, 0.6))
    ctx.setFillColor(rgb(0x1A1C23))
    ctx.addPath(rr(body, bodyR)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(rr(body, bodyR)); ctx.clip()
    let metal = CGGradient(colorsSpace: cs, colors: [rgb(0x9AA0B0), rgb(0x4A4F5C), rgb(0x7D8395)] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(metal, start: CGPoint(x: body.minX, y: body.minY), end: CGPoint(x: body.maxX, y: body.maxY), options: [])
    ctx.setFillColor(rgb(0x050608))
    ctx.addPath(rr(body.insetBy(dx: b * 0.14, dy: b * 0.14), bodyR - b * 0.14)); ctx.fillPath()
    ctx.restoreGState()

    // Screen.
    ctx.saveGState()
    ctx.addPath(rr(shot, screenR)); ctx.clip()
    ctx.translateBy(x: 0, y: shot.minY + shot.maxY); ctx.scaleBy(x: 1, y: -1)   // undo the flip for the image
    ctx.draw(img, in: shot)
    ctx.restoreGState()

    // Camera: Dynamic Island on iPhone, a punch hole on the Duo's outer screen, a dot in the iPad bezel.
    ctx.setFillColor(rgb(0x000000))
    switch device {
    case "iphone":
        let iw = shot.width * 0.31, ih = shot.width * 0.092
        ctx.addPath(rr(CGRect(x: shot.midX - iw / 2, y: shot.minY + shot.width * 0.03, width: iw, height: ih), ih / 2)); ctx.fillPath()
    case "duo":
        let d = shot.width * 0.075
        ctx.fillEllipse(in: CGRect(x: shot.minX + shot.width * 0.897 - d / 2, y: shot.minY + shot.width * 0.102 - d / 2, width: d, height: d))
    default:
        let d = b * 0.28
        ctx.setFillColor(rgb(0x2B2F3A))
        ctx.fillEllipse(in: CGRect(x: shot.midX - d / 2, y: body.minY + b / 2 - d / 2, width: d, height: d))
    }
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    let out = outDir.appendingPathComponent("\(scene).png")
    try rep.representation(using: .png, properties: [:])!.write(to: out)
    print("framed \(out.path) (\(W)×\(H))")
}
