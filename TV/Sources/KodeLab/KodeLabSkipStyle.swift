import SwiftUI

// KodeLab: auto skip intro and recap. The player's Skip button: a dark glass capsule with an
// off-white label; focused, an off-white fill with black text, lifted to 1.06 with a soft shadow.
// Reduce Transparency swaps the glass for a solid #161616 fill; Reduce Motion drops the animation.
struct KodeLabSkipStyle: ButtonStyle {
    fileprivate static let offWhite = Color(red: 0xef / 255, green: 0xef / 255, blue: 0xef / 255)
    fileprivate static let solid = Color(red: 0x16 / 255, green: 0x16 / 255, blue: 0x16 / 255)

    func makeBody(configuration: Configuration) -> some View {
        Inner(label: configuration.label, pressed: configuration.isPressed)
    }

    private struct Inner<Label: View>: View {
        @Environment(\.isFocused) private var focused
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
        let label: Label
        let pressed: Bool

        var body: some View {
            label
                .font(Theme.font(Theme.base, .semibold))
                .labelStyle(.titleAndIcon)
                .foregroundStyle(focused ? Color.black : KodeLabSkipStyle.offWhite)
                .padding(.horizontal, Theme.px(22))
                .frame(height: Theme.px(48))
                .background { surface }
                .overlay {
                    Capsule().strokeBorder(KodeLabSkipStyle.offWhite.opacity(focused ? 0 : 0.28), lineWidth: Theme.px(1))
                }
                .clipShape(Capsule())
                .shadow(color: .black.opacity(focused ? 0.45 : 0), radius: Theme.px(focused ? 18 : 0), y: Theme.px(focused ? 8 : 0))
                .scaleEffect(focused ? (pressed ? 1.02 : 1.06) : 1)
                .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.82), value: focused)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: pressed)
        }

        @ViewBuilder
        private var surface: some View {
            if focused {
                Capsule().fill(KodeLabSkipStyle.offWhite)
            } else if reduceTransparency {
                Capsule().fill(KodeLabSkipStyle.solid)
            } else {
                // One blur, inside the capsule only, darkened so the label reads over bright video.
                Capsule().fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(Color.black.opacity(0.38)))
                    .environment(\.colorScheme, .dark)
            }
        }
    }
}
