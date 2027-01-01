import SwiftUI

// KodeLab: glass home. The Movies, Series and Anime pages: a big title, a search field, a dice and
// glass dropdowns over a poster grid. The lists come from the streaming services' folders and the
// account's own catalogs (GlassBrowseLogic says which); nothing in the configuration is changed.

/// The account's catalogs and every list inside its service folders, kept a few minutes.
@MainActor
enum GlassCatalog {
    struct Entry {
        let key: String
        let date: Date
        let views: [Item]
        let sources: [GlassSource]
    }

    private static var entry: Entry?
    private static let lifetime: TimeInterval = 10 * 60

    static func load(_ client: JellyfinClient, userId: String) async throws -> Entry {
        let key = "\(client.base.absoluteString)|\(userId)"
        if let entry, entry.key == key, Date().timeIntervalSince(entry.date) < lifetime { return entry }
        let result: ItemsResult = try await client.get("/UserViews", ["userId": userId])
        let views = (result.items ?? []).filter { isBrowsable($0) && !isSportsView($0) }
        var libraries: [[Item]] = []
        var missed: Error?
        for view in views where view.collectionType == "boxsets" {
            do {
                let found: ItemsResult = try await client.get("/Items", [
                    "userId": userId, "ParentId": view.id, "IncludeItemTypes": "BoxSet", "Recursive": "true", "Limit": "100",
                ])
                libraries.append(found.items ?? [])
            } catch {
                missed = error
                libraries.append([])
            }
        }
        let folders = glassServicesIndex(libraries.map { $0.map(\.name) }).map { libraries[$0] } ?? []
        // Without the services' folders a page would be missing most of its lists, so it offers Try again.
        if folders.isEmpty, let missed { throw missed }
        // A folder in a list comes without what's inside it, so each is asked for, a few at a time.
        var inside: [Int: [GlassSource]] = [:]
        await withTaskGroup(of: (Int, [GlassSource]?).self) { group in
            var next = 0
            func ask() {
                guard next < folders.count else { return }
                let index = next, folder = folders[next]
                next += 1
                group.addTask {
                    let full: Item? = await glassAnswer(within: 10) { try await client.get("/Users/\(userId)/Items/\(folder.id)") }
                    guard let full else { return (index, nil) }
                    // A folder with no lists in it is an answer too, unlike one that never came.
                    return (index, (full.aiostreams?.sources ?? []).map {
                        GlassSource(providerId: folder.id, provider: folder.name ?? "", id: $0.id, name: $0.name,
                                    genre: $0.genre, collectionType: $0.collectionType)
                    })
                }
            }
            for _ in 0..<6 { ask() }
            for await (index, sources) in group {
                if let sources { inside[index] = sources }
                ask()
            }
        }
        try Task.checkCancellation()
        let loaded = Entry(key: key, date: Date(), views: views, sources: folders.indices.flatMap { inside[$0] ?? [] })
        // One that came back whole is kept; one with gaps is asked for again next time.
        if inside.count == folders.count { entry = loaded }
        return loaded
    }
}

/// What a request answers, or nil where it fails or takes longer than `seconds`, so one slow
/// service never holds up the rest.
func glassAnswer<T: Sendable>(within seconds: Double?, _ ask: @escaping @Sendable () async throws -> T) async -> T? {
    guard let seconds else { return try? await ask() }
    return await withTaskGroup(of: T?.self) { group in
        group.addTask { try? await ask() }
        group.addTask {
            try? await Task.sleep(for: .seconds(seconds))
            return nil
        }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
    }
}

