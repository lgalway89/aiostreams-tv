import CoreImage
import ImageIO
import SwiftUI
import UIKit

// KodeLab: glass home. The shared glass look, the page colour taken from the title on show, and the
// streaming services bar. Glass here is flat see-through white over the page's own colour, not a live
// blur, so it costs the Apple TV next to nothing. Solid under Reduce Transparency.

enum GlassHome {
    // In the Mac app's proportions, except that nothing you read goes under about 21 points, for the couch.
    static let railHeight: CGFloat = 120
    static let railBottom: CGFloat = 34
    static let radius: CGFloat = 24
    static let tileRadius: CGFloat = 15
    static let gap: CGFloat = 10
    static let tilesShown: CGFloat = 9
    /// How much of the first row shows under the hero.
    static let peek: CGFloat = 140

    /// The menu across the top is part of this look. Turned on once; Settings can still change it.
    static func prepare() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "kodelab.glassHome.v1") else { return }
        defaults.set("top", forKey: "interface.tvNavigation")
        defaults.set(true, forKey: "kodelab.glassHome.v1")
    }
}

/// See-through glass in any shape: a faint white fill and a hairline rim.
struct GlassPane<S: InsettableShape>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S
    var fill = 0.07
    var rim = 0.14

    var body: some View {
        shape.fill(reduceTransparency ? Color(white: 0.13) : Color.white.opacity(fill))
            .overlay(shape.strokeBorder(.white.opacity(rim), lineWidth: 1.5))
    }
}

/// The menu's glass, which lies over moving art and so blurs what is behind it.
struct GlassBar<S: InsettableShape>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S

    var body: some View {
        Group {
            if reduceTransparency {
                shape.fill(Color(white: 0.11))
            } else {
                shape.fill(.ultraThinMaterial).overlay(shape.fill(Color(red: 18 / 255, green: 20 / 255, blue: 28 / 255).opacity(0.3)))
            }
        }
        .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.28), radius: 20, y: 8)
    }
}

/// A glass pill or circle that turns solid white with dark text under focus.
struct GlassPillStyle: ButtonStyle {
    var circle = false
    /// The main action, white at rest too.
    var solid = false
    var height: CGFloat = 54
    var size: CGFloat = 23

    func makeBody(configuration: Configuration) -> some View {
        GlassPill(configuration: configuration, circle: circle, solid: solid, height: height, size: size)
    }
}

private struct GlassPill: View {
    let configuration: ButtonStyleConfiguration
    let circle: Bool
    let solid: Bool
    let height: CGFloat
    let size: CGFloat
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .font(.system(size: size, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(focused || solid ? Color.black : Color.white)
            .padding(.horizontal, circle ? 0 : height * 0.42)
            .frame(width: circle ? height : nil, height: height)
            .background {
                if focused || solid { Capsule().fill(.white) } else { GlassPane(shape: Capsule(), fill: 0.09) }
            }
            // The white main button needs its own mark for focus.
            .overlay {
                if focused && solid { Capsule().strokeBorder(.white, lineWidth: 3).padding(-7) }
            }
            .scaleEffect(reduceMotion ? 1 : configuration.isPressed ? 0.97 : focused ? 1.06 : 1)
            .shadow(color: .black.opacity(focused ? 0.4 : 0), radius: 18, y: 10)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: focused)
    }
}

// MARK: - Service tiles

/// A service's white logo, or its name in white where there is no logo file.
struct ServiceMark: View {
    let style: ServiceStyle
    let size: CGSize
    /// The collection's own logo on the server, drawn in white; the typed name until it's here, or without one.
    var logo: URL? = nil

    var body: some View {
        if let asset = serviceLogoAsset(style), let image = UIImage(named: asset) {
            let box = serviceLogoBox(aspect: image.size.width / max(image.size.height, 1))
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: size.width * box.width, maxHeight: size.height * box.height)
        } else if let logo {
            AsyncImage(url: logo) { phase in
                if case .success(let image) = phase {
                    image.resizable().renderingMode(.template).interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .foregroundStyle(.white)
                        .frame(maxWidth: size.width * 0.6, maxHeight: size.height * 0.44)
                } else {
                    wordmark
                }
            }
        } else {
            wordmark
        }
    }

    private var wordmark: some View {
        Text(serviceWordmark(style))
            .font(.system(size: size.height * 0.24, weight: crystalWeight(style.weight)))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, size.width * 0.1)
    }
}

