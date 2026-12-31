import Foundation
// KodeLab: sleep timer, recent searches, hide watched.

func runNightlyTests() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    check(sleepPhase(endsAt: nil, now: now) == .idle, "sleep: no end is idle")
    check(sleepPhase(endsAt: now.addingTimeInterval(1800), now: now) == .counting, "sleep: half an hour left counts")
    check(sleepPhase(endsAt: now.addingTimeInterval(61), now: now) == .counting, "sleep: 61 seconds still counts")
    check(sleepPhase(endsAt: now.addingTimeInterval(60), now: now) == .lastMinute, "sleep: 60 seconds is the last minute")
    check(sleepPhase(endsAt: now, now: now) == .due, "sleep: due at the end")
    check(sleepPhase(endsAt: now.addingTimeInterval(-9000), now: now) == .due, "sleep: due long after, as when the box slept")
    check(sleepLengths.contains(30) && sleepLengths.contains(60) && sleepLengths == sleepLengths.sorted(), "sleep: lengths")

    check(recentSearches(adding: "Dune", to: []) == ["Dune"], "recent: first")
    check(recentSearches(adding: " the   bear ", to: ["Dune"]) == ["the bear", "Dune"], "recent: newest first, spaces tidied")
    check(recentSearches(adding: "dune", to: ["Heat", "Dune"]) == ["dune", "Heat"], "recent: same one moves up")
    check(recentSearches(adding: "Amelie", to: ["Amélie"]) == ["Amelie"], "recent: accents don't make two")
    check(recentSearches(adding: "batman", to: ["bat", "Heat"]) == ["batman", "Heat"], "recent: half typed one goes")
    check(recentSearches(adding: "dune part two", to: ["dune"]) == ["dune part two", "dune"], "recent: a whole word stays")
    check(recentSearches(adding: "batman", to: ["Heat", "bat"]) == ["batman", "Heat", "bat"], "recent: an older search stays")
    check(recentSearches(adding: "a", to: ["Heat"]) == ["Heat"], "recent: one letter isn't a search")
    check(recentSearches(adding: "   ", to: ["Heat"]) == ["Heat"], "recent: blank isn't a search")
    let nine = (1...9).reduce(into: [String]()) { $0 = recentSearches(adding: "film \($1)", to: $0) }
    check(nine.count == 8 && nine.first == "film 9" && !nine.contains("film 1"), "recent: keeps eight")

    check(unwatchedFirst([1, 2, 3, 4]) { $0 % 2 == 0 } == [1, 3], "watched: a pick leaves out watched")
    check(unwatchedFirst([2, 4]) { $0 % 2 == 0 } == [2, 4], "watched: all watched falls back to all")
    check(unwatchedFirst([Int]()) { _ in true } == [], "watched: nothing is nothing")
}
