import SwiftUI

/// The places the rail leads to, in the web app's order (components/layout.tsx).
enum Place: String, CaseIterable, Identifiable {
    case account, home, movies, series, anime, collections, discover, live, sports, search, favourites, playlists, together, calendar, activity, settings

    var id: String { rawValue }

    static let main: [Place] = [.home, .discover, .live, .sports, .search, .favourites, .playlists, .together, .calendar, .activity]

    // KodeLab: glass home. The named tabs across the top; the rest are under More, or search's own icon.
    static let tabs: [Place] = [.home, .movies, .series, .sports, .live, .collections]
    static let more: [Place] = [.discover, .favourites, .playlists, .together, .calendar, .activity]

    /// What the start page setting offers, as the web app's (lib/start-page.ts).
    static let startPages: [Place] = [.home, .discover, .live, .favourites, .calendar, .activity]

    /// The web app's name for the page, `[data-page]`.
    var cssName: String {
        switch self {
        case .account, .settings: return "settings"
        case .activity: return "history"
        case .together: return "party"
        default: return rawValue
        }
    }

    /// The web app's name for its navigation item, `data-name`.
    var navName: String {
        switch self {
        case .together: return "party"
        default: return rawValue
        }
    }

    /// The kind of page, for the background from artwork (the web app's `artPageOf`).
    var artPage: String {
        switch self {
        case .home, .movies, .series, .anime, .collections, .discover, .live, .search, .favourites: return "browse"
        default: return "other"
        }
    }

    var name: String {
        switch self {
        case .account: return L("You")
        case .home: return L("Home")
        case .movies: return L("Movies")
        case .series: return L("Series")
        case .anime: return L("Anime")
        case .collections: return L("Collections")
        case .discover: return L("Discover")
        case .live: return L("Live TV")
        case .sports: return "Sports"
        case .search: return L("Search")
        case .favourites: return L("Favourites")
        case .playlists: return L("Playlists")
        case .together: return L("Watch together")
        case .calendar: return L("Calendar")
        case .activity: return L("Activity")
        case .settings: return L("Settings")
        }
    }

    /// SF Symbols standing in for the web app's BoxIcons.
    var icon: String {
        switch self {
        case .account: return "person.crop.circle"
        case .home: return "house"
        case .movies: return "film"
        case .series: return "tv"
        case .anime: return "sparkles.tv"
        case .collections: return "square.stack"
        case .discover: return "safari"
        case .live: return "play.tv"
        case .sports: return "sportscourt"
        case .search: return "magnifyingglass"
        case .favourites: return "heart"
        case .playlists: return "list.bullet.rectangle.portrait"
        case .together: return "person.2"
        case .calendar: return "calendar"
        case .activity: return "clock.arrow.circlepath"
        case .settings: return "gearshape"
        }
    }
}

