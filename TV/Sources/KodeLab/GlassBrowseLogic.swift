import Foundation

// KodeLab: glass home. What the Movies, Series and Anime pages offer in their dropdowns and which lists
// they draw from. Foundation only, so tools/kodelab-tests can compile it. The lists are the ones inside
// the Streaming Services folders ("Popular Movies", "Action Series"), read as they are, never changed.

enum GlassBrowseKind: String, CaseIterable, Hashable {
    case movies, series, anime
}

enum GlassMedium: String, Hashable {
    case movies, series
}

/// One list inside a service's folder.
struct GlassSource: Hashable {
    let providerId: String
    let provider: String
    let id: String
    let name: String
    let genre: String?
    let medium: GlassMedium?
    /// "Popular", "Action": the name without its Movies or Series.
    let label: String
    /// A ranking such as Popular or New, rather than a genre.
    let isList: Bool

    init(providerId: String, provider: String, id: String, name: String, genre: String?, collectionType: String?) {
        self.providerId = providerId
        self.provider = provider
        self.id = id
        self.name = name
        self.genre = genre
        let read = glassLabel(name)
        label = read.label
        isList = read.isList
        switch collectionType {
        case "movies": medium = .movies
        case "tvshows": medium = .series
        default: medium = read.medium
        }
    }
}

/// The rankings, in the order the dropdown lists them.
let glassLists = ["Popular", "Trending", "New", "Top Rated", "Top 10"]

/// "Action Movies" is the genre Action; "New Docuseries" is the list New.
func glassLabel(_ name: String) -> (label: String, medium: GlassMedium?, isList: Bool) {
    var words = name.split(whereSeparator: \.isWhitespace).map(String.init)
    var medium: GlassMedium?
    if words.count > 1, let last = words.last?.lowercased() {
        if ["movies", "movie", "films"].contains(last) { medium = .movies }
        if ["series", "shows", "tv"].contains(last) { medium = .series }
        if medium != nil { words.removeLast() }
    }
    let label = words.joined(separator: " ")
    let low = label.lowercased()
    for list in glassLists where low == list.lowercased() || low.hasPrefix(list.lowercased() + " ") {
        return (list, medium, true)
    }
    return (label, medium, false)
}

struct GlassSelection: Hashable {
    /// Nil is every service.
    var providerId: String?
    var list: String?
    var genre: String?
    /// One of the account's own catalogs, in place of the services' lists.
    var viewId: String?
}

struct GlassBrowseIndex {
    let kind: GlassBrowseKind
    /// What this page can draw from, in the services' own order.
    let sources: [GlassSource]
    /// How many services one merged list draws from, so a page stays a handful of requests.
    static let mergeLimit = 8

    init(kind: GlassBrowseKind, medium: GlassMedium, sources all: [GlassSource]) {
        self.kind = kind
        let wanted: GlassMedium = kind == .movies ? .movies : kind == .series ? .series : medium
        sources = all.filter { source in
            guard source.medium == nil || source.medium == wanted else { return false }
            return kind != .anime || Self.allAnime(source) || Self.isAnime(source)
        }
    }

    /// Crunchyroll holds nothing but anime, so all of its lists count.
    static func allAnime(_ source: GlassSource) -> Bool {
        normalizeServiceName(source.provider).hasPrefix("crunchyroll")
    }

    private static func isAnime(_ source: GlassSource) -> Bool { source.label.lowercased() == "anime" }

    /// The services with something on this page.
    var providers: [(id: String, name: String)] {
        var seen = Set<String>()
        return sources.filter { seen.insert($0.providerId).inserted }.map { ($0.providerId, $0.provider) }
    }

    private func pool(_ providerId: String?) -> [GlassSource] {
        providerId == nil ? sources : sources.filter { $0.providerId == providerId }
    }

    /// Whether a list's titles go through `glassLooksAnime`: any service's but one that is all anime.
    func screens(_ source: GlassSource) -> Bool { kind == .anime && !Self.allAnime(source) }

    func lists(provider: String?) -> [String] {
        let have = Set(pool(provider).filter(\.isList).map(\.label))
        return glassLists.filter(have.contains)
    }

