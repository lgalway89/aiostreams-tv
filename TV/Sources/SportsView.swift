import SwiftUI

// LG build: the Sports tab, and its rows on Home. Its wording is in English only.

struct SportsView: View {
    @ObservedObject private var store = SportsStore.shared
    @State private var picked = SportsView.last
    @State private var choosing = false

    /// The section last open, kept until the app closes.
    private static var last: String?

    private static let empty = [
        "live": "Nothing is on right now.", "today": "No games today.", "week": "No games in the next six days.",
        "results": "No games finished in the last week.",
        "teams": "No games for your teams yet. Choose teams to follow them.",
    ]

    private var section: SportsSection? {
        let sections = store.board?.sections ?? []
        return sections.first { $0.id == picked } ?? sections.first { $0.count > 0 } ?? sections.first
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.px(28)) {
                PageTitle(text: "Sports")
                if let section {
                    controls(section)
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
        .task { await store.load() }
        .fullScreenCover(isPresented: $choosing) {
            ChooseTeamsPanel { choosing = false }.presentationBackground(.clear)
        }
    }

    private func controls(_ section: SportsSection) -> some View {
        VStack(alignment: .leading, spacing: Theme.px(16)) {
            HStack(spacing: Theme.px(8)) {
                ForEach(store.board?.sections ?? []) { item in
                    Button(item.count > 0 ? "\(item.name)  \(item.count)" : item.name) {
                        Self.last = item.id
                        picked = item.id
                    }
                    .buttonStyle(SoftPillStyle(selected: item.id == section.id))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .focusSection()
            HStack(spacing: Theme.px(8)) {
                Button { choosing = true } label: { Label("Teams and leagues", systemImage: "star") }
                    .buttonStyle(SoftPillStyle())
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

/// A titled row of games, on the Sports tab and on Home.
struct SportsRow: View {
    let title: String
    let events: [SportsEvent]
    var openSports: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.px(12)) {
            HStack {
                Text(title).css("media-row-title").font(Theme.font(Theme.xl, .semibold))
                Spacer()
                if let openSports {
                    Button(action: openSports) { Label("Sports", systemImage: "sportscourt") }.buttonStyle(SoftPillStyle())
                }
            }
            .pagePadding()
            .focusSection()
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

/// One game or session. Pressing it, or holding it, offers its teams and league.
struct MatchCard: View {
    let event: SportsEvent
    @State private var asking = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.px(8)) {
            Button { asking = true } label: { face }
                .buttonStyle(CardStyle())
                .contextMenu { choices }
                .confirmationDialog(event.title, isPresented: $asking, titleVisibility: .visible) {
                    choices
                    Button("Close", role: .cancel) {}
                } message: {
                    Text("\(event.league.name) · \(event.day), \(event.time) UK time")
                }
            VStack(alignment: .leading, spacing: Theme.px(2)) {
                Text(event.title).font(Theme.font(15, .semibold)).lineLimit(1)
                Text([event.league.name, event.session, "\(event.day), \(event.time)"].compactMap { $0 }.joined(separator: " · "))
                    .font(Theme.font(13)).foregroundStyle(Theme.gray400).lineLimit(1)
            }
            .padding(.horizontal, Theme.px(2))
            .frame(width: WideCard.size.width, alignment: .leading)
        }
        .css("match-card", ["data-status": event.status])
    }

    @ViewBuilder private var choices: some View {
        ForEach(event.teams) { team in
            Button(team.followed ? "Unfollow \(team.name)" : "Follow \(team.name)") { SportsStore.shared.follow(team) }
        }
        Button(event.league.pinned ? "Unpin \(event.league.name)" : "Pin \(event.league.name)") {
            SportsStore.shared.pin(event.league.id, on: !event.league.pinned)
        }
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
                    VStack(spacing: Theme.px(4)) {
                        Text(event.session ?? "").font(Theme.font(Theme.lg, .bold))
                        Text(event.title).font(Theme.font(Theme.sm)).foregroundStyle(Theme.gray400)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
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
        .overlay {
            if event.followed {
                RoundedRectangle(cornerRadius: Theme.px(8), style: .continuous).strokeBorder(Theme.brand500.opacity(0.6), lineWidth: Theme.px(1))
            }
        }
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
            HStack(spacing: Theme.px(4)) {
                if team.followed { Image(systemName: "star.fill").font(.system(size: Theme.px(10))).foregroundStyle(.yellow) }
                Text(team.short).font(Theme.font(Theme.sm, .semibold)).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Follow teams and pin leagues, a league at a time.
private struct ChooseTeamsPanel: View {
    @ObservedObject private var store = SportsStore.shared
    @State private var picked: String?
    let close: () -> Void

    private var league: SportsLeagueTeams? { store.leagues.first { $0.id == picked } ?? store.leagues.first }

    var body: some View {
        ZStack {
            Color.black.opacity(0.92).ignoresSafeArea()
            VStack(alignment: .leading, spacing: Theme.px(20)) {
                HStack {
                    VStack(alignment: .leading, spacing: Theme.px(4)) {
                        Text("Teams and leagues").font(Theme.font(Theme.xl2, .bold))
                        Text("Followed teams come first everywhere. Pinned leagues come next, in the order you pin them.")
                            .font(Theme.font(Theme.sm)).foregroundStyle(Theme.gray400)
                    }
                    Spacer()
                    Button("Done", action: close).buttonStyle(SoftPillStyle())
                }
                .focusSection()
                if let league {
                    HStack(spacing: Theme.px(8)) {
                        ForEach(store.leagues) { item in
                            Button(item.name) { picked = item.id }.buttonStyle(SoftPillStyle(selected: item.id == league.id))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .focusSection()
                    Button { store.pin(league.id, on: !league.pinned) } label: {
                        Label(league.pinned ? "\(league.name) is pinned" : "Pin \(league.name)", systemImage: league.pinned ? "pin.fill" : "pin")
                    }
                    .buttonStyle(SoftPillStyle(selected: league.pinned))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .focusSection()
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.px(10)), count: 4), spacing: Theme.px(10)) {
                            ForEach(league.teams) { team in
                                Button { store.follow(team) } label: {
                                    HStack(spacing: Theme.px(8)) {
                                        Image(systemName: team.followed ? "star.fill" : "star")
                                            .foregroundStyle(team.followed ? Color.yellow : Theme.gray400)
                                        Text(team.name).lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .font(Theme.font(Theme.sm, .medium))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, Theme.px(12))
                                    .frame(height: Theme.px(44))
                                }
                                .buttonStyle(RowStyle(radius: Theme.px(10)))
                            }
                        }
                        .padding(Theme.px(8))
                        if league.teams.isEmpty {
                            Text("No teams to follow here.").font(Theme.font(Theme.base)).foregroundStyle(Theme.gray400)
                        }
                    }
                    .focusSection()
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(Theme.px(48))
            .foregroundStyle(.white)
        }
        .task { await store.loadTeams() }
        .onExitCommand(perform: close)
    }
}
