import SwiftUI

// LG build: the Sports tab, and its rows on Home. Its wording is in English only.

struct SportsView: View {
    @ObservedObject private var store = SportsStore.shared
    @State private var picked = SportsView.last

    /// The section last open, kept until the app closes.
    private static var last: String?

    private static let empty = [
        "live": "Nothing is on right now.", "today": "No games today.", "week": "No games in the next six days.",
        "results": "No games finished in the last week.",
    ]

    /// Sections of the app's own, after the service's: there whether or not it answers.
    private static let own = [ChannelGroup(id: "channels", name: "Channels"), ChannelGroup(id: "replays", name: "Replays")]
    private var own: String? { Self.own.first { $0.id == picked }?.id }

    private var section: SportsSection? {
        let sections = store.board?.sections ?? []
        return sections.first { $0.id == picked } ?? sections.first { $0.count > 0 } ?? sections.first
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.px(28)) {
                PageTitle(text: "Sports")
                controls
                if own == "channels" {
                    SportsChannels()
                } else if own == "replays" {
                    SportsReplays()
                } else if let section {
                    ForEach(section.groups, id: \.title) { group in
                        SportsRow(title: group.title, events: group.events)
                    }
                    if section.groups.isEmpty {
                        Text(Self.empty[section.id] ?? "Nothing here.")
                            .font(Theme.font(Theme.base)).foregroundStyle(Theme.gray400).pagePadding()
                    }
                    if let problems {
                        Text(problems).font(Theme.font(Theme.sm)).foregroundStyle(Theme.gray400).pagePadding()
                    }
                } else if store.failed {
                    VStack(alignment: .leading, spacing: Theme.px(16)) {
                        Text("Can't reach the sports service. Away from home, connect Tailscale first.")
                            .font(Theme.font(Theme.base)).foregroundStyle(Theme.gray400)
                        Button("Try again") { Task { await store.load() } }.buttonStyle(SoftPillStyle())
                    }
                    .pagePadding()
                } else {
                    // Something for focus to rest on until the first answer.
                    ProgressView().frame(maxWidth: .infinity).padding(.top, Theme.px(120)).focusable()
                }
            }
            .padding(.bottom, Theme.px(64))
        }
        .edgeToEdge()
        .css("sports")
        .watchesGames()
        .task { await store.load() }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: Theme.px(16)) {
            HStack(spacing: Theme.px(8)) {
                ForEach(store.board?.sections ?? []) { item in
                    Button(item.count > 0 ? "\(item.name)  \(item.count)" : item.name) {
                        Self.last = item.id
                        picked = item.id
                    }
                    .buttonStyle(SoftPillStyle(selected: own == nil && item.id == section?.id))
                }
                ForEach(Self.own) { item in
                    Button(item.name) {
                        Self.last = item.id
                        picked = item.id
                    }
                    .buttonStyle(SoftPillStyle(selected: item.id == own))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()
            HStack(spacing: Theme.px(8)) {
                let shown = store.board?.profile.showScores == true
                Button { store.showScores(!shown) } label: {
                    Label(shown ? "Scores shown" : "Scores hidden", systemImage: shown ? "eye" : "eye.slash")
                }
                .buttonStyle(SoftPillStyle(selected: shown))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()
        }
        .pagePadding()
    }

    private var problems: String? {
        let failing = (store.board?.sources ?? []).filter { !$0.ok }.map { source in
            let name = source.id.hasPrefix("football-data") ? "football-data.org" : source.id == "f1" ? "Formula 1" : "the cups source"
            return "\(name) \(source.message ?? "failed")"
        }
        guard !failing.isEmpty else { return nil }
        return "Some fixtures may be missing or out of date: " + Set(failing).sorted().joined(separator: "; ") + "."
    }
}

/// A titled row of games.
struct SportsRow: View {
    let title: String
    let events: [SportsEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.px(12)) {
            Text(title).css("media-row-title").font(Theme.font(Theme.xl, .semibold)).pagePadding()
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: Theme.px(16)) {
                    ForEach(events) { MatchCard(event: $0) }
                }
                .pagePadding()
                .padding(.vertical, Theme.px(8))
            }
            .edgeToEdge()
        }
        .focusSection()
        .css("media-row", ["data-row": "sports", "data-shape": "wide"])
    }
}

