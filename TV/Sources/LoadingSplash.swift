import SwiftUI

/// What the web app's player shows until a title's first picture: its backdrop dimmed, its logo
/// (or its name where it has none), the episode under it, and a thin bar running to and fro.
struct LoadingSplash: View {
    @EnvironmentObject private var session: Session
    let item: Item

    private var line: String? {
        if item.isEpisode { return item.displayTitle }
        return item.productionYear.map(String.init)
    }

    // KodeLab: branding. The title's name, then its episode or year, only what the item has.
    private var titleLine: String {
        let name = item.isEpisode ? (item.seriesName ?? item.displayTitle) : (item.name ?? "")
        return [name, line ?? ""].filter { !$0.isEmpty }.reduce(into: [String]()) { parts, part in
            if !parts.contains(part) { parts.append(part) }
        }.joined(separator: " · ")
    }

    var body: some View {
        ZStack {
            Color.black
            RemoteImage(url: session.client?.backdrop(item, height: 1080))
                .css("player-cover-image")
                .opacity(0.3)
            VStack(spacing: Theme.px(24)) {
                // KodeLab: branding. The K mark and wordmark in place of the title's logo; the
                // title (and episode or year) stays as one quiet line beneath it.
                KodeLabSplashLockup()
                    .css("player-cover-logo")
                if !titleLine.isEmpty {
                    Text(titleLine)
                        .css("player-cover-detail")
                        .font(Theme.font(Theme.lg, .medium))
                        .foregroundStyle(Color(kodeLab: KodeLab.foreground).opacity(0.7))
                        .lineLimit(1)
                        .padding(.top, Theme.px(4))
                }
                LoadingBar()
                    .css("player-cover-bar")
                    .padding(.top, Theme.px(12))
            }
            .padding(.horizontal, Theme.px(80))
        }
        .ignoresSafeArea()
        .css("player-cover")
    }

    @ViewBuilder private var logo: some View {
        let name = item.isEpisode ? (item.seriesName ?? item.displayTitle) : (item.name ?? "")
        if let url = session.client?.logo(item, width: 1000) {
            AsyncImage(url: url) { phase in
                if case .success(let image) = phase {
                    image.resizable().aspectRatio(contentMode: .fit)
                } else {
                    Color.clear
                }
            }
            .frame(maxWidth: Theme.px(420), maxHeight: Theme.px(180))
            .css("player-cover-logo")
        } else {
            Text(name)
                .css("player-cover-title")
                .font(Theme.font(Theme.xl3 * 1.5, .bold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
    }
}

/// A thin track with a short piece sliding along it and back: loading with no measure.
struct LoadingBar: View {
    private let width = Theme.px(140)
    @State private var along = false

    var body: some View {
        let piece = width / 6
        Capsule()
            .fill(.white.opacity(0.2))
            .frame(width: width, height: Theme.px(2))
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(.white)
                    .frame(width: piece, height: Theme.px(2))
                    .offset(x: along ? width - piece : 0)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { along = true }
            }
    }
}