struct GlassBrowseView: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var prefs: Preferences
    @EnvironmentObject private var wash: ArtWash
    @Environment(\.openPlace) private var openPlace
    @Environment(\.openRoute) private var openRoute
    let kind: GlassBrowseKind

    @State private var catalog: GlassCatalog.Entry?
    /// What this page can draw from, worked out once for each catalog and medium.
    @State private var index = GlassBrowseIndex(kind: .movies, medium: .movies, sources: [])
    @State private var medium: GlassMedium = .series
    @State private var selection = GlassSelection()
    /// The genres of the account's own catalog, when one is picked.
    @State private var viewGenres: [Item] = []
    @State private var items: [Item] = []
    /// Leaves out watched titles, on all three pages. The full list is kept, so turning it off is instant.
    @AppStorage(hideWatchedKey) private var hideWatched = false
    @State private var seen: Set<String> = []
    @State private var cursors: [Cursor] = []
    @State private var loading = true
    @State private var failed = false
    /// Which choice the posters answer, so a slow page of an earlier one is dropped.
    @State private var generation = 0
    @State private var tint: Task<Void, Never>?
    @State private var reloading: Task<Void, Never>?
    @FocusState private var retrying: Bool

    /// How far one list has been read.
    private struct Cursor {
        let query: [String: String?]
        /// Leaves out titles whose genres say family cartoon (glassLooksAnime).
        var screened = false
        var start = 0
        var done = false
    }

    private static func watched(_ item: Item) -> Bool { item.userData?.played == true }

    /// The posters on show.
    private var posters: [Item] { hideWatched ? items.filter { !Self.watched($0) } : items }

    private func reindex() {
        index = GlassBrowseIndex(kind: kind, medium: medium, sources: catalog?.sources ?? [])
    }

    /// The account's own catalogs that belong on this page.
    private var views: [Item] {
        let wanted = kind == .movies ? "movies" : kind == .series ? "tvshows" : medium == .movies ? "movies" : "tvshows"
        return (catalog?.views ?? []).filter { view in
            view.collectionType == wanted && (kind != .anime || view.name?.localizedCaseInsensitiveContains("anime") == true)
        }
    }

    private var title: String {
        switch kind {
        case .movies: return L("Movies")
        case .series: return L("Series")
        case .anime: return L("Anime")
        }
    }

    private var subtitle: String {
        switch kind {
        case .movies: return L("Discover new movies to watch")
        case .series: return L("Discover new series to watch")
        case .anime: return L("Discover new anime to watch")
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                if failed {
                    VStack(alignment: .leading, spacing: 24) {
                        Text(L("Could not load this list")).font(.system(size: 30, weight: .semibold))
                        Button(L("Try again")) { Task { await start() } }.buttonStyle(GlassPillStyle())
                            .focused($retrying)
                    }
                    // As wide as the page, so a press down from anything above lands on the button.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pagePadding()
                    .focusSection()
                    .onAppear { retrying = true }
                } else if posters.isEmpty && loading {
                    skeleton
                } else if items.isEmpty {
                    Text(kind == .anime && index.sources.isEmpty && views.isEmpty
                        ? L("No anime lists yet. Add an anime catalog to your configuration and it shows here.")
                        : L("Nothing here."))
                        .font(.system(size: 28))
                        .foregroundStyle(.white.opacity(0.7))
                        .pagePadding()
                } else if posters.isEmpty {
                    Text(L("You've watched everything here. Turn off Hide watched to see it."))
                        .font(.system(size: 28))
                        .foregroundStyle(.white.opacity(0.7))
                        .pagePadding()
                } else {
                    grid
                }
            }
            .padding(.bottom, pageMargin)
        }
        .edgeToEdge()
        // The page takes the colour of the poster you rest on, as Home takes the hero's.
        .environment(\.cardFocused) { item in
            tint?.cancel()
            tint = Task {
                try? await Task.sleep(for: .milliseconds(600))
                if !Task.isCancelled { wash.show(item) }
            }
        }
        .onDisappear { tint?.cancel() }
        .task { if catalog == nil || (items.isEmpty && loading) { await start() } }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .bottom, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .css("page-title")
                    .font(.system(size: 62, weight: .bold))
                    .tracking(-1.5)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 23))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
            }
            .layoutPriority(1)
            Spacer(minLength: 24)
            VStack(alignment: .trailing, spacing: 14) {
                Button { openPlace(.search) } label: {
                    HStack(spacing: 16) {
                        Image(systemName: "magnifyingglass")
                        Text(kind == .movies ? L("Search movies") : kind == .series ? L("Search series") : L("Search anime"))
                        Spacer(minLength: 0)
                    }
                    .opacity(0.75)
                    .frame(width: 400)
                }
                .buttonStyle(GlassPillStyle())
                filters
            }
        }
        // The whole width, so a press up from any poster, or down from any tab, finds the controls.
        .focusSection()
        .css("page-header")
        .pagePadding()
        .padding(.top, 34)
    }

    private var filters: some View {
        HStack(spacing: 14) {
            Button {
                if let item = unwatchedFirst(items, watched: Self.watched).randomElement() { openRoute(.item(item)) }
            } label: { Image(systemName: "dice") }
                .buttonStyle(GlassPillStyle(circle: true))
                .disabled(items.isEmpty)
                .accessibilityLabel(L("Random title"))
            Button {
                hideWatched.toggle()
                // What's left may not fill the screen, and only its last poster asks for more.
                if hideWatched { Task { await fill() } }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: hideWatched ? "checkmark" : "eye.slash")
                    Text(L("Hide watched")).fixedSize()
                }
            }
            .buttonStyle(GlassPillStyle(solid: hideWatched))
            .accessibilityValue(hideWatched ? L("On") : L("Off"))
            if kind == .anime {
                dropdown(medium == .series ? L("Series") : L("Movies")) {
                    option(L("Series"), medium == .series) { pick(medium: .series) }
                    option(L("Movies"), medium == .movies) { pick(medium: .movies) }
                }
            }
            if !genreNames.isEmpty {
                dropdown(selection.genre ?? L("All genres")) {
                    if canClearGenre {
                        option(L("All genres"), selection.genre == nil) { choose { $0.genre = nil } }
                    }
                    ForEach(genreNames, id: \.self) { name in
                        option(name, selection.genre == name) { choose { $0.genre = name; $0.list = nil } }
                    }
                }
            }
            let lists = index.lists(provider: selection.providerId)
            if lists.count + views.count > 1 {
                dropdown(viewName ?? selection.list.map { L($0) } ?? L("Lists")) {
                    ForEach(lists, id: \.self) { list in
                        option(L(list), selection.viewId == nil && selection.list == list) {
                            choose { $0.list = list; $0.genre = nil; $0.viewId = nil }
                        }
                    }
                    if !views.isEmpty {
                        Section(L("Your catalogs")) {
                            ForEach(views) { view in
                                option(view.name ?? L("Catalog"), selection.viewId == view.id) {
                                    choose { $0 = GlassSelection(viewId: view.id) }
                                }
                            }
                        }
                    }
                }
            }
            if index.providers.count > 1 {
                dropdown(providerName ?? L("All providers")) {
                    option(L("All providers"), selection.viewId == nil && selection.providerId == nil) {
                        choose { $0.providerId = nil; $0.viewId = nil }
                    }
                    ForEach(index.providers, id: \.id) { provider in
                        option(provider.name, selection.providerId == provider.id) {
                            choose { $0.providerId = provider.id; $0.viewId = nil }
                        }
                    }
                }
            }
        }
    }

    private var viewName: String? { selection.viewId.flatMap { id in views.first { $0.id == id }?.name } }
    private var providerName: String? {
        selection.providerId.flatMap { id in index.providers.first { $0.id == id }?.name }
    }
    private var genreNames: [String] {
        selection.viewId == nil ? index.genres(provider: selection.providerId)
            : viewGenres.compactMap(\.name).filter { $0 != "None" }
    }
    /// A service with nothing but genres has no All.
    private var canClearGenre: Bool {
        if let id = selection.viewId {
            // A catalog that needs a genre has no All, unless it lists one of its own.
            return views.first { $0.id == id }?.aiostreams?.genreRequired != true || viewGenres.contains { $0.name == "None" }
        }
        return kind == .anime || !index.lists(provider: selection.providerId).isEmpty
    }

    private func dropdown<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        Menu(content: content) {
            HStack(spacing: 14) {
                // Whole, unless it's a catalog with a very long name.
                Text(label).lineLimit(1).fixedSize(horizontal: label.count < 24, vertical: false)
                Image(systemName: "chevron.down").font(.system(size: 15, weight: .bold)).opacity(0.7)
            }
        }
        .buttonStyle(GlassPillStyle())
        // The button otherwise keeps the width of the name it had before.
        .fixedSize(horizontal: label.count < 24, vertical: false)
    }

    @ViewBuilder private func option(_ name: String, _ on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if on { Label(name, systemImage: "checkmark") } else { Text(name) }
        }
    }

    // MARK: - Posters

    private static let gap: CGFloat = 24
    private var count: Int { Theme.topBarInset > 0 ? 9 : 8 }
    private var posterWidth: CGFloat {
        let room = 1920 - Theme.railInset - pageInset - pageMargin
        return ((room - Self.gap * CGFloat(count - 1)) / CGFloat(count)).rounded(.down)
    }
    private var columns: [GridItem] {
        Array(repeating: GridItem(.fixed(posterWidth), spacing: Self.gap, alignment: .top), count: count)
    }

    private var grid: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 30) {
            ForEach(posters) { item in
                PosterLink(item: item, cardWidth: posterWidth)
                    .onAppear { if item.id == posters.last?.id { Task { await more() } } }
            }
        }
        .css("card-grid", ["data-shape": "poster"])
        .pagePadding()
        .padding(.vertical, 10)
        .focusSection()
    }

    private var skeleton: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 30) {
            ForEach(0..<(count * 2), id: \.self) { _ in
                RoundedRectangle(cornerRadius: Theme.px(8), style: .continuous)
                    .fill(.white.opacity(0.06))
                    .frame(width: posterWidth, height: posterWidth * 1.5)
            }
        }
        .pagePadding()
        .padding(.vertical, 10)
        .accessibilityHidden(true)
    }

    // MARK: - Choosing

    private func choose(_ change: (inout GlassSelection) -> Void) {
        var next = selection
        change(&next)
        next = settle(next)
        guard next != selection else { return }
        if next.viewId != selection.viewId { viewGenres = [] }
        selection = next
        restart()
    }

    private func pick(medium next: GlassMedium) {
        guard next != medium else { return }
        medium = next
        reindex()
        selection.viewId = nil
        // Until the lists are in, start() settles the choice itself.
        guard catalog != nil else { return }
        selection = settle(selection)
        restart()
    }

    /// Asks again for the choice now on, dropping what was still on its way for the last one.
    private func restart() {
        reloading?.cancel()
        reloading = Task { await reload() }
    }

    /// Without any service lists, the page is the account's first catalog of its kind, as before.
    private func settle(_ next: GlassSelection) -> GlassSelection {
        var settled = index.settled(next)
        if settled.viewId == nil, index.sources.isEmpty { settled = GlassSelection(viewId: views.first?.id) }
        return settled
    }

    // MARK: - Loading

    private func start() async {
        guard let client = session.client, let userId = session.userId else { return }
        loading = true
        failed = false
        do {
            catalog = try await GlassCatalog.load(client, userId: userId)
        } catch let failure as JellyfinError where failure.status == 401 {
            session.expired()
            return
        } catch {
            guard !Task.isCancelled else { return }
            loading = false
            failed = true
            return
        }
        reindex()
        // Anime opens on series, or on movies where that is all there is.
        if kind == .anime, medium == .series, index.sources.isEmpty, views.isEmpty { medium = .movies; reindex() }
        selection = settle(selection)
        await reload()
    }

    private func reload() async {
        generation += 1
        let asked = generation
        items = []
        seen = []
        cursors = []
        failed = false
        loading = true
        guard let client = session.client, let userId = session.userId else { return }
        if let id = selection.viewId, let view = views.first(where: { $0.id == id }) {
            let genres: ItemsResult? = try? await client.get("/Genres", ["userId": userId, "ParentId": id])
            guard asked == generation else { return }
            viewGenres = genres?.items ?? []
            let picked = viewGenres.first { $0.name == selection.genre }
                ?? (view.aiostreams?.genreRequired == true ? viewGenres.first { $0.name == "None" } ?? viewGenres.first : nil)
            // Say which genre a catalog that needs one opened on.
            if selection.genre == nil, let name = picked?.name, name != "None" { selection.genre = name }
            cursors = [Cursor(query: ["ParentId": id, "IncludeItemTypes": libraryTypes(view), "GenreIds": picked?.id])]
        } else {
            cursors = index.plan(selection).map { source in
                let types = source.medium.map { $0 == .movies ? "Movie" : "Series" } ?? "Movie,Series"
                return Cursor(query: ["ParentId": source.id, "IncludeItemTypes": types, "Genres": source.genre],
                              screened: index.screens(source))
            }
        }
        loading = false
        await more()
        await fill()
    }

    /// With watched titles hidden, a page can leave too few posters to scroll, so it asks for more.
    private func fill() async {
        let asked = generation
        var pages = 0
        while hideWatched, pages < 4, asked == generation, !Task.isCancelled, !loading, !failed,
              posters.count < count * 3, cursors.contains(where: { !$0.done }) {
            await more()
            pages += 1
        }
    }

    /// The next page of every list on show, one from each in turn.
    private func more() async {
        guard !loading, cursors.contains(where: { !$0.done }), let client = session.client,
              let userId = session.userId else { return }
        let asked = generation
        loading = true
        defer { if asked == generation { loading = false } }
        let limit = cursors.count == 1 ? 60 : 20
        // With several services in one list, a slow one is left for the next page.
        let patience: Double? = cursors.count == 1 ? nil : 10
        /// Lists whose page didn't come this time. They stay open and are asked again further down.
        var missed = Set<Int>()
        // A page can be all repeats, so it asks again a few times before giving up.
        for _ in 0..<4 {
            let open = cursors.indices.filter { !cursors[$0].done && !missed.contains($0) }
            guard !open.isEmpty else { break }
            var pages: [Int: ItemsResult] = [:]
            await withTaskGroup(of: (Int, ItemsResult?).self) { group in
                for at in open {
                    let cursor = cursors[at]
                    group.addTask {
                        var query = cursor.query
                        query["userId"] = userId
                        query["StartIndex"] = String(cursor.start)
                        query["Limit"] = String(limit)
                        query["Recursive"] = "true"
                        query["EnableTotalRecordCount"] = "true"
                        let asking = query
                        return (at, await glassAnswer(within: patience) { try await client.get("/Items", asking) })
                    }
                }
                for await (at, page) in group { if let page { pages[at] = page } }
            }
            guard asked == generation, !Task.isCancelled else { return }
            for at in open {
                guard let page = pages[at] else { missed.insert(at); continue }
                let got = page.items?.count ?? 0
                cursors[at].start += got
                cursors[at].done = got == 0 || page.totalRecordCount.map { cursors[at].start >= $0 } == true
            }
            let fresh = glassInterleave(open.map { at in
                (pages[at]?.items ?? []).filter { !cursors[at].screened || glassLooksAnime($0.genres ?? []) }
            }, seen: &seen) { $0.id }
            items.append(contentsOf: fresh)
            if fresh.contains(where: { !hideWatched || !Self.watched($0) }) { return }
        }
        if items.isEmpty && !missed.isEmpty { failed = true }
    }
}