/// The web app's TV layout with its default navigation, the docked rail: icons down the
/// side that open out with names, over a shade, while the rail has focus.
struct MainView: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var prefs: Preferences
    @EnvironmentObject private var wash: ArtWash
    /// Opens on the start page; Live TV falls back to Home on a server without it.
    @State private var place: Place = Place(rawValue: UserDefaults.standard.string(forKey: "app.startPage") ?? "") ?? .home
    /// The server's Live TV library, which only a server with channels lists.
    @State private var liveView: Item?
    @State private var paths: [Place: NavigationPath] = [:]
    @FocusState private var railFocus: Place?
    /// When focus was last on the top bar, which tells coming up from the page from moving along it.
    @State private var barLeft = Date.distantPast
    /// What a card's menu asked to play, from any page.
    @State private var choice: VersionChoice?
    /// Screenshot mode only: the player's loading splash, for the title it would load.
    @State private var demoSplash: Item?
    @Namespace private var railScope
    /// The whole screen, rail and page, which focus is re-picked within after a rail choice.
    @Namespace private var shellScope
    @Environment(\.resetFocus) private var resetFocus
    /// Briefly true after a rail choice, so focus leaves the rail for the page; and at launch,
    /// so the app opens with the rail shut and focus on Home.
    @State private var railLocked = true
    /// A first Back on Home, which a second within a couple of seconds follows to leave.
    @State private var exitArmed = false
    @State private var exitHint: Task<Void, Never>?

    private var open: Bool { railFocus != nil }

    /// What Custom CSS is read from, so it's read again when any of it changes.
    private var styleKey: String {
        [prefs.loaded ? "1" : "0", prefs.text("customCss", ""), prefs.text("cssItems", ""), prefs.text("serverCss", ""),
         session.serverCss ?? "", session.community ?? "", prefs.tvNavigation, prefs.blurSpoilers ? "1" : "0"].joined(separator: "\u{1}")
    }

    /// Where the shade stops being solid: past the open rail's widest name.
    private static let solidShade = Theme.px(12 + 232 + 32)

    private func path(_ place: Place) -> Binding<NavigationPath> {
        Binding(get: { paths[place] ?? NavigationPath() }, set: { paths[place] = $0 })
    }

    var body: some View {
        ZStack(alignment: .leading) {
            // The page colour, or the art of the title you're on (Background from artwork).
            WashBackground()

            NavigationStack(path: path(place)) {
                page(place)
                    .belowTopBar()
                    .css("page-body")
                    .cssPage(place.cssName)
                    .artPage(place.artPage)
                    .routes()
                    .toolbar(.hidden, for: .navigationBar)
            }
            .id(place)
            // One area the focus can move into from the rail, wherever on the page it lands.
            .focusSection()
            // The page is where focus goes when the shell picks it again, rather than the rail.
            .prefersDefaultFocus(true, in: shellScope)
            .environment(\.openPlace, { place = $0 })
            .environment(\.openRoute, { route in
                var path = paths[place] ?? NavigationPath()
                path.append(route)
                paths[place] = path
            })
            .environment(\.playItem, { item, mode in
                Task { choice = await playChoice(for: item, session: session, mode: mode) }
            })
            .padding(.leading, Theme.railInset)
            .mask { pageEdge }

            if top {
                topTabs
            }

            // The rail's own column, which rows scrolled under it disappear beneath. Over the
            // artwork there's none, as in the web app: the icons sit on the art, and the page
            // fades out before reaching them instead (pageEdge).
            // On glass, a column of it in place of the colour, the art included.
            if !top && (!artShown || prefs.glassSurface != "solid") {
                GlassBackground(shape: Rectangle(), fill: Theme.background)
                    .frame(width: Theme.px(80))
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // The open rail's shade over the page beside it: solid under the names, so the page's
            // own text can't show through them, then fading out across the page.
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: Self.solidShade / Theme.px(576)),
                    .init(color: .black.opacity(0.7), location: 0.75),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .start,
                endPoint: .end
            )
            .frame(width: Theme.px(576))
            .opacity(open && !top ? 1 : 0)
            .allowsHitTesting(false)
            .ignoresSafeArea()

            if !top {
                rail
            }

            // What others in a watch party do, said briefly.
            PartyToasts()

            // Live TV reminders, asked over whatever page is open.
            ReminderHost { channel in
                Task { choice = await playChoice(for: channel, session: session) }
            }
        }
        .css("shell")
        .ignoresSafeArea()
        .focusScope(shellScope)
        .font(Theme.font(Theme.base))
        .foregroundStyle(.white)
        .animation(.easeOut(duration: 0.2), value: open)
        .overlay { if let demoSplash { LoadingSplash(item: demoSplash) } }
        .playFlow($choice, restoresPictureInPicture: true) { NotificationCenter.default.post(name: .watchStateChanged, object: nil) }
        .task { await findLiveTV() }
        // Back in the app: the server may have gained or lost channels, or answered nothing at launch.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            Task { await findLiveTV() }
        }
        .task { await session.readServerKind() }
        // Fixtures for the Sports tab and Home, and whether this profile shows scores.
        .task(id: session.userId) {
            guard let client = session.client, let userId = session.userId else { return }
            await SportsStore.shared.run(client: client, userId: userId)
        }
        .onDisappear { SportsStore.shared.stop() }
        // Custom CSS, as the synced settings and the server's info have it.
        .task(id: styleKey) {
            CustomStyles.shared.setRoot(navigation: prefs.tvNavigation, blurSpoilers: prefs.blurSpoilers,
                                        glass: UserDefaults.standard.bool(forKey: GlassSetting.panelsKey)
                                            ? UserDefaults.standard.string(forKey: GlassSetting.surfaceKey) ?? "frosted" : nil)
            guard prefs.loaded else { return }
            await CustomStyles.shared.update(prefs: prefs, serverCss: session.serverCss, community: session.community)
        }
        // Signed out, or asked who's watching: other devices can't reach this one meanwhile.
        .onDisappear { ServerEvents.shared.stop() }
        .onReceive(NotificationCenter.default.publisher(for: DeepLink.opened)) { _ in
            Task { await followLink() }
        }
        .task {
            await startOnPage()
            await followLink()
            guard let client = session.client, let userId = session.userId else { return }
            LiveReminders.shared.load(userId: userId)
            // A watch party's titles open here as the party plays them.
            PartyFollow.shared.attach(session)
            // Other devices' remotes: open or play a title here.
            ServerEvents.shared.skipStep = Double(prefs.seekStep)
            ServerEvents.shared.pageHandler = { command in Task { await remote(command) } }
            ServerEvents.shared.start(client: client)
            await prefs.load(client: client, userId: userId)
            await openDemoScreen()
        }
        // Back from another place's first page goes Home; from Home, it leaves the app.
        .onExitCommand(perform: exitAction)
        .overlay(alignment: .bottom) {
            if exitArmed {
                Text(L("Press Back again to leave"))
                    .font(Theme.font(Theme.base, .medium))
                    .padding(.horizontal, Theme.px(20))
                    .padding(.vertical, Theme.px(12))
                    .background(Capsule().fill(Color(white: 17 / 255).opacity(0.95)))
                    .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: Theme.px(1)))
                    .padding(.bottom, Theme.px(40))
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: exitArmed)
    }

    /// Over the artwork, the page fades out across the rail's edge, so rows scrolled left dissolve
    /// before the icons rather than passing under them; elsewhere the rail's column covers them.
    @ViewBuilder private var pageEdge: some View {
        if artShown && !top {
            HStack(spacing: 0) {
                Color.clear.frame(width: Theme.px(40))
                LinearGradient(colors: [.clear, .black], startPoint: .start, endPoint: .end)
                    .frame(width: Theme.px(40))
                Color.black
            }
            .ignoresSafeArea()
        } else {
            Color.black.ignoresSafeArea()
        }
    }

    @ViewBuilder private func page(_ place: Place) -> some View {
        switch place {
        case .home: HomeView()
        case .movies: GlassBrowseView(kind: .movies)
        case .series: GlassBrowseView(kind: .series)
        case .anime: GlassBrowseView(kind: .anime)
        case .collections: GlassCollectionsView()
        case .discover: DiscoverView()
        case .live:
            if let liveView { LiveTVView(view: liveView) } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
        case .sports: SportsView()
        case .search: SearchView()
        case .favourites: FavouritesView()
        case .playlists: PlaylistsView()
        case .together: PartyView()
        case .calendar: CalendarView()
        case .activity: ActivityView()
        case .account: SettingsView(start: .account)
        case .settings: SettingsView()
        }
    }

    /// Shows Live TV in the rail when the server has it, and leaves it when the start page asked
    /// for Live TV on a server without.
    private func findLiveTV() async {
        guard let client = session.client, let userId = session.userId else { return }
        // A request that fails, as one can while a server starts up after an update, is tried again,
        // rather than leaving Live TV out until the app is restarted.
        for wait in [0, 2, 5, 15] {
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            do {
                let views: ItemsResult = try await client.get("/UserViews", ["userId": userId])
                liveView = views.items?.first { $0.collectionType == "livetv" }
                if !liveShown && place == .live { place = .home }
                return
            } catch {
                AppLog.warn("live", "libraries didn't load: \(error.localizedDescription)")
            }
        }
    }

    /// Screenshot mode only: opens the screen the launch asked for.
    private func openDemoScreen() async {
        guard DemoMode.active else { return }
        let item = await DemoMode.item(session)
        switch DemoMode.screen {
        case "rail":
            try? await Task.sleep(for: .seconds(1))
            railFocus = .home
        case "settings":
            place = .settings
        case "discover":
            // The catalog Discover opens with: -demoItem names it.
            if let id = DemoMode.itemId { UserDefaults.standard.set(id, forKey: "discover.catalog") }
            place = .discover
        case "title", "movie":
            if let item { paths[.home] = { var path = NavigationPath(); path.append(Route.item(item)); return path }() }
        case "versions":
            if let item { choice = VersionChoice(item: item, startMs: item.resumeMs, mode: .list) }
        case "loading":
            demoSplash = item
        case "player":
            if let item { choice = VersionChoice(item: item, startMs: nil, mode: .straight) }
        default:
            break
        }
    }

    /// Keeps the rail shut while Home loads its first rows, then lets it take focus again. Should
    /// focus have landed on the rail before the page had anything to focus, it's moved over.
    /// A title another device's remote opens or plays here.
    private func remote(_ command: RemoteCommand) async {
        guard let client = session.client, let userId = session.userId else { return }
        let id: String
        switch command {
        case .show(let itemId): id = itemId
        case .play(let itemId, _, _): id = itemId
        default: return
        }
        let found: ItemsResult? = try? await client.get("/Items", ["userId": userId, "Ids": id, "Fields": "Overview,Genres"])
        guard let item = found?.items?.first else { return }
        if case .play(_, let startMs, _) = command {
            // A player closing for it gives way first.
            try? await Task.sleep(for: .milliseconds(800))
            choice = VersionChoice(item: item, startMs: startMs > 0 ? startMs : nil)
        } else {
            var path = paths[place] ?? NavigationPath()
            path.append(Route.item(item))
            paths[place] = path
        }
    }

    /// Opens or plays the title a link names (Top Shelf), from Home.
    private func followLink() async {
        guard let client = session.client, let userId = session.userId, let link = DeepLink.take() else { return }
        let found: ItemsResult? = try? await client.get("/Items", ["userId": userId, "Ids": link.id, "Fields": "Overview,Genres"])
        guard let item = found?.items?.first else { return }
        place = .home
        if link.play {
            choice = await playChoice(for: item, session: session)
        } else {
            paths[.home] = NavigationPath([Route.item(item)])
        }
    }

    private func startOnPage() async {
        for wait in [300, 700, 1000] {
            try? await Task.sleep(for: .milliseconds(wait))
            if railFocus != nil { resetFocus(in: shellScope) }
        }
        railLocked = false
    }

    /// Moves focus from the rail to the page just chosen, so the rail closes without a press right.
    /// Focus is re-picked within the whole screen, where the page is the preferred default; a scope
    /// holding only the page wouldn't take focus from the rail. The rail is off meanwhile, so it
    /// can't be picked again, and a second try covers a page still appearing.
    private func leaveRail() {
        railLocked = true
        Task {
            for wait in [100, 350] {
                try? await Task.sleep(for: .milliseconds(wait))
                guard railFocus != nil else { break }
                resetFocus(in: shellScope)
            }
            try? await Task.sleep(for: .milliseconds(300))
            railLocked = false
        }
    }

    /// Tabs across the top in place of the rail (Navigation: Top bar), as the web app's TV top bar:
    /// the places in a pill, with Settings and you at the end.
    private var top: Bool { prefs.tvNavigation == "top" }

    /// The background from artwork is behind the page on screen.
    private var artShown: Bool { prefs.artPages.contains(wash.page) && wash.item != nil }

    /// Live TV in the navigation: on a server with it, unless its setting hides it.
    private var liveShown: Bool { liveView != nil && prefs.liveTv != "off" }

    // KodeLab: glass home. A floating glass pill of tabs between the logo and glass circles.
    private var topTabs: some View {
        ZStack {
            HStack(spacing: 14) {
                BrandLogo(height: 36)
                    .css("brand-logo")
                Spacer()
                HStack(spacing: 14) {
                    moreMenu
                    tab(.settings)
                    tab(.account)
                }
                .css("top-tabs-end")
            }
            HStack(spacing: 4) {
                ForEach(Place.tabs.filter { $0 != .live || liveShown }) { tab($0) }
                Rectangle().fill(.white.opacity(0.2)).frame(width: 1.5, height: 24).padding(.horizontal, 8)
                tab(.search)
            }
            .padding(6)
            .background(GlassBar(shape: Capsule()))
            .fixedSize()
            .css("top-tabs-pages")
        }
        .css("top-tabs")
        // Up from the page lands on the tab you're on, wherever below it you were.
        .onChange(of: railFocus) { old, new in
            if new == nil { barLeft = Date() }
            guard old == nil, let new, Date().timeIntervalSince(barLeft) > 0.4 else { return }
            let here: Place = Place.more.contains(place) ? .discover : place
            if new != here { railFocus = here }
        }
        .padding(.horizontal, Theme.railInset + pageInset)
        .padding(.top, 24)
        // Never wider than the screen, which would push every page off its edges.
        .frame(width: UIScreen.main.bounds.width, height: Theme.topBarInset, alignment: .top)
        .focusSection()
        // Down goes to the page, should the focus engine find nothing straight below a tab.
        .onMoveCommand { direction in
            guard direction == .down else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(120))
                if railFocus != nil { leaveRail() }
            }
        }
        .disabled(DemoMode.keepsRailShut || railLocked)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// The places without a tab of their own.
    private var moreMenu: some View {
        Menu {
            ForEach(Place.more) { item in
                Button {
                    if item == place { paths[item] = NavigationPath() }
                    place = item
                } label: { Label(item.name, systemImage: item.icon) }
            }
        } label: {
            Image(systemName: "ellipsis")
        }
        .buttonStyle(GlassPillStyle(circle: true, solid: Place.more.contains(place), height: 54, size: 21))
        .focused($railFocus, equals: .discover)
        .accessibilityLabel(L("More"))
    }

    private func tab(_ item: Place) -> some View {
        Button {
            // You opens Who's watching?, as the Android app's menu opens its user picker; Account
            // stays in Settings.
            if item == .account { session.ask(); return }
            if item == place { paths[item] = NavigationPath() }
            place = item
        } label: {
            TopTab(item: item, current: item == place, avatar: avatarURL)
        }
        .buttonStyle(RailButtonStyle())
        .focused($railFocus, equals: item)
        .css("nav-item", ["data-name": item.navName, "aria-current": item == place ? "page" : nil], focused: railFocus == item,
             shape: Theme.px(999))
    }

    private var rail: some View {
        VStack(alignment: .leading, spacing: Theme.px(4)) {
            BrandLogo(height: Theme.px(32))
                .css("brand-logo")
                .frame(width: Theme.px(24), height: Theme.px(32))
                .padding(.horizontal, Theme.px(14))
                .padding(.bottom, Theme.px(12))
            entry(.account)
            Rectangle().fill(.white.opacity(0.1)).frame(height: Theme.px(1))
                .padding(.horizontal, Theme.px(12))
                .padding(.vertical, Theme.px(4))
            ForEach(Place.main.filter { $0 != .live || liveShown }) { entry($0) }
            Spacer(minLength: 0)
            entry(.settings)
        }
        .css("tv-rail")
        .padding(.horizontal, Theme.px(12))
        // Room for Sports, a tenth place.
        .padding(.vertical, Theme.px(16))
        // The rail keeps its icons' width when it opens: its names are drawn beside the buttons,
        // not in them, so the page stays to their right and a press right reaches it.
        .frame(width: Theme.px(80), alignment: .leading)
        .frame(maxHeight: .infinity)
        .focusSection()
        .focusScope(railScope)
        // Off for a moment after a choice, which hands focus to the page; and in screenshot mode,
        // where the page takes focus as it does on a real Apple TV.
        .disabled(DemoMode.keepsRailShut || railLocked)
    }

    /// What Back does on a place's first page: from another place, go Home; on Home, leave,
    /// with "Prevent accidental exit" on only at a second press, as the Android TV app asks.
    private var exitAction: (() -> Void)? {
        guard paths[place]?.isEmpty ?? true else { return nil }
        // The page has its own first: Live TV goes back to its top before leaving.
        if place != .home { return { if !PageBack.handle() { place = .home } } }
        // Left to the system, Back leaves the app.
        guard prefs.preventAccidentalExit, !exitArmed else { return nil }
        return {
            exitArmed = true
            exitHint?.cancel()
            exitHint = Task {
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { exitArmed = false }
            }
        }
    }

    private func entry(_ item: Place) -> some View {
        // You and Settings open the same page; only the one chosen shows as current.
        let current = item == place
        return Button {
            // You opens Who's watching?, as in the top tabs.
            if item == .account { session.ask(); return }
            if item == place {
                // Choosing the place you're on goes back to its first page.
                paths[item] = NavigationPath()
            }
            place = item
            leaveRail()
        } label: {
            RailEntry(item: item, current: current && item != .account, open: open, avatar: avatarURL,
                      // The signed-in user names their entry, as in the Android app's menu.
                      name: item == .account ? session.userName : nil)
        }
        .buttonStyle(RailButtonStyle())
        .focused($railFocus, equals: item)
        .prefersDefaultFocus(current, in: railScope)
        .css("nav-item", ["data-name": item.navName, "aria-current": current ? "page" : nil], focused: railFocus == item,
             shape: Theme.px(999))
    }

    private var avatarURL: URL? {
        guard let client = session.client, let userId = session.userId else { return nil }
        return client.url("/Users/\(userId)/Images/Primary", ["fillHeight": "96", "quality": "90"])
    }
}

