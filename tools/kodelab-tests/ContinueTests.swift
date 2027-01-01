import Foundation

// Task 4: Smarter Continue watching. A view filter only; progress is never touched.
func runContinueTests() {
    let day: TimeInterval = 86_400
    let now = Date(timeIntervalSince1970: 1_797_638_400) // 2026-12-19T00:00:00Z
    let rows: [(id: String, lastPlayed: Date?)] = [
        ("old", now.addingTimeInterval(-31 * day)),
        ("recent", now.addingTimeInterval(-29 * day)),
        ("never", nil),
        ("edge", now.addingTimeInterval(-30 * day)),
        ("older", now.addingTimeInterval(-90 * day)),
    ]
    let staleDays = KodeLabContinue.staleDays
    check(staleDays == 30, "continue: stale threshold is 30 days")

    let split = continueVisible(rows, now: now, staleDays: staleDays, hideStale: true, unhidden: [])
    check(split.hidden.contains("old"), "continue: played 31 days ago is hidden")
    check(split.visible.contains("recent"), "continue: played 29 days ago is visible")
    check(split.visible.contains("never"), "continue: no last played date is never hidden")
    check(split.hidden.contains("edge"), "continue: exactly 30 days is hidden")
    check(split.visible == ["recent", "never"], "continue: visible keeps order")
    check(split.hidden == ["old", "edge", "older"], "continue: hidden keeps order")

    let unhid = continueVisible(rows, now: now, staleDays: staleDays, hideStale: true, unhidden: ["old"])
    check(unhid.visible == ["old", "recent", "never"], "continue: an unhidden id stays visible, in order")
    check(!unhid.hidden.contains("old"), "continue: an unhidden id is not in the hidden list")

    let off = continueVisible(rows, now: now, staleDays: staleDays, hideStale: false, unhidden: [])
    check(off.hidden.isEmpty, "continue: hideStale off hides nothing")
    check(off.visible == rows.map(\.id), "continue: hideStale off keeps every id in order")

    let future = continueVisible([("skew", now.addingTimeInterval(2 * day))], now: now, staleDays: staleDays, hideStale: true, unhidden: [])
    check(future.visible == ["skew"], "continue: a last played date in the future stays visible")
    check(continueVisible([], now: now, staleDays: staleDays, hideStale: true, unhidden: []) == ([], []),
          "continue: empty in, empty out")

    // New episode: the next-up episode aired after the show was last watched.
    let iso = ISO8601DateFormatter()
    let d = { (text: String) in iso.date(from: text)! }
    check(hasNewEpisode(nextUpPremiere: d("2026-12-10T00:00:00Z"), showWatchedAt: d("2026-12-01T00:00:00Z"), now: now),
          "new episode: aired after last watched")
    check(!hasNewEpisode(nextUpPremiere: d("2026-11-20T00:00:00Z"), showWatchedAt: d("2026-12-01T00:00:00Z"), now: now),
          "new episode: aired before last watched is not new")
    check(!hasNewEpisode(nextUpPremiere: nil, showWatchedAt: d("2026-12-01T00:00:00Z"), now: now), "new episode: nil premiere is false")
    check(!hasNewEpisode(nextUpPremiere: d("2026-12-10T00:00:00Z"), showWatchedAt: nil, now: now), "new episode: nil watched date is false")
    check(!hasNewEpisode(nextUpPremiere: nil, showWatchedAt: nil, now: now), "new episode: both nil is false")
    check(!hasNewEpisode(nextUpPremiere: d("2026-12-25T00:00:00Z"), showWatchedAt: d("2026-12-01T00:00:00Z"), now: now),
          "new episode: not aired yet is not new")
    check(!hasNewEpisode(nextUpPremiere: d("2026-12-01T00:00:00Z"), showWatchedAt: d("2026-12-01T00:00:00Z"), now: now),
          "new episode: same instant is not new")

    // Days since, for the hidden list's "Last watched" line.
    check(daysSince(now.addingTimeInterval(-41 * day - 3600), now: now) == 41, "continue: whole days since last played")
    check(daysSince(nil, now: now) == nil, "continue: no date, no days")
}