/// The Collections tab: the account's folders, the streaming services first among them.
struct GlassCollectionsView: View {
    @EnvironmentObject private var session: Session
    @State private var views: [Item] = []
    @State private var shown: Item?
    @State private var loaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if views.count > 1 {
                HStack(spacing: 14) {
                    ForEach(views) { view in
                        Button(view.name ?? L("Collections")) { shown = view }
                            .buttonStyle(GlassPillStyle(solid: view.id == shown?.id, height: 50, size: 22))
                    }
                }
                .pagePadding()
                .padding(.top, 24)
                .focusSection()
            }
            if let shown {
                LibraryView(view: shown).id(shown.id)
                    // Under the pills the folders stop at their edge rather than scroll over them.
                    .mask(Rectangle().padding(.top, views.count > 1 ? 0 : -300).padding([.horizontal, .bottom], -300))
            } else if loaded {
                VStack(alignment: .leading, spacing: 24) {
                    PageTitle(text: L("Collections"))
                    Text(L("Nothing here.")).foregroundStyle(Theme.gray400).pagePadding().focusable()
                    Spacer()
                }
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            guard !loaded, let client = session.client, let userId = session.userId else { return }
            let result: ItemsResult? = try? await client.get("/UserViews", ["userId": userId])
            views = (result?.items ?? []).filter { $0.collectionType == "boxsets" }
            shown = views.first
            loaded = true
        }
    }
}
