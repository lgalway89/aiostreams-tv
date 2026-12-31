import SwiftUI

// KodeLab: Crystal glass Streaming Services tiles ("Crystal + colour glow").
// Clear glass over the real page, a thick-lens dark rim band, a diagonal specular, a bright
// hairline rim, the brand wordmark, and a small soft brand-colour glow behind the name.
// Platform-neutral apart from the button style at the bottom, so it also renders on a Mac.

/// The card clip and focus ring radius the poster cards use (Theme.px(8)), so the ring hugs the glass.
let crystalRadius: CGFloat = 12

struct CrystalServiceTile: View {
    let style: ServiceStyle
    /// A stand-in for what the glass sees behind it, for renders off the TV only. Nil on the TV,
    /// where the glass refracts the real page.
    var backdrop: AnyView? = nil
    /// Focus for renders off the TV; on the TV the button's focus drives it.
    var focusedOverride: Bool? = nil

    @Environment(\.isFocused) private var isFocused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    /// Counts focus arrivals; each one plays the light sweep once.
    @State private var sweeps = 0

    private var focused: Bool { focusedOverride ?? isFocused }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: crystalRadius, style: .continuous) }
    private var brand: Color { crystalColor(style.hex) }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            // The concept's tile is 380 × 214; everything scales from it.
            let unit = max(min(size.height / 214, size.width / 380), 0.3)
            ZStack {
                glow(size)
                // Rim band, specular and wordmark are still between focus changes: drawn once
                // into one layer, so scrolling only moves a texture.
                ZStack {
                    edgeBand(unit)
                    specular
                    wordmark(unit)
                }
                .frame(width: size.width, height: size.height)
                .drawingGroup()
                sweep(size, unit)
            }
            .frame(width: size.width, height: size.height)
            .background { base(unit) }
            .clipShape(shape)
            .overlay(rim(unit))
        }
        .animation(.easeOut(duration: 0.25), value: focused)
        .onChange(of: focused) { _, on in
            if on && !reduceMotion { sweeps += 1 }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(style.display))
    }

    // MARK: Layers

    /// The glass: the page behind, refracted and lightly smoked. Solid under Reduce Transparency.
    @ViewBuilder private func base(_ unit: CGFloat) -> some View {
        if reduceTransparency {
            crystalColor(0x161616)
        } else if let backdrop {
            backdrop
                .scaleEffect(1.18)
                .blur(radius: 3 * unit)
                .brightness(focused ? 0.12 : 0.08)
                .saturation(1.2)
                .overlay(Color.black.opacity(0.18))
        } else if #available(tvOS 26, macOS 26, iOS 26, *) {
            // The system's clear Liquid Glass: it bends and blurs the page behind on its own.
            shape.fill(Color.black.opacity(focused ? 0.12 : 0.18)).glassEffect(.clear, in: shape)
        } else {
            shape.fill(.ultraThinMaterial)
                .overlay(shape.fill(Color.black.opacity(focused ? 0.12 : 0.18)))
        }
    }

    /// A small soft splash of the brand colour low behind the name: a gradient, not a blur,
    /// shaped like the concept's blurred 62% × 42% ellipse.
    private func glow(_ size: CGSize) -> some View {
        EllipticalGradient(
            stops: [
                .init(color: brand.opacity(0.85), location: 0),
                .init(color: brand.opacity(0.6), location: 0.3),
                .init(color: brand.opacity(0.28), location: 0.6),
                .init(color: brand.opacity(0.08), location: 0.82),
                .init(color: brand.opacity(0), location: 1),
            ],
            center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
        )
        .frame(width: size.width * 0.8, height: size.height * 0.78)
        .offset(y: size.height * 0.1)
        .opacity((focused ? 0.85 : 0.65) * serviceGlowStrength(style.hex))
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
    }

    /// Thick-lens edges: a darker band just inside the rim.
    private func edgeBand(_ unit: CGFloat) -> some View {
        shape.fill(Color.black.opacity(0.0001).shadow(.inner(color: .black.opacity(0.5), radius: 12 * unit)))
    }

    /// The diagonal top-left highlight.
    private var specular: some View {
        LinearGradient(
            stops: [.init(color: .white.opacity(focused ? 0.35 : 0.24), location: 0),
                    .init(color: .white.opacity(0), location: 0.35)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    private func wordmark(_ unit: CGFloat) -> some View {
        Text(serviceWordmark(style))
            .font(.system(size: 54 * unit, weight: crystalWeight(style.weight)))
            .tracking(serviceTracking(style) * unit)
            .foregroundStyle(brand)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(.horizontal, 24 * unit)
            .shadow(color: .black.opacity(0.9), radius: 6 * unit)
            .shadow(color: brand.opacity(focused ? 0.8 : 0.3), radius: 16 * unit)
    }

    /// One pass of light across the glass each time it takes focus; never repeats.
    private func sweep(_ size: CGSize, _ unit: CGFloat) -> some View {
        let travel = size.width / 2 + 90 * unit
        return LinearGradient(colors: [.clear, .white.opacity(0.35), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(width: 60 * unit, height: size.height * 1.6)
            .rotationEffect(.degrees(20))
            .keyframeAnimator(initialValue: CGFloat(1), trigger: sweeps) { content, position in
                content.offset(x: position * travel)
            } keyframes: { _ in
                LinearKeyframe(CGFloat(-1), duration: 0)
                CubicKeyframe(CGFloat(1), duration: 0.9)
            }
            .allowsHitTesting(false)
    }

    /// The bright gradient hairline round the glass.
    private func rim(_ unit: CGFloat) -> some View {
        shape.strokeBorder(
            LinearGradient(colors: [.white.opacity(focused ? 1 : 0.85), .white.opacity(0.2), .white.opacity(focused ? 0.7 : 0.55)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            lineWidth: max(2 * unit, 1.5)
        )
    }
}

func crystalColor(_ hex: UInt32) -> Color {
    Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
}

func crystalWeight(_ name: String) -> Font.Weight {
    switch name {
    case "heavy": return .heavy
    case "black": return .black
    default: return .bold
    }
}

#if os(tvOS)
/// The poster cards' own CardStyle; a Crystal tile also takes the system's focus lift, with
/// parallax tilt and a moving specular from the remote's touch surface, ring and all. Off
/// under Reduce Motion. Every other card is CardStyle exactly as before.
struct KodeLabCardStyle: ButtonStyle {
    var crystal = false

    func makeBody(configuration: Configuration) -> some View {
        if crystal {
            CrystalLift { CardStyle(radius: crystalRadius).makeBody(configuration: configuration) }
        } else {
            CardStyle().makeBody(configuration: configuration)
        }
    }
}

private struct CrystalLift<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: crystalRadius, style: .continuous))
            .hoverEffect(.highlight, isEnabled: !reduceMotion)
    }
}
#endif