/// A flat see-through tile with a white logo. Under focus it brightens, takes a white rim, and a small
/// glow in the service's colour comes up behind the logo.
struct GlassServiceTile: View {
    let style: ServiceStyle
    var radius: CGFloat = GlassHome.tileRadius
    var logo: URL? = nil
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                shape.fill(reduceTransparency ? Color(white: focused ? 0.24 : 0.15) : Color.white.opacity(focused ? 0.17 : 0.06))
                EllipticalGradient(
                    colors: [crystalColor(style.hex).opacity(0.8), crystalColor(style.hex).opacity(0.35), crystalColor(style.hex).opacity(0)],
                    center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
                )
                .frame(width: size.width * 0.85, height: size.height * 0.8)
                .offset(y: size.height * 0.16)
                .opacity(focused ? serviceGlowStrength(style.hex) : 0)
                ServiceMark(style: style, size: size, logo: logo)
                    .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
            }
            .frame(width: size.width, height: size.height)
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(focused ? 0.85 : 0.08), lineWidth: focused ? 2.5 : 1))
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: focused)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(style.display))
    }
}

/// One long glass panel of streaming services, nine at a time, the rest scrolling sideways.
struct GlassServicesBar: View {
    @EnvironmentObject private var session: Session
    let services: [Item]
    let width: CGFloat
    /// Told when focus comes to a tile, by its folder, and when it leaves.
    var focused: (String, Bool) -> Void = { _, _ in }

    private var tile: CGSize {
        let room = width - GlassHome.gap * 2 - GlassHome.gap * (GlassHome.tilesShown - 1)
        return CGSize(width: room / GlassHome.tilesShown, height: GlassHome.railHeight - GlassHome.gap * 2)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: GlassHome.radius, style: .continuous)
        ScrollView(.horizontal) {
            LazyHStack(spacing: GlassHome.gap) {
                ForEach(services) { item in
                    NavigationLink(value: Route.library(item)) {
                        Group {
                            if let style = serviceStyle(for: item.name) {
                                GlassServiceTile(style: style, logo: session.client?.logo(item, width: 480))
                            } else {
                                // A folder that isn't a known service keeps its own art.
                                RemoteImage(url: session.client?.card(item, shape: .landscape, height: Int(tile.height * 2)))
                                    .clipShape(RoundedRectangle(cornerRadius: GlassHome.tileRadius, style: .continuous))
                                    .accessibilityLabel(Text(item.name ?? ""))
                            }
                        }
                        .frame(width: tile.width, height: tile.height)
                    }
                    .buttonStyle(ServiceBarStyle(rim: serviceStyle(for: item.name) == nil) { focused(item.id, $0) })
                    .onDisappear { focused(item.id, false) }
                }
            }
            .padding(GlassHome.gap)
        }
        .frame(width: width, height: GlassHome.railHeight)
        .background(GlassPane(shape: shape, fill: 0.055))
        .clipShape(shape)
        .focusSection()
        .css("kodelab-services")
    }
}

private struct ServiceBarStyle: ButtonStyle {
    /// Draws the focus rim, for a folder with its own art; a service's tile has its own.
    let rim: Bool
    let moved: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        ServiceBarLift(configuration: configuration, rim: rim, moved: moved)
    }
}

private struct ServiceBarLift: View {
    let configuration: ButtonStyleConfiguration
    let rim: Bool
    let moved: (Bool) -> Void
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .overlay {
                if rim && focused {
                    RoundedRectangle(cornerRadius: GlassHome.tileRadius, style: .continuous).strokeBorder(.white.opacity(0.85), lineWidth: 2.5)
                }
            }
            // As far as the panel's own padding allows, so the lifted tile is never cut off.
            .scaleEffect(reduceMotion ? 1 : configuration.isPressed ? 1.02 : focused ? 1.07 : 1)
            .offset(y: focused && !reduceMotion ? -2 : 0)
            .shadow(color: .black.opacity(focused ? 0.35 : 0), radius: 12, y: 6)
            .zIndex(focused ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: focused)
            .onChange(of: focused) { _, on in moved(on) }
    }
}

