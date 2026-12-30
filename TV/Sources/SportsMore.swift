import SwiftUI

// LG build: the Sports tab's channels and replays, which Home leaves to it. English only.

/// The sports addon's catalogs of highlights and replays, by the names it gives them.
func isSportsView(_ view: Item) -> Bool {
    (view.name ?? "").range(of: #"\bhighlights\b\s*·|\bfull replay\b|\b(replays|recaps)\s*$"#,
                            options: [.regularExpression, .caseInsensitive]) != nil
}

/// Live TV's channels, a row for each of their groups.
struct SportsChannels: View {
    private struct Row: Identifiable, Equatable {
        let id: String
        let name: String
        var channels: [Item]
    }

    @EnvironmentObject private var session: Session
    @EnvironmentObject private var watcher: GameWatcher
    @Environment(\.openPlace) private var openPlace
    @State private var rows: [Row] = []
    @State private var loaded = false

    var body: some View {
        LazyVStack(alignment: .leading, spacing: Theme.px(28)) {
            Button { openPlace(.live) } label: { Label("Full guide", systemImage: "play.tv") }
                .buttonStyle(SoftPillStyle())
                .pagePadding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .focusSection()
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: Theme.px(12)) {
                    Text(row.name).css("media-row-title").font(Theme.font(Theme.xl, .semibold)).pagePadding()
                    ScrollView(.horizontal) {
                        LazyHStack(alignment: .top, spacing: Theme.px(16)) {
                            ForEach(row.channels) { channel in
                                ChannelCard(channel: channel, airing: nil, choose: { watcher.play(channel, mode: .list) }) {
                                    watcher.play(channel, mode: .straight)
                                }
                            }
                        }
                        .pagePadding()
                        .padding(.vertical, Theme.px(8))
                    }
                    .edgeToEdge()
                }
                .focusSection()
                .css("media-row", ["data-row": "sports-channels", "data-shape": "wide"])
            }
            if !loaded {
                ProgressView().frame(maxWidth: .infinity).padding(.top, Theme.px(80))
            } else if rows.isEmpty {
                Text("No channels.").font(Theme.font(Theme.base)).foregroundStyle(Theme.gray400).pagePadding()
            }
        }
        .task {
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(120))
            }
        }
    }

    private func load() async {
        guard let client = session.client, let userId = session.userId else { return }
        let views: ItemsResult? = try? await client.get("/UserViews", ["userId": userId])
        var groups: [ChannelGroup] = []
        if let live = views?.items?.first(where: { $0.collectionType == "livetv" }) {
            let genres: ItemsResult? = try? await client.get("/Genres", ["userId": userId, "ParentId": live.id, "SortBy": "SortName"])
            // Games to come are in the page's own sections.
            groups = (genres?.items ?? []).map { ChannelGroup(id: $0.id, name: $0.name ?? "") }
                .filter { $0.name.lowercased() != "upcoming" }
        }
        // Without groups, the whole list in one row.
        if groups.isEmpty { groups = [ChannelGroup(id: ChannelGroup.all, name: "All channels")] }
        let asked = groups
        var found: [Int: [Item]] = [:]
        await withTaskGroup(of: (Int, [Item]).self) { tasks in
            for (index, group) in asked.enumerated() {
                tasks.addTask {
                    let result: ItemsResult? = try? await client.get("/LiveTv/Channels", [
                        "userId": userId, "StartIndex": "0", "Limit": "60",
                        "GenreIds": group.id == ChannelGroup.all ? nil : group.id, "AddCurrentProgram": "true",
                    ])
                    return (index, result?.items ?? [])
                }
            }
            for await (index, channels) in tasks { found[index] = channels }
        }
        guard !Task.isCancelled else { return }
        let fresh = asked.enumerated().compactMap { index, group -> Row? in
            guard let channels = found[index], !channels.isEmpty else { return nil }
            return Row(id: group.id, name: group.name, channels: channels)
        }
        // A failed fetch keeps what's shown, and only a change is set, so focus stays put.
        if !fresh.isEmpty && fresh != rows { rows = fresh }
        loaded = true
    }
}

/// The catalogs of highlights and full replays, which Home leaves to this page.
struct SportsReplays: View {
    @EnvironmentObject private var session: Session
    @State private var rows: [HomeRow] = []
    @State private var loaded = false

    var body: some View {
        LazyVStack(alignment: .leading, spacing: Theme.px(28)) {
            ForEach(rows) { ItemRow(row: $0) }
            if !loaded {
                ProgressView().frame(maxWidth: .infinity).padding(.top, Theme.px(80))
            } else if rows.isEmpty {
                Text("No highlights or replays.").font(Theme.font(Theme.base)).foregroundStyle(Theme.gray400).pagePadding()
            }
        }
        .task { if rows.isEmpty { await load() } }
    }

    private func load() async {
        guard let client = session.client, let userId = session.userId else { return }
        let result: ItemsResult? = try? await client.get("/UserViews", ["userId": userId])
        let views = (result?.items ?? []).filter { isBrowsable($0) && isSportsView($0) }
        var found: [Int: [Item]] = [:]
        await withTaskGroup(of: (Int, [Item]).self) { tasks in
            for (index, view) in views.enumerated() {
                tasks.addTask {
                    let genre = await openingGenre(client, userId: userId, view: view)
                    let items: ItemsResult? = try? await client.get("/Items", [
                        "userId": userId, "ParentId": view.id, "IncludeItemTypes": libraryTypes(view), "GenreIds": genre,
                        "Recursive": "true", "Limit": "24", "Fields": "Overview,Genres,ProviderIds",
                    ])
                    return (index, items?.items ?? [])
                }
            }
            for await (index, items) in tasks { found[index] = items }
        }
        guard !Task.isCancelled else { return }
        rows = views.enumerated().compactMap { index, view in
            guard let items = found[index], !items.isEmpty else { return nil }
            return HomeRow(id: view.id, title: view.name ?? "Replays", items: items, library: view)
        }
        loaded = true
    }
}
