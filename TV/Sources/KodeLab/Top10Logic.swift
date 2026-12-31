import Foundation

// KodeLab: Top 10 rows. Foundation-only so tools/kodelab-tests can compile it.

/// Which Top 10 catalog a Home row is.
enum Top10Kind: Equatable { case movies, series }

/// A Top 10 catalog by its row (library) name: "top 10" or "top10" (not "top 100") plus a movie
/// or series/show/tv word. Case and spacing don't matter. Anything else is nil, so it stays a normal row.
func top10Kind(rowName: String) -> Top10Kind? {
    let words = rowName.lowercased()
        .components(separatedBy: CharacterSet.alphanumerics.inverted)
        .filter { !$0.isEmpty }
    let isTop10 = words.contains("top10")
        || zip(words, words.dropFirst()).contains { $0 == "top" && $1 == "10" }
    guard isTop10 else { return nil }
    let movieWords: Set<String> = ["movie", "movies", "film", "films"]
    let seriesWords: Set<String> = ["series", "show", "shows", "tv", "tvshows"]
    // The first kind word named wins, for a name that has both.
    for word in words {
        if movieWords.contains(word) { return .movies }
        if seriesWords.contains(word) { return .series }
    }
    return nil
}

/// The first 10 items in the server's order, ranked 1 to 10. Fewer items rank what there is.
func top10Ranked<T>(_ items: [T]) -> [(rank: Int, item: T)] {
    items.prefix(10).enumerated().map { (rank: $0.offset + 1, item: $0.element) }
}
