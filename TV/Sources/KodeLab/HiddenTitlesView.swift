import SwiftUI

// KodeLab: Smarter Continue watching. Settings' list of titles hidden from Continue watching on this
// Apple TV, each with Show again. Nothing here touches watch progress.

struct HiddenTitlesView: View {
    @EnvironmentObject private var session: Session
    @ObservedObject private var store = ContinueStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let close: () -> Void

    private static let offWhite = Color(red: 239 / 255, green: 239 / 255, blue: 239 / 255)
    private static let still = CGSize(width: Theme.px(192), height: Theme.px(108))

    var body: some View {
        let hidden = store.hidden
        VStack(alignment: .leading, spacing: Theme.px(24)) {
            VStack(alignment: .leading, spacing: Theme.px(6)) {
                Text(L("Hidden from Continue watching"))
                    .font(Theme.font(Theme.xl3, .bold))
                    .foregroundStyle(Self.offWhite)
                Text(L("Titles you haven't played in %ld days. Your progress is kept, and playing one brings it back.",
                       KodeLabContinue.staleDays))
                    .font(Theme.font(Theme.sm))
                    .foregroundStyle(Theme.gray400)
            }
            .padding(.top, Theme.px(40))
            if hidden.isEmpty {
                VStack(spacing: Theme.px(12)) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: Theme.px(36), weight: .light))
                        .foregroundStyle(Theme.gray500)
                    Text(L("Nothing hidden right now."))
                        .font(Theme.font(Theme.base))
                        .foregroundStyle(Theme.gray400)
                    Button(L("Done"), action: close)
                        .buttonStyle(SoftPillStyle())
                        .padding(.top, Theme.px(8))
                }
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.px(120))
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.px(10)) {
                        ForEach(hidden) { item in
                            row(item)
                        }
                    }
                    .padding(.vertical, Theme.px(8))
                }
                .focusSection()
            }
        }
        .pagePadding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background.ignoresSafeArea())
        .onExitCommand(perform: close)
    }

    private func row(_ item: Item) -> some View {
        Button {
            if reduceMotion {
                store.showAgain(item.id)
            } else {
                withAnimation(.easeOut(duration: 0.25)) { store.showAgain(item.id) }
            }
        } label: {
            HStack(spacing: Theme.px(20)) {
                RemoteImage(url: session.client?.still(item, height: Int(Self.still.height * 2)))
                    .frame(width: Self.still.width, height: Self.still.height)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.px(8), style: .continuous))
                VStack(alignment: .leading, spacing: Theme.px(4)) {
                    Text(item.isEpisode ? (item.seriesName ?? item.name ?? "") : (item.name ?? ""))
                        .font(Theme.font(Theme.lg, .semibold))
                        .foregroundStyle(Self.offWhite)
                        .lineLimit(1)
                    let subtitle = item.isEpisode ? item.displayTitle : item.productionYear.map(String.init) ?? ""
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(Theme.font(Theme.sm))
                            .foregroundStyle(Theme.gray400)
                            .lineLimit(1)
                    }
                    if let days = daysSince(ContinueStore.lastPlayed(item), now: Date()) {
                        Text(L("Last watched %ld days ago", days))
                            .font(Theme.font(Theme.xs))
                            .foregroundStyle(Theme.gray500)
                    }
                }
                Spacer(minLength: Theme.px(16))
                ShowAgainLabel()
            }
            .padding(Theme.px(12))
        }
        .buttonStyle(RowStyle(radius: Theme.px(14)))
        .transition(.opacity)
    }
}

/// "Show again": a quiet capsule that turns off-white with near-black text when its row has focus.
private struct ShowAgainLabel: View {
    @Environment(\.isFocused) private var focused

    var body: some View {
        Label(L("Show again"), systemImage: "eye")
            .font(Theme.font(15, .semibold))
            .foregroundStyle(focused ? Color(red: 12 / 255, green: 12 / 255, blue: 12 / 255) : Theme.gray200)
            .padding(.horizontal, Theme.px(14))
            .frame(height: Theme.px(34))
            .background(Capsule().fill(focused ? Color(red: 239 / 255, green: 239 / 255, blue: 239 / 255) : Theme.gray800))
            .animation(.easeOut(duration: 0.15), value: focused)
    }
}
