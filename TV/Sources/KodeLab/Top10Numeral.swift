import SwiftUI
import CoreText
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// KodeLab: Top 10 rows. The rank numeral and one ranked slot, platform-neutral (no app types) so
// the same code renders the macOS preview.

/// The Top 10 look, in one place.
enum Top10Layout {
    /// The numeral's point size against the poster's height. SF Pro digits stand about 0.72 em, so
    /// the drawn figure is close to the poster's height, as Netflix draws it.
    static let numeralScale: CGFloat = 1.25
    /// How much of the numeral's width the poster covers.
    static let overlap: CGFloat = 0.28
    /// Off-white outline and a near-black fill, so the figure reads as a cut-out on the page.
    static let stroke = Color(red: 0xEF / 255, green: 0xEF / 255, blue: 0xEF / 255)
    static let fill = Color(red: 0x0C / 255, green: 0x0C / 255, blue: 0x0C / 255)
    static let strokeOpacity: Double = 0.82
    /// Tightens "10" so its digits sit together.
    static let tracking: CGFloat = -0.06
}

/// A rank's figure as a vector outline: SF Pro Black Compressed (tall and narrow, so a row keeps Netflix's density),
/// built once from the font's glyphs. Drawn as a path, it stays sharp at any size and costs no
/// offscreen pass or shadow stack while the row scrolls.
struct Top10NumeralShape: Shape {
    let glyphs: Path

    init(rank: Int, pointSize: CGFloat) {
        glyphs = Path(Self.outline(String(rank), pointSize: pointSize))
    }

    /// The figure's own bounds (origin at zero), for laying it out.
    var bounds: CGRect { glyphs.boundingRect }

    func path(in rect: CGRect) -> Path {
        // Bottom-left aligned in the rect: figures stand on the poster's baseline.
        let box = glyphs.boundingRect
        return glyphs.applying(CGAffineTransform(translationX: rect.minX - box.minX, y: rect.maxY - box.maxY))
    }

    private static func font(_ size: CGFloat) -> CTFont {
        #if canImport(UIKit)
        return UIFont.systemFont(ofSize: size, weight: .black, width: .compressed) as CTFont
        #else
        return NSFont.systemFont(ofSize: size, weight: .black, width: .compressed) as CTFont
        #endif
    }

    /// The text's glyph outlines, flipped to SwiftUI's y-down space and moved to the origin.
    private static func outline(_ text: String, pointSize: CGFloat) -> CGPath {
        let font = font(pointSize)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTKernAttributeName as String): pointSize * Top10Layout.tracking,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let combined = CGMutablePath()
        let runs = (CTLineGetGlyphRuns(line) as? [CTRun]) ?? []
        for run in runs {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            for index in 0..<count {
                // Flip each glyph (Core Text is y-up) and place it at its position on the line.
                var transform = CGAffineTransform(translationX: positions[index].x, y: positions[index].y)
                    .scaledBy(x: 1, y: -1)
                if let glyph = CTFontCreatePathForGlyph(font, glyphs[index], &transform) {
                    combined.addPath(glyph)
                }
            }
        }
        // SF Pro's glyphs carry overlapping contours, which a stroke would draw inside the figure.
        let outline = combined.normalized(using: .winding)
        let box = outline.boundingBoxOfPath
        var toOrigin = CGAffineTransform(translationX: -box.minX, y: -box.minY)
        return outline.copy(using: &toOrigin) ?? outline
    }
}

/// One rank's figure, its height the poster's, its foot on the poster's bottom edge.
struct Top10Numeral: View {
    let rank: Int
    let posterHeight: CGFloat
    let lineWidth: CGFloat

    private var shape: Top10NumeralShape {
        Top10NumeralShape(rank: rank, pointSize: posterHeight * Top10Layout.numeralScale)
    }

    /// The figure's width with room for the outline, which the slot's overlap is measured against.
    var width: CGFloat { shape.bounds.width + lineWidth }

    var body: some View {
        let figure = shape
        let height = min(figure.bounds.height, posterHeight - lineWidth)
        ZStack {
            figure.fill(Top10Layout.fill)
            figure.stroke(Top10Layout.stroke.opacity(Top10Layout.strokeOpacity),
                          style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
        }
        .frame(width: figure.bounds.width, height: height, alignment: .bottomLeading)
        .padding(lineWidth / 2)
        .frame(width: width, height: posterHeight, alignment: .bottomLeading)
        // The poster says what the title is; the figure is decoration beside it.
        .accessibilityHidden(true)
    }
}

/// A numeral with its poster in front, overlapping it by `Top10Layout.overlap` of its width.
struct Top10Slot<Poster: View>: View {
    let rank: Int
    let posterHeight: CGFloat
    let lineWidth: CGFloat
    @ViewBuilder let poster: () -> Poster

    var body: some View {
        let numeral = Top10Numeral(rank: rank, posterHeight: posterHeight, lineWidth: lineWidth)
        HStack(alignment: .top, spacing: -numeral.width * Top10Layout.overlap) {
            numeral
            poster().zIndex(1)
        }
    }
}
