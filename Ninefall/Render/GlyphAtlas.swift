import Metal
import UIKit

/// Builds a one-row texture with the glyphs "1"…"9" and "★" (index 9), white on transparent, with mipmaps.
enum GlyphAtlas {
    static let count = 10
    static let cellPx = 128

    static func make(device: MTLDevice, queue: MTLCommandQueue) -> MTLTexture? {
        let width = cellPx * count, height = cellPx
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        let drawn: Bool = pixels.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            // Flip so UIKit text drawing uses a top-left origin; row 0 of the buffer is the top.
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(ctx)
            let base = UIFont.systemFont(ofSize: 84, weight: .heavy)
            let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 84) } ?? base
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
            let cell = CGFloat(cellPx)
            for i in 0..<count {
                let str = NSAttributedString(string: i < 9 ? "\(i + 1)" : "★", attributes: attrs)
                let s = str.size()
                str.draw(at: CGPoint(x: CGFloat(i) * cell + (cell - s.width) / 2, y: (cell - s.height) / 2))
            }
            UIGraphicsPopContext()
            return true
        }
        guard drawn else { return nil }

        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: true)
        desc.usage = .shaderRead
        desc.storageMode = .private
        guard let texture = device.makeTexture(descriptor: desc) else { return nil }

        // Upload through a staging texture, then build mipmaps on the GPU.
        let stagingDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        stagingDesc.storageMode = .shared
        guard let staging = device.makeTexture(descriptor: stagingDesc) else { return nil }
        pixels.withUnsafeBytes { raw in
            staging.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                            withBytes: raw.baseAddress!, bytesPerRow: bytesPerRow)
        }
        guard let cmd = queue.makeCommandBuffer(), let blit = cmd.makeBlitCommandEncoder() else { return nil }
        blit.copy(from: staging, to: texture)
        blit.generateMipmaps(for: texture)
        blit.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        return texture
    }
}
