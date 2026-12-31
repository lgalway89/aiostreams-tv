import Foundation

// KodeLab: Surprise Me. Foundation-only logic, checked by tools/kodelab-tests.

/// One of the items at random, or nil when there are none.
func surprisePick<T>(_ items: [T], using rng: inout some RandomNumberGenerator) -> T? {
    items.randomElement(using: &rng)
}

/// One of the items at random, other than `avoiding` (the last pick) whenever another is there.
func surprisePick<T: Equatable>(_ items: [T], avoiding: T?, using rng: inout some RandomNumberGenerator) -> T? {
    let others = items.filter { $0 != avoiding }
    return surprisePick(others.isEmpty ? items : others, using: &rng)
}

/// The key two spellings of one genre share: trimmed, case-folded.
func surpriseGenreKey(_ name: String) -> String {
    name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
}

/// Genre names to offer: trimmed, one per name whatever its case (the first spelling wins),
/// alphabetical, without blanks or the "None" placeholder a catalog uses for all of it.
func surpriseGenres(_ names: [String]) -> [String] {
    var seen = Set<String>()
    var kept: [String] = []
    for raw in names {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = surpriseGenreKey(name)
        guard !key.isEmpty, key != "none", seen.insert(key).inserted else { continue }
        kept.append(name)
    }
    return kept.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
}

/// Only a movie or a show is a surprise: never an episode, a folder or a collection.
func surpriseEligible(type: String?) -> Bool {
    type == "Movie" || type == "Series"
}

/// Which libraries hold each genre, by the id each library gives it, from each library's /Genres.
struct SurpriseGenreIndex {
    struct Source: Equatable {
        let source: String
        let genreId: String?
    }

    let names: [String]
    private let byKey: [String: [Source]]

    init(_ lists: [(source: String, genres: [(id: String?, name: String?)])]) {
        var byKey: [String: [Source]] = [:]
        var all: [String] = []
        for list in lists {
            for genre in list.genres {
                guard let name = genre.name else { continue }
                let key = surpriseGenreKey(name)
                guard !key.isEmpty, key != "none" else { continue }
                all.append(name)
                if byKey[key]?.contains(where: { $0.source == list.source }) != true {
                    byKey[key, default: []].append(Source(source: list.source, genreId: genre.id))
                }
            }
        }
        self.names = surpriseGenres(all)
        self.byKey = byKey
    }

    /// The libraries holding a genre, in the configuration's order.
    func sources(for name: String) -> [Source] {
        byKey[surpriseGenreKey(name)] ?? []
    }
}
