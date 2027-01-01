import SwiftUI

// KodeLab: Surprise Me. A pill on Home opens a genre picker built from the server's own genres;
// choosing one picks a random movie or show in that genre and opens its details page. It never plays.

private enum SurpriseLook {
    static let offWhite = Color(red: 0xEF / 255, green: 0xEF / 255, blue: 0xEF / 255)
    static let ink = Color(red: 0x0C / 255, green: 0x0C / 255, blue: 0x0C / 255)
    static let surface = Color(red: 0x14 / 255, green: 0x14 / 255, blue: 0x14 / 255)
    static let solidPill = Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1C / 255)
    static let focusAnimation = Animation.easeOut(duration: 0.18)
}

/// The libraries and their genres, kept a few minutes so opening the picker again is instant.
@MainActor
private enum SurpriseCache {
    struct Entry {
        let key: String
        let date: Date
        let index: SurpriseGenreIndex
        let views: [String: Item]
    }
    static var entry: Entry?
    static let lifetime: TimeInterval = 10 * 60
}

// MARK: - Home pill

/// The pill on Home where there is no hero to hold it.
struct SurpriseButton: View {
    /// Home's own, so the picker stays open when the hero arrives and this pill goes.
    @Binding var presenting: Bool

    var body: some View {
        Button { presenting = true } label: {
            Label(L("Surprise Me"), systemImage: "dice")
        }
        .buttonStyle(SurprisePillStyle(size: .home))
        .accessibilityHint(L("Opens a genre picker and shows a random title"))
    }
}

extension View {
    /// The genre picker over the page; choosing one opens a random title's page.
    func surprisePicker(isPresented: Binding<Bool>) -> some View {
        modifier(SurprisePicker(presenting: isPresented))
    }
}

private struct SurprisePicker: ViewModifier {
    @EnvironmentObject private var session: Session
    @Environment(\.openRoute) private var openRoute
    @Binding var presenting: Bool
    /// The title picked, opened once the picker has gone so the page lands on the current stack.
    @State private var picked: Item?

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: $presenting, onDismiss: {
            if let picked {
                self.picked = nil
                openRoute(.item(picked))
            }
        }) {
            SurpriseSheet { item in
                picked = item
                presenting = false
            } close: {
                presenting = false
            }
            .environmentObject(session)
            .presentationBackground(.clear)
        }
    }
}

/// Off-white glass at rest; solid off-white with dark text when focused, as Apple TV's own pills.
struct SurprisePillStyle: ButtonStyle {
    enum Size { case home, genre }
    var size: Size = .genre

    func makeBody(configuration: Configuration) -> some View {
        SurprisePill(configuration: configuration, size: size)
    }
}

private struct SurprisePill: View {
    let configuration: ButtonStyleConfiguration
    let size: SurprisePillStyle.Size
    @Environment(\.isFocused) private var focused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        configuration.label
            .font(.system(size: Theme.px(size == .home ? 15 : 16), weight: .semibold))
            .labelStyle(SurpriseLabelStyle())
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(focused ? SurpriseLook.ink : SurpriseLook.offWhite)
            .padding(.horizontal, Theme.px(size == .home ? 18 : 16))
            .frame(height: Theme.px(size == .home ? 40 : 44))
            .frame(maxWidth: size == .genre ? .infinity : nil)
            .background { background }
            .overlay {
                Capsule().strokeBorder(.white.opacity(focused ? 0 : 0.14), lineWidth: Theme.px(1))
            }
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.97 : (focused ? 1.06 : 1)))
            .shadow(color: .black.opacity(focused ? 0.45 : 0), radius: Theme.px(14), y: Theme.px(8))
            .animation(reduceMotion ? nil : SurpriseLook.focusAnimation, value: focused)
            .animation(reduceMotion ? nil : SurpriseLook.focusAnimation, value: configuration.isPressed)
    }

    @ViewBuilder private var background: some View {
        if focused {
            Capsule().fill(SurpriseLook.offWhite)
        } else if reduceTransparency {
            Capsule().fill(SurpriseLook.solidPill)
        } else {
            // One blur, inside the pill only.
            Capsule().fill(.ultraThinMaterial).overlay(Capsule().fill(.white.opacity(0.06)))
        }
    }
}

private struct SurpriseLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Theme.px(8)) {
            configuration.icon.imageScale(.medium)
            configuration.title
        }
    }
}

// MARK: - Genre picker

private enum SurpriseState: Equatable {
    case loadingGenres
    case genres
    case noGenres
    case picking(String)
    case nothing(String)
    case failed
}

struct SurpriseSheet: View {
    let open: (Item) -> Void
    let close: () -> Void