private struct RailButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// One rail button: 48 px high and fully rounded, the current place filled, the focused one ringed.
private struct RailEntry: View {
    @Environment(\.isFocused) private var focused
    /// A `color` Custom CSS sets on the tab, over the tab's own.
    @Environment(\.cssStyle) private var css
    let item: Place
    let current: Bool
    let open: Bool
    let avatar: URL?
    var name: String?

    /// An open entry's pill, icon and name together, as the web app's open rail draws it.
    private static let openWidth = Theme.px(232)
    private static let width = Theme.px(56)

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if item == .account {
                    AsyncImage(url: avatar) { phase in
                        if case .success(let image) = phase {
                            image.resizable().aspectRatio(contentMode: .fill)
                        } else {
                            Image(systemName: "person.crop.circle.fill").resizable()
                        }
                    }
                    .frame(width: Theme.px(24), height: Theme.px(24))
                    .css("avatar", clip: Theme.px(12))
                } else {
                    Image(systemName: item.icon)
                        .font(.system(size: Theme.px(20), weight: current ? .semibold : .regular))
                }
            }
            .frame(width: Theme.px(24))
        }
        .padding(.horizontal, Theme.px(16))
        .frame(width: Self.width, height: Theme.px(48), alignment: .leading)
        .foregroundStyle(css.color.map { Color(style: $0) } ?? (current || focused ? Color.white : Theme.gray400))
        // Drawn past the button's own frame, which focus moves are measured from. The page you're
        // on is filled; where the remote is gets the app's focus ring, so the two never look alike.
        .background(alignment: .leading) {
            Capsule()
                .fill(Color.white.opacity(current ? 0.12 : 0))
                .frame(width: open ? Self.openWidth : Self.width, height: Theme.px(48))
                .overlay {
                    if focused {
                        Capsule()
                            .strokeBorder(Theme.ring, lineWidth: Theme.ringWidth)
                            .padding(-(Theme.ringWidth + Theme.ringOffset))
                    }
                }
        }
        .overlay(alignment: .leading) {
            if open {
                Text(verbatim: name.flatMap { $0.isEmpty ? nil : $0 } ?? item.name)
                    .font(Theme.font(Theme.base, .medium))
                    .foregroundStyle(css.color.map { Color(style: $0) } ?? (current || focused ? Color.white : Theme.gray400))
                    .lineLimit(1)
                    .fixedSize()
                    .offset(x: Theme.px(56))
                    .transition(.opacity)
            }
        }
    }
}

