import SwiftUI

// KodeLab: branding. The loading splash's lockup: one fade and scale-in (0.6 s), then the red
// square pulses gently at most twice (KodeLab.splashPulses) and rests. No loop. Static under
// Reduce Motion.
struct KodeLabSplashLockup: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var pulse = false

    var body: some View {
        KodeLabLockup(markHeight: Theme.px(56), squareScale: pulse ? 1.14 : 1)
            .opacity(shown || reduceMotion ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.94)
            .task {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.6)) { shown = true }
                try? await Task.sleep(for: .milliseconds(650))
                for _ in 0..<KodeLab.splashPulses(reduceMotion: reduceMotion) {
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeInOut(duration: 0.32)) { pulse = true }
                    try? await Task.sleep(for: .milliseconds(340))
                    withAnimation(.easeInOut(duration: 0.42)) { pulse = false }
                    try? await Task.sleep(for: .milliseconds(560))
                }
            }
    }
}

/// The top bar's and rail's brand: the K mark, as tall as the logo it stands in for.
struct KodeLabNavMark: View {
    var height: CGFloat

    var body: some View {
        KodeLabMark(height: height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "AIOStreams"))
    }
}