    @EnvironmentObject private var session: Session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var state: SurpriseState = .loadingGenres
    @State private var index = SurpriseGenreIndex([])
    @State private var views: [String: Item] = [:]
    @State private var lastPickId: String?
    @State private var picking: Task<Void, Never>?
    @FocusState private var focusedGenre: String?
    /// KodeLab: review. The genre focus lands on when the grid appears: the last one tried, else the first.
    @State private var landingGenre: String?
    @FocusState private var actionFocused: Bool

    private let columns = [GridItem(.adaptive(minimum: Theme.px(150), maximum: Theme.px(220)), spacing: Theme.px(14))]

    var body: some View {
        ZStack {
            Color.black.opacity(reduceTransparency ? 0.9 : 0.72).ignoresSafeArea()
            VStack(alignment: .leading, spacing: Theme.px(20)) {
                header
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(Theme.px(32))
            .frame(width: Theme.px(920))
            .frame(maxHeight: Theme.px(640))
            .background { panel }
            .overlay {
                RoundedRectangle(cornerRadius: Theme.px(20), style: .continuous)
                    .strokeBorder(.white.opacity(0.08), lineWidth: Theme.px(1))
            }
            .shadow(color: .black.opacity(0.5), radius: Theme.px(40), y: Theme.px(20))
        }
        .foregroundStyle(SurpriseLook.offWhite)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: state)
        .onExitCommand {
            switch state {
            case .nothing, .picking: backToGenres()
            default: close()
            }
        }
        .task { await loadGenres() }
        .onDisappear { picking?.cancel() }
    }

