import Foundation

// KodeLab: branding. Foundation only, so tools/kodelab-tests can compile it.
// Colours from the KodeLab dark theme:
// --sw-bg #0c0c0c, --sw-fg #efefef, --sw-accent #ff3000, --sw-accent-text #ff5a30.

/// KodeLab's brand: colours and the K mark.
enum KodeLab {
    /// Near-black ground.
    static let background: UInt32 = 0x0C0C0C
    /// Off-white ink.
    static let foreground: UInt32 = 0xEFEFEF
    /// Signal red, for graphics and the mark only. Never a focus colour.
    static let accent: UInt32 = 0xFF3000
    /// The brighter red that keeps small text legible on the dark ground.
    static let accentText: UInt32 = 0xFF5A30

    /// The K mark's grid: favicon.svg's 32 x 32 viewBox.
    static let markGrid: Double = 32
    /// The K's stem, `M6 6h4v20H6z`.
    static let markStem: [(x: Double, y: Double)] = [(6, 6), (10, 6), (10, 26), (6, 26)]
    /// The K's arms, `M10 16l8-10h5l-8 10 8 10h-5z`.
    static let markArms: [(x: Double, y: Double)] = [(10, 16), (18, 6), (23, 6), (15, 16), (23, 26), (18, 26)]
    /// The accent square, `<rect x="18" y="18" width="8" height="8">`, drawn under the K.
    static let markSquare: (x: Double, y: Double, size: Double) = (18, 18, 8)

    /// How many times the splash's accent square pulses after it settles: twice, or not at all
    /// under Reduce Motion. Never a loop.
    static func splashPulses(reduceMotion: Bool) -> Int { reduceMotion ? 0 : 2 }
}

/// A 0xRRGGBB colour as red, green and blue from 0 to 1.
func hexColorComponents(_ hex: UInt32) -> (Double, Double, Double) {
    (Double((hex >> 16) & 0xFF) / 255.0, Double((hex >> 8) & 0xFF) / 255.0, Double(hex & 0xFF) / 255.0)
}
