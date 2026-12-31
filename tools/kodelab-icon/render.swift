import AppKit
import SwiftUI

// KodeLab: branding. Renders the layered tvOS app icon, the launch mark and previews with
// ImageRenderer on macOS, from the app's own BrandLogic.swift and KodeLabMark.swift.
// Usage: bash tools/kodelab-icon/render.sh <out-dir>   (then copy into the asset catalog; see render.sh)

/// Icon layout on a canvas of `size`: the K glyph centred, half the height tall, nudged left so the
/// mark (K plus the square's overhang) reads as centred.
struct IconLayout {
    let size: CGSize
    var glyph: CGFloat { size.height * 0.5 }
    var origin: CGPoint { CGPoint(x: (size.width - glyph) / 2, y: (size.height - glyph) / 2) }
}

/// Back layer: the near-black field with a very soft red glow low on the right.
struct BackLayer: View {
    let size: CGSize
    var body: some View {
        ZStack {
            Color(kodeLab: KodeLab.background)
            RadialGradient(colors: [Color(kodeLab: KodeLab.accent, opacity: 0.20), Color(kodeLab: KodeLab.accent, opacity: 0.06), .clear],
                           center: UnitPoint(x: 0.86, y: 0.96), startRadius: 0, endRadius: size.width * 0.62)
            // A whisper of light high on the left, so the field isn't flat black on the shelf.
            RadialGradient(colors: [.white.opacity(0.035), .clear],
                           center: UnitPoint(x: 0.18, y: 0.0), startRadius: 0, endRadius: size.width * 0.55)
        }
        .frame(width: size.width, height: size.height)
    }
}

/// A mark part placed where the icon layout puts the glyph, on a clear canvas.
struct PlacedLayer<S: Shape>: View {
    let size: CGSize
    let shape: S
    let color: Color
    var shadow: Bool = false
    var body: some View {
        let l = IconLayout(size: size)
        ZStack(alignment: .topLeading) {
            Color.clear
            shape.fill(color)
                .frame(width: l.glyph, height: l.glyph)
                .shadow(color: .black.opacity(shadow ? 0.45 : 0), radius: l.glyph * 0.05, y: l.glyph * 0.025)
                .offset(x: l.origin.x, y: l.origin.y)
        }
        .frame(width: size.width, height: size.height)
    }
}

/// All layers flattened, as the icon looks at rest (for checking).
struct Flat: View {
    let size: CGSize
    var body: some View {
        ZStack {
            BackLayer(size: size)
            PlacedLayer(size: size, shape: KodeLabSquareShape(), color: Color(kodeLab: KodeLab.accent))
            PlacedLayer(size: size, shape: KodeLabKShape(), color: Color(kodeLab: KodeLab.foreground), shadow: true)
        }
        .frame(width: size.width, height: size.height)
    }
}

/// The launch screen's image: the K mark alone, on clear (the launch colour is the field).
struct LaunchMark: View {
    let side: CGFloat
    var body: some View { KodeLabMark(height: side).frame(width: side, height: side) }
}

/// The player's loading splash at rest, on black with no title art (art comes from the server).
struct SplashPreview: View {
    var body: some View {
        ZStack {
            Color.black
            VStack(spacing: 36) {
                KodeLabLockup(markHeight: 84)
                Capsule().fill(.white.opacity(0.2)).frame(width: 210, height: 3)
                    .overlay(alignment: .leading) { Capsule().fill(.white).frame(width: 35, height: 3) }
                    .padding(.top, 18)
            }
        }
        .frame(width: 1920, height: 1080)
    }
}

@MainActor func write<V: View>(_ view: V, _ path: String, scale: CGFloat = 1, opaque: Bool = false) {
    let r = ImageRenderer(content: view)
    r.scale = scale
    r.isOpaque = opaque
    guard let cg = r.cgImage else { fatalError("render failed: \(path)") }
    let rep = NSBitmapImageRep(cgImage: cg)
    rep.size = NSSize(width: cg.width, height: cg.height)
    guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("png failed: \(path)") }
    try! png.write(to: URL(fileURLWithPath: path))
    print("wrote \(path) \(cg.width)x\(cg.height)")
}

@main struct Render {
    @MainActor static func main() {
        let out = CommandLine.arguments.dropFirst().first ?? "."
        try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        // Sizes from the brandassets Contents.json: App Icon 400x240 @1x/@2x, App Store 1280x768 @1x.
        let sets: [(name: String, size: CGSize, scales: [CGFloat])] = [
            ("icon", CGSize(width: 400, height: 240), [1, 2]),
            ("store", CGSize(width: 1280, height: 768), [1]),
        ]
        for set in sets {
            for scale in set.scales {
                let suffix = scale == 1 ? "" : "@\(Int(scale))x"
                write(BackLayer(size: set.size), "\(out)/\(set.name)-back\(suffix).png", scale: scale, opaque: true)
                write(PlacedLayer(size: set.size, shape: KodeLabSquareShape(), color: Color(kodeLab: KodeLab.accent)),
                      "\(out)/\(set.name)-middle\(suffix).png", scale: scale)
                write(PlacedLayer(size: set.size, shape: KodeLabKShape(), color: Color(kodeLab: KodeLab.foreground), shadow: true),
                      "\(out)/\(set.name)-front\(suffix).png", scale: scale)
                write(Flat(size: set.size), "\(out)/\(set.name)-flat\(suffix).png", scale: scale, opaque: true)
            }
        }
        write(LaunchMark(side: 120), "\(out)/launch-mark.png", scale: 1)
        write(LaunchMark(side: 120), "\(out)/launch-mark@2x.png", scale: 2)
        write(SplashPreview(), "\(out)/splash.png", scale: 1, opaque: true)
    }
}