    @ViewBuilder private var panel: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.px(20), style: .continuous)
        if reduceTransparency {
            shape.fill(SurpriseLook.surface)
        } else {
            shape.fill(.regularMaterial).overlay(shape.fill(SurpriseLook.ink.opacity(0.55)))
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.px(14)) {
            Image(systemName: "dice")
                .font(.system(size: Theme.px(24), weight: .semibold))
            VStack(alignment: .leading, spacing: Theme.px(4)) {
                Text(L("Surprise Me"))
                    .font(.system(size: Theme.px(26), weight: .bold))
                Text(L("Pick a genre and we'll choose a title for you."))
                    .font(.system(size: Theme.px(15)))
                    .foregroundStyle(SurpriseLook.offWhite.opacity(0.6))
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .loadingGenres:
            skeletonGrid.transition(.opacity)
        case .genres:
            genreGrid.transition(.opacity)
        case .noGenres:
            message(L("No genres to pick from yet"), action: L("Close"), perform: close)
        case .picking(let genre):
            pickingCard(genre).transition(.opacity)
        case .nothing:
            message(L("Nothing in that genre yet"), action: L("Try another"), perform: backToGenres)
        case .failed:
            message(L("Couldn't reach the server"), action: L("Try again")) {
                Task { await loadGenres(force: true) }
            }
        }
    }

    /// Placeholder pills where the genres will be, never a spinner.
    private var skeletonGrid: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.px(14)) {
            ForEach(0..<15, id: \.self) { slot in
                Capsule()
                    .fill(.white.opacity(0.06))
                    .frame(height: Theme.px(44))
                    // Uneven widths read as text to come, not empty boxes.
                    .padding(.trailing, Theme.px([0, 24, 12, 36, 8][slot % 5]))
            }
        }
        .accessibilityLabel(L("Loading genres"))
    }

    private var genreGrid: some View {
        ScrollView {
            LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.px(14)) {
                ForEach(index.names, id: \.self) { genre in
                    Button { pick(genre) } label: { Text(genre) }
                        .buttonStyle(SurprisePillStyle(size: .genre))
                        .focused($focusedGenre, equals: genre)
                }
            }
            // Room for a focused pill's lift and shadow.
            .padding(Theme.px(10))
        }
        // KodeLab: review. Focus a pill as the grid appears (it loads after the cover is up, with
        // nothing focusable before it), as the version list and choosers do.
        .onAppear {
            focusedGenre = landingGenre ?? index.names.first
            landingGenre = nil
        }
        .scrollClipDisabled()
        .padding(-Theme.px(10))
    }

    private func pickingCard(_ genre: String) -> some View {
        HStack(spacing: Theme.px(24)) {
            // A poster-shaped placeholder where the pick will be.
            RoundedRectangle(cornerRadius: Theme.px(12), style: .continuous)
                .fill(.white.opacity(0.06))
                .frame(width: Theme.px(120), height: Theme.px(180))
            VStack(alignment: .leading, spacing: Theme.px(12)) {
                Text(L("Picking something in %@", genre))
                    .font(.system(size: Theme.px(20), weight: .semibold))
                Capsule().fill(.white.opacity(0.06)).frame(width: Theme.px(260), height: Theme.px(14))
                Capsule().fill(.white.opacity(0.06)).frame(width: Theme.px(180), height: Theme.px(14))
            }
        }
        .padding(.vertical, Theme.px(8))
        .accessibilityElement(children: .combine)
    }

    private func message(_ text: String, action: String, perform: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: Theme.px(20)) {
            Text(text)
                .font(.system(size: Theme.px(20), weight: .semibold))
            Button(action: perform) {
                Label(action, systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(SurprisePillStyle(size: .home))
            .focused($actionFocused)
        }
        .padding(.vertical, Theme.px(24))
        .transition(.opacity)
        .onAppear { actionFocused = true }
    }

    // MARK: Data

    private func backToGenres() {
        picking?.cancel()
        let last: String? = {
            if case .nothing(let genre) = state { return genre }
            if case .picking(let genre) = state { return genre }
            return nil
        }()
        state = index.names.isEmpty ? .noGenres : .genres
        landingGenre = last // KodeLab: review, the grid focuses it as it appears
        if let last { focusedGenre = last }
    }

    /// Each library's genres, from the same /Genres call its genre tabs use, merged by name.
    private func loadGenres(force: Bool = false) async {
        guard let client = session.client, let userId = session.userId else { state = .failed; return }
        let key = "\(client.base.absoluteString)|\(userId)"
        if !force, let cached = SurpriseCache.entry, cached.key == key,
           Date().timeIntervalSince(cached.date) < SurpriseCache.lifetime {
            index = cached.index
            views = cached.views
            state = index.names.isEmpty ? .noGenres : .genres
            return
        }
        state = .loadingGenres
        do {
            let result: ItemsResult = try await client.get("/UserViews", ["userId": userId])
            // Movies, shows and mixed libraries; collections hold folders, not titles.
            let libraries = (result.items ?? []).filter { isBrowsable($0) && !isSportsView($0) && $0.collectionType != "boxsets" }
            var lists: [Int: [Item]] = [:]
            await withTaskGroup(of: (Int, [Item]).self) { group in
                for (position, view) in libraries.enumerated() {
                    group.addTask {
                        let genres: ItemsResult? = try? await client.get("/Genres", ["userId": userId, "ParentId": view.id])
                        return (position, genres?.items ?? [])
                    }
                }
                for await (position, genres) in group { lists[position] = genres }
            }
            guard !Task.isCancelled else { return }
            let built = SurpriseGenreIndex(libraries.enumerated().map { position, view in
                (source: view.id, genres: (lists[position] ?? []).map { (id: Optional($0.id), name: $0.name) })
            })
            let byId = Dictionary(libraries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            SurpriseCache.entry = .init(key: key, date: Date(), index: built, views: byId)
            index = built
            views = byId
            state = built.names.isEmpty ? .noGenres : .genres
        } catch let failure as JellyfinError where failure.status == 401 {
            session.expired()
        } catch {
            guard !Task.isCancelled else { return }
            AppLog.warn("surprise", "genres: \(error.localizedDescription)")
            state = .failed
        }
    }

    private func pick(_ genre: String) {
        picking?.cancel()
        state = .picking(genre)
        picking = Task { await pickTitle(in: genre) }
    }

    /// A random movie or show in the genre: one of its libraries at random, then one of up to 20 titles.
    private func pickTitle(in genre: String) async {
        guard let client = session.client, let userId = session.userId else { state = .failed; return }
        var rng = SystemRandomNumberGenerator()
        // Libraries in random order; a few at most, so an empty one doesn't end the search.
        let sources = Array(index.sources(for: genre).shuffled(using: &rng).prefix(4))
        var reached = false
        /// A watched title, opened only where nothing unwatched turned up.
        var watchedOne: Item?
        for source in sources {
            guard let view = views[source.source] else { continue }
            let result: ItemsResult? = try? await client.get("/Items", [
                "userId": userId,
                "ParentId": view.id,
                "IncludeItemTypes": libraryTypes(view),
                "GenreIds": source.genreId,
                "Genres": source.genreId == nil ? genre : nil,
                "Recursive": "true",
                "Limit": "20",
                // A stock server shuffles for us; an AIOStreams catalog keeps its own order.
                "SortBy": session.isStock ? "Random" : nil,
            ])
            guard !Task.isCancelled, state == .picking(genre) else { return }
            guard let result else { continue }
            reached = true
            let eligible = (result.items ?? []).filter { surpriseEligible(type: $0.type) }
            let fresh = eligible.filter { $0.userData?.played != true }
            if fresh.isEmpty, watchedOne == nil {
                let id = surprisePick(eligible.map(\.id), avoiding: lastPickId, using: &rng)
                watchedOne = eligible.first { $0.id == id }
            }
            if let id = surprisePick(fresh.map(\.id), avoiding: lastPickId, using: &rng),
               let item = eligible.first(where: { $0.id == id }) {
                lastPickId = id
                open(item)
                return
            }
        }
        if let watchedOne {
            lastPickId = watchedOne.id
            open(watchedOne)
            return
        }
        state = (reached || sources.isEmpty) ? .nothing(genre) : .failed
    }
}
