import Foundation

// KodeLab: Smarter Continue watching. Foundation only, so tools/kodelab-tests can compile it.
// A view filter on this Apple TV: nothing here writes, marks or deletes watch progress.

enum KodeLabContinue {
    /// Titles untouched this many days or more leave Continue watching (when hiding is on).
    static let staleDays = 30
    /// Device-local settings, never synced.
    static let hideStaleKey = "kodelab.cw.hideStale"
    static let unhiddenKey = "kodelab.cw.unhidden"
}

/// Splits Continue watching's ids into the ones shown and the ones hidden, both in their original order.
/// Hidden means hiding is on, it has a last played date, that date is `staleDays` or more days before `now`,
/// and it wasn't put back with Show again. No last played date never hides.
func continueVisible(_ ids: [(id: String, lastPlayed: Date?)], now: Date, staleDays: Int, hideStale: Bool,
                     unhidden: Set<String>) -> (visible: [String], hidden: [String]) {
    let limit = TimeInterval(staleDays) * 86_400
    var visible: [String] = []
    var hidden: [String] = []
    for entry in ids {
        let stale = hideStale && !unhidden.contains(entry.id)
            && entry.lastPlayed.map { now.timeIntervalSince($0) >= limit } == true
        if stale { hidden.append(entry.id) } else { visible.append(entry.id) }
    }
    return (visible, hidden)
}

/// A next-up episode is new when the server says it aired after the show was last watched, and it has aired.
/// Either date missing means no tag: it never guesses.
func hasNewEpisode(nextUpPremiere: Date?, showWatchedAt: Date?, now: Date = Date()) -> Bool {
    guard let aired = nextUpPremiere, let watched = showWatchedAt else { return false }
    return aired > watched && aired <= now
}

/// Whole days from a date to now, for "Last watched 41 days ago".
func daysSince(_ date: Date?, now: Date) -> Int? {
    guard let date else { return nil }
    return max(0, Int(now.timeIntervalSince(date) / 86_400))
}