/// KodeLab: glass home. One tab: its name, solid white with dark text on the page you're on, brighter
/// glass and lifted under focus. Settings and you are glass circles.
private struct TopTab: View {
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: Place
    let current: Bool
    let avatar: URL?

    private var circle: Bool { item == .account || item == .settings }

    var body: some View {
        Group {
            if item == .account {
                AsyncImage(url: avatar) { phase in
                    if case .success(let image) = phase {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "person.fill").font(.system(size: 22))
                    }
                }
                .frame(width: 54, height: 54)
                .clipShape(Circle())
            } else if circle {
                Image(systemName: item.icon).font(.system(size: 22, weight: .medium)).frame(width: 54, height: 54)
            } else if item == .search {
                Image(systemName: item.icon).font(.system(size: 21, weight: .semibold)).frame(width: 54, height: 44)
            } else {
                Text(item.name).font(.system(size: 22, weight: .semibold)).lineLimit(1).fixedSize()
                    .padding(.horizontal, 24).frame(height: 44)
            }
        }
        .foregroundStyle(white ? Color.black : Color.white.opacity(focused || current ? 1 : 0.82))
        .background {
            if white {
                Capsule().fill(.white)
            } else if circle {
                GlassPane(shape: Capsule(), fill: 0.1)
            } else {
                Capsule().fill(.white.opacity(focused ? 0.24 : 0))
            }
        }
        // Where the remote is: a white rim just outside, whichever tab you're on.
        .overlay {
            if focused { Capsule().strokeBorder(.white.opacity(0.9), lineWidth: 2.5).padding(circle || white ? -6 : 0) }
        }
        .scaleEffect(focused && !reduceMotion ? 1.07 : 1)
        .shadow(color: .black.opacity(focused ? 0.35 : 0), radius: 12, y: 5)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: focused)
        .accessibilityLabel(item.name)
    }

    private var white: Bool { current && item != .account || focused && item == .settings }
}

/// A place whose page comes in a later build.
struct ComingSoonView: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.px(12)) {
            Text(title).font(Theme.font(Theme.xl3, .bold))
            Text(text).font(Theme.font(Theme.base)).foregroundStyle(Theme.gray400)
            Text(L("Coming in a later build.")).font(Theme.font(Theme.sm)).foregroundStyle(Theme.gray500)
        }
        .padding(Theme.px(40))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Keeps focus somewhere on a page with nothing to press.
        .focusable()
    }
}

/// A place's own Back, asked before Back leaves it for Home: true when the page used it. SwiftUI
/// gives Back to the shell's handler over one on the page, so the page registers here instead.
@MainActor
enum PageBack {
    static var handler: (() -> Bool)?

    static func handle() -> Bool { handler?() ?? false }
}