/// One game or session. Pressing it plays the channel showing it; holding it offers the channels.
struct MatchCard: View {
    let event: SportsEvent
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var watcher: GameWatcher

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.px(8)) {
            Button { watcher.watch(event, list: false, session: session) } label: { face }
                .buttonStyle(CardStyle())
                .contextMenu {
                    Button { watcher.watch(event, list: false, session: session) } label: { Label("Watch", systemImage: "play.fill") }
                    Button { watcher.watch(event, list: true, session: session) } label: { Label("Choose channel", systemImage: "list.bullet") }
                }
            VStack(alignment: .leading, spacing: Theme.px(2)) {
                Text(event.title).font(Theme.font(15, .semibold)).lineLimit(1)
                Text([event.league.name, event.session == event.league.name ? nil : event.session, "\(event.day), \(event.time)"].compactMap { $0 }.joined(separator: " · "))
                    .font(Theme.font(13)).foregroundStyle(Theme.gray400).lineLimit(1)
            }
            .padding(.horizontal, Theme.px(2))
            .frame(width: WideCard.size.width, alignment: .leading)
        }
        .css("match-card", ["data-status": event.status])
    }

    private var face: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Theme.gray800, Theme.gray900], startPoint: .topLeading, endPoint: .bottomTrailing)
            HStack(spacing: Theme.px(8)) {
                if let home = event.home, let away = event.away {
                    side(home)
                    middle
                    side(away)
                } else {
                    OccasionFace(event: event)
                }
            }
            .padding(.horizontal, Theme.px(12))
            .padding(.top, Theme.px(18))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(event.statusText)
                .font(Theme.font(Theme.xs, .semibold))
                .padding(.horizontal, Theme.px(8))
                .padding(.vertical, Theme.px(3))
                .background(Capsule().fill(event.status == "live" ? Color.red.opacity(0.85) : Color.black.opacity(0.6)))
                .padding(Theme.px(8))
        }
        .foregroundStyle(.white)
        .frame(width: WideCard.size.width, height: WideCard.size.height)
        .clipShape(RoundedRectangle(cornerRadius: Theme.px(8), style: .continuous))
    }

    @ViewBuilder private var middle: some View {
        if let score = event.score {
            Text(verbatim: "\(score.home)–\(score.away)").font(Theme.font(Theme.xl2, .bold)).monospacedDigit().fixedSize()
        } else {
            Text(event.status == "scheduled" ? event.time : "v").font(Theme.font(Theme.lg, .bold)).monospacedDigit().fixedSize()
        }
    }

    private func side(_ team: SportsTeam) -> some View {
        VStack(spacing: Theme.px(8)) {
            AsyncImage(url: team.crest.flatMap(URL.init(string:))) { phase in
                if case .success(let image) = phase {
                    image.resizable().aspectRatio(contentMode: .fit)
                } else {
                    Circle().fill(.white.opacity(0.1))
                        .overlay { Text(team.short.prefix(3).uppercased()).font(Theme.font(Theme.sm, .bold)) }
                }
            }
            .frame(width: Theme.px(56), height: Theme.px(56))
            Text(team.short).font(Theme.font(Theme.sm, .semibold)).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

/// An event without two sides: its logo, or what it is in words.
private struct OccasionFace: View {
    let event: SportsEvent
    @State private var logo: UIImage?

    var body: some View {
        Group {
            if let logo {
                Image(uiImage: logo)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: Theme.px(190), maxHeight: Theme.px(80))
                    .padding(.bottom, Theme.px(14))
            } else {
                VStack(spacing: Theme.px(4)) {
                    Text(event.session ?? "").font(Theme.font(Theme.lg, .bold))
                    Text(event.title).font(Theme.font(Theme.sm)).foregroundStyle(Theme.gray400)
                }
                .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .task(id: event.logo) {
            guard let path = event.logo else { logo = nil; return }
            logo = await SportsStore.shared.logo(path)
        }
    }
}
