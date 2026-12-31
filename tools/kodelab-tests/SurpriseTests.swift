import Foundation
// KodeLab: Surprise Me. Checks for TV/Sources/KodeLab/SurpriseLogic.swift.

/// A seeded generator, so a pick can be repeated.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

func runSurpriseTests() {
    var rng = SeededGenerator(state: 42)

    // surprisePick
    check(surprisePick([Int](), using: &rng) == nil, "surprise: empty pick is nil")
    let one = surprisePick([1, 2, 3], using: &rng)
    check(one.map { [1, 2, 3].contains($0) } == true, "surprise: seeded pick is one of the items")
    var seen = Set<Int>()
    for _ in 0..<200 { if let n = surprisePick([1, 2, 3], using: &rng) { seen.insert(n) } }
    check(seen == [1, 2, 3], "surprise: every item can come up")

    // Not the same title twice in a row, unless it's the only one.
    var repeats = 0
    for _ in 0..<200 where surprisePick(["a", "b", "c"], avoiding: "b", using: &rng) == "b" { repeats += 1 }
    check(repeats == 0, "surprise: avoids the last pick when there's another")
    check(surprisePick(["b"], avoiding: "b", using: &rng) == "b", "surprise: the only title still comes up")
    check(surprisePick([String](), avoiding: "b", using: &rng) == nil, "surprise: avoiding on empty is nil")

    // surpriseGenres
    check(surpriseGenres(["Drama", "drama", " ", "Action"]) == ["Action", "Drama"], "surprise: genres dedupe, sort, drop blank")
    check(surpriseGenres([]) == [], "surprise: no genres")
    check(surpriseGenres(["None", "Comedy", "  Sci-Fi  ", "comedy"]) == ["Comedy", "Sci-Fi"], "surprise: drops None, trims")
    check(surpriseGenres(["action", "Action"]) == ["action"], "surprise: first spelling wins")

    // surpriseEligible: only a movie or a show, never an episode or a folder.
    check(surpriseEligible(type: "Movie"), "surprise: movie eligible")
    check(surpriseEligible(type: "Series"), "surprise: series eligible")
    check(!surpriseEligible(type: "Episode"), "surprise: episode not eligible")
    check(!surpriseEligible(type: "BoxSet"), "surprise: boxset not eligible")
    check(!surpriseEligible(type: nil), "surprise: unknown type not eligible")

    // SurpriseGenreIndex: which libraries hold each genre, by its id there.
    let index = SurpriseGenreIndex([
        (source: "movies", genres: [(id: "g1", name: "Drama"), (id: "g2", name: "Action"), (id: "g0", name: "None")]),
        (source: "shows", genres: [(id: "g9", name: "drama"), (id: nil, name: " ")]),
        (source: "empty", genres: []),
    ])
    check(index.names == ["Action", "Drama"], "surprise: index names")
    let drama = index.sources(for: "DRAMA")
    check(drama.map(\.source) == ["movies", "shows"], "surprise: genre found in both libraries, in order")
    check(drama.map(\.genreId) == ["g1", "g9"], "surprise: each library's own genre id")
    check(index.sources(for: "Action").map(\.source) == ["movies"], "surprise: action only in movies")
    check(index.sources(for: "Horror").isEmpty, "surprise: unknown genre has no libraries")
    check(SurpriseGenreIndex([]).names.isEmpty, "surprise: empty index")
}