    func genres(provider: String?) -> [String] {
        // On the Anime page "Anime" is the page itself, not a genre in it.
        let have = pool(provider).filter { !$0.isList && !(kind == .anime && Self.isAnime($0)) }.map(\.label)
        return Array(Set(have)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// The choice as this page can show it: a genre or list the service lacks falls back to its first
    /// list, and only one of the two is ever on.
    func settled(_ selection: GlassSelection) -> GlassSelection {
        guard selection.viewId == nil else {
            return GlassSelection(providerId: nil, list: nil, genre: selection.genre, viewId: selection.viewId)
        }
        var next = selection
        if let id = next.providerId, !providers.contains(where: { $0.id == id }) { next.providerId = nil }
        if let genre = next.genre, genres(provider: next.providerId).contains(genre) {
            next.list = nil
            return next
        }
        next.genre = nil
        let lists = lists(provider: next.providerId)
        if next.list.map(lists.contains) != true { next.list = lists.first }
        if next.list == nil, !hasAnime(next.providerId) { next.genre = genres(provider: next.providerId).first }
        return next
    }

    private func hasAnime(_ providerId: String?) -> Bool {
        kind == .anime && pool(providerId).contains(where: Self.isAnime)
    }

    /// The lists a settled choice reads, one per service.
    func plan(_ selection: GlassSelection) -> [GlassSource] {
        guard selection.viewId == nil else { return [] }
        var seen = Set<String>()
        var picked: [GlassSource] = []
        let pool = pool(selection.providerId)
        func take(_ source: GlassSource) {
            if picked.count < Self.mergeLimit, seen.insert(source.providerId).inserted { picked.append(source) }
        }
        if let genre = selection.genre {
            pool.filter { !$0.isList && $0.label == genre }.forEach(take)
        } else {
            if let list = selection.list { pool.filter { $0.isList && $0.label == list }.forEach(take) }
            // The other services' anime sits in one list each, whatever ranking is on.
            if kind == .anime { pool.filter(Self.isAnime).forEach(take) }
        }
        return picked
    }
}

/// The services' "Anime" lists are any animation, and nothing in them says where a title is from. Its
/// genres tell most family cartoons and sitcoms apart: those are left out of the Anime page.
func glassLooksAnime(_ genres: [String]) -> Bool {
    let has = { (words: [String]) in genres.contains { genre in words.contains { genre.localizedCaseInsensitiveContains($0) } } }
    if has(["kids", "family", "children"]) { return false }
    return !has(["comedy"]) || has(["action", "adventure", "fantasy", "sci-fi", "science fiction"])
}

/// One from each page in turn, leaving out what is already on show or came earlier.
func glassInterleave<T>(_ pages: [[T]], seen: inout Set<String>, id: (T) -> String) -> [T] {
    var merged: [T] = []
    for row in 0..<(pages.map(\.count).max() ?? 0) {
        for page in pages where row < page.count && seen.insert(id(page[row])).inserted {
            merged.append(page[row])
        }
    }
    return merged
}

/// The streaming services among the libraries of folders: the first with at least three known names.
func glassServicesIndex(_ libraries: [[String?]]) -> Int? {
    libraries.firstIndex { names in names.filter { serviceStyle(for: $0) != nil }.count >= 3 }
}

/// The asset name for a service's white logo, or nil where it has none. The logos belong to the services, so
/// this repository leaves them out and the name is typed; add an image set called service-<name> to use one.
func serviceLogoAsset(_ style: ServiceStyle) -> String? {
    let files = [
        "Netflix": "netflix", "Hulu": "hulu", "Prime Video": "primevideo", "Disney+": "disney",
        "HBO Max": "hbomax", "Paramount+": "paramount", "Peacock": "peacock", "Apple TV+": "appletv",
        "Starz": "starz", "Crunchyroll": "crunchyroll", "AMC+": "amc", "discovery+": "discovery",
        "Tubi": "tubi", "Pluto TV": "pluto", "YouTube": "youtube", "MGM+": "mgm", "MUBI": "mubi",
        "Crave": "crave", "Criterion": "criterion", "Curiosity Stream": "curiosity", "hayu": "hayu",
    ]
    return files[style.display].map { "service-\($0)" }
}

/// How large a logo is drawn, so wide wordmarks and tall marks look the same weight in a tile.
/// `aspect` is width over height; the answer is a share of the tile's width and height.
func serviceLogoBox(aspect: Double) -> (width: Double, height: Double) {
    aspect > 3 ? (0.62, 0.36) : aspect > 1.6 ? (0.52, 0.44) : (0.46, 0.56)
}
