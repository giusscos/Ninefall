import SwiftUI
import simd

enum Palette {
    static func rgb(_ hex: UInt32, _ a: Float = 1) -> SIMD4<Float> {
        SIMD4(Float((hex >> 16) & 0xFF) / 255, Float((hex >> 8) & 0xFF) / 255, Float(hex & 0xFF) / 255, a)
    }

    /// One hue per digit, index 1...9.
    static let digits: [SIMD4<Float>] = [
        rgb(0x000000),
        rgb(0xFF6B6B), rgb(0xFFA94D), rgb(0xFFD43B),
        rgb(0x69DB7C), rgb(0x38D9A9), rgb(0x4DABF7),
        rgb(0x748FFC), rgb(0xB197FC), rgb(0xF783AC),
    ]

    /// Board chrome themes. Digit colors stay the same in every theme, so players learn them once.
    enum Theme: String, CaseIterable, Identifiable {
        case midnight = "Midnight", forest = "Forest", plum = "Plum", graphite = "Graphite"
        var id: Self { self }

        /// Midnight is free; the others come with Plus.
        var needsPlus: Bool { self != .midnight }

        var colors: (background: UInt32, panel: UInt32, slotA: UInt32, slotB: UInt32, buffer: UInt32) {
            switch self {
            case .midnight: (0x0E1120, 0x161A2E, 0x1D2240, 0x252C52, 0x2A1626)
            case .forest:   (0x0B1613, 0x12211C, 0x1A2E27, 0x233B32, 0x2B1A1A)
            case .plum:     (0x160E1E, 0x20152B, 0x2B1C3A, 0x362448, 0x33141F)
            case .graphite: (0x101113, 0x191A1E, 0x232429, 0x2D2F36, 0x2C1A1C)
            }
        }
    }

    static var theme: Theme = Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .midnight

    static var background: SIMD4<Float> { rgb(theme.colors.background) }
    static var panel: SIMD4<Float> { rgb(theme.colors.panel) }
    static var slotA: SIMD4<Float> { rgb(theme.colors.slotA) }
    static var slotB: SIMD4<Float> { rgb(theme.colors.slotB) }
    static var buffer: SIMD4<Float> { rgb(theme.colors.buffer) }
    static let ink = rgb(0x10131F, 0.9)
    static let conflict = rgb(0xFF3B5C)
    static let gold = rgb(0xFFE066)
    static let white = rgb(0xFFFFFF)

    static func color(_ v: SIMD4<Float>) -> Color {
        Color(.sRGB, red: Double(v.x), green: Double(v.y), blue: Double(v.z), opacity: Double(v.w))
    }
}