// MARK: - Page colour

/// Turns a title's art into a small soft picture of its colours, once per title. The page stretches
/// that picture over the screen, so no large blur ever runs while the page moves.
@MainActor
final class GlassWash: ObservableObject {
    struct Layer: Identifiable {
        let id: Int
        let image: UIImage
    }

    /// The colour on show, and the one it is fading in over.
    @Published private(set) var layers: [Layer] = []
    private var current: URL?
    private var next = 0
    private let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.countLimit = 40
        return cache
    }()

    static let fade = 1.0

    func show(_ url: URL?, animated: Bool) async {
        guard let url, url != current else { return }
        var image = cache.object(forKey: url as NSURL)
        if image == nil {
            guard let (data, _) = try? await URLSession.shared.data(from: url), !Task.isCancelled else { return }
            image = await Task.detached(priority: .utility) { Self.colours(of: data) }.value
            if let image { cache.setObject(image, forKey: url as NSURL) }
        }
        guard let image, !Task.isCancelled else { return }
        current = url
        next += 1
        let layer = Layer(id: next, image: image)
        guard animated, !layers.isEmpty else { layers = [layer]; return }
        withAnimation(.easeInOut(duration: Self.fade)) { layers.append(layer) }
        // The colour beneath goes once it is fully covered.
        Task {
            try? await Task.sleep(for: .seconds(Self.fade + 0.2))
            if let at = layers.firstIndex(where: { $0.id == layer.id }), at > 0 { layers.removeFirst(at) }
        }
    }

    private nonisolated static let context = CIContext(options: [.cacheIntermediates: false])

    /// How bright the page's colour may be on average, from 0 to 1.
    private nonisolated static let brightest: CGFloat = 0.3

    /// The average brightness of a picture, from 0 to 1.
    private nonisolated static func brightness(of image: CGImage) -> CGFloat {
        var pixel: [UInt8] = [0, 0, 0, 0]
        guard let one = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        one.interpolationQuality = .medium
        one.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (0.2126 * CGFloat(pixel[0]) + 0.7152 * CGFloat(pixel[1]) + 0.0722 * CGFloat(pixel[2])) / 255
    }

    nonisolated static func colours(of data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let small = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceThumbnailMaxPixelSize: 192,
              ] as CFDictionary) else { return nil }
        let art = CIImage(cgImage: small)
        let extent = art.extent
        let vivid = art.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.25])
        func soft(_ share: CGFloat) -> CGImage? {
            let blurred = vivid.clampedToExtent().applyingGaussianBlur(sigma: extent.width * share)
            // The middle of it, as the page shows the art a little larger than itself.
            let middle = extent.insetBy(dx: extent.width * 0.115, dy: extent.height * 0.115).integral
            return context.createCGImage(blurred, from: middle)
        }
        guard let wide = soft(150 / 1920), let near = soft(100 / 1920) else { return nil }
        let size = CGSize(width: 192, height: 108)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let rect = CGRect(origin: .zero, size: size)
            UIColor(white: 10 / 255, alpha: 1).setFill()
            renderer.fill(rect)
            UIImage(cgImage: wide).draw(in: rect, blendMode: .normal, alpha: 0.5)
            // Strongest at the top, gone by the bottom.
            let rows = 54
            for row in 0..<rows {
                let band = CGRect(x: 0, y: CGFloat(row) * 2, width: size.width, height: 2)
                renderer.cgContext.saveGState()
                renderer.cgContext.clip(to: band)
                UIImage(cgImage: near).draw(in: rect, blendMode: .normal, alpha: 0.8 * (1 - CGFloat(row) / CGFloat(rows)))
                renderer.cgContext.restoreGState()
            }
            // Bright art is dimmed further, so white text always reads on it.
            let dim = max(0.28, 1 - brightest / max(brightness(of: near), 0.01))
            UIColor(red: 7 / 255, green: 7 / 255, blue: 9 / 255, alpha: dim).setFill()
            UIBezierPath(rect: rect).fill(with: .normal, alpha: 1)
        }
    }
}
