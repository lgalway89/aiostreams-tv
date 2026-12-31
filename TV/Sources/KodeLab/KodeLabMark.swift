import SwiftUI

// KodeLab: branding. The K mark and the KodeLab x AIOStreams lockup, drawn from BrandLogic's geometry.
// Plain SwiftUI with no app types, so tools/kodelab-icon/render.swift compiles this same file on
// macOS and the app icon is drawn from exactly the shapes the app shows.

extension Color {
    /// A KodeLab brand colour (0xRRGGBB), in sRGB.
    init(kodeLab hex: UInt32, opacity: Double = 1) {
        let (r, g, b) = hexColorComponents(hex)
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

/// Which part of favicon.svg's 32 unit grid a mark shape maps onto its rect.
enum KodeLabMarkFrame {
    /// The glyph's own bounds (6...26), so a mark of height h is a K of height h.
    case glyph
    /// The favicon's whole 32 x 32 tile, padding included.
    case tile

    var origin: Double { self == .glyph ? 6 : 0 }
    var span: Double { self == .glyph ? 20 : KodeLab.markGrid }
}

private func markPoint(_ p: (x: Double, y: Double), in rect: CGRect, _ frame: KodeLabMarkFrame) -> CGPoint {
    CGPoint(x: rect.minX + (p.x - frame.origin) / frame.span * rect.width,
            y: rect.minY + (p.y - frame.origin) / frame.span * rect.height)
}

/// The K: its stem and its arms.
struct KodeLabKShape: Shape {
    var frame: KodeLabMarkFrame = .glyph

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for polygon in [KodeLab.markStem, KodeLab.markArms] {
            path.addLines(polygon.map { markPoint($0, in: rect, frame) })
            path.closeSubpath()
        }
        return path
    }
}

/// The signal-red square the K's lower arm runs over.
struct KodeLabSquareShape: Shape {
    var frame: KodeLabMarkFrame = .glyph

    func path(in rect: CGRect) -> Path {
        let s = KodeLab.markSquare
        let a = markPoint((s.x, s.y), in: rect, frame)
        let b = markPoint((s.x + s.size, s.y + s.size), in: rect, frame)
        return Path(CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y))
    }
}

/// The K mark: the red square under an off-white K, as favicon.svg draws it, `height` tall.
/// `squareScale` grows the square about its own centre, for the splash's pulse.
struct KodeLabMark: View {
    var height: CGFloat
    var squareScale: CGFloat = 1
    var ink: Color = Color(kodeLab: KodeLab.foreground)

    /// The square's centre as a unit point of the glyph frame.
    static var squareAnchor: UnitPoint {
        let s = KodeLab.markSquare, f = KodeLabMarkFrame.glyph
        return UnitPoint(x: (s.x + s.size / 2 - f.origin) / f.span, y: (s.y + s.size / 2 - f.origin) / f.span)
    }

    var body: some View {
        ZStack {
            KodeLabSquareShape()
                .fill(Color(kodeLab: KodeLab.accent))
                .scaleEffect(squareScale, anchor: Self.squareAnchor)
            KodeLabKShape().fill(ink)
        }
        .frame(width: height, height: height)
        .accessibilityHidden(true)
    }
}

/// The K mark beside the "AIOStreams" wordmark, in SF Pro, `markHeight` tall.
struct KodeLabLockup: View {
    var markHeight: CGFloat
    var squareScale: CGFloat = 1

    var body: some View {
        // The wordmark's baseline sits on the K's foot, Swiss style.
        HStack(alignment: .bottom, spacing: markHeight * 0.34) {
            KodeLabMark(height: markHeight, squareScale: squareScale)
            Text(verbatim: "AIOStreams")
                .font(.system(size: markHeight * 0.8, weight: .semibold))
                .alignmentGuide(.bottom) { $0[.lastTextBaseline] }
                .tracking(-markHeight * 0.012)
                .foregroundStyle(Color(kodeLab: KodeLab.foreground))
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "AIOStreams"))
    }
}
