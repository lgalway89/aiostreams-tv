import SwiftUI

// KodeLab: Smarter Continue watching. Holds the device-local settings and the last Continue watching
// list Home built, so Settings can list what's hidden. A view filter only: it never writes, marks or
// deletes watch progress on the server.

@MainActor final class ContinueStore: ObservableObject {
    static let shared = ContinueStore()

    private let defaults = UserDefaults.standard

    /// Hide titles untouched for `KodeLabContinue.staleDays` days. Off until asked for.
    @Published var hideStale: Bool {
        didSet { defaults.set(hideStale, forKey: KodeLabContinue.hideStaleKey) }
    }
    /// Titles put back with Show again, by item id.
    @Published private(set) var unhidden: Set<String>
    /// Continue watching as Home last built it, before the filter.
    @Published private(set) var source: [Item] = []

    /// The signed-in account ("<server host>|<user id>"), so one person's hidden titles and list never
    /// show for another profile or server on this Apple TV.
    private var account = ""
    private var unhiddenKey: String { KodeLabContinue.unhiddenKey + "." + account }

    private init() {
        hideStale = defaults.object(forKey: KodeLabContinue.hideStaleKey) as? Bool ?? false
        unhidden = []
    }

    /// Switches to the account now signed in: forgets the last list and loads that account's titles
    /// put back with Show again. Nothing is kept for no account.
    func use(account next: String) {
        guard next != account else { return }
        // A different person's list goes; the first sign-in keeps the list Home just passed in.
        if !account.isEmpty { source = [] }
        account = next
        unhidden = next.isEmpty ? [] : Set(defaults.stringArray(forKey: unhiddenKey) ?? [])
    }

    /// When it was last watched, as the server says: the show's last watch for a next-up episode,
    /// else the title's own last played date (the same dates mergeRows sorts by).
    static func lastPlayed(_ item: Item) -> Date? {
        parseDate(item.aiostreams?.showWatchedAt ?? item.userData?.lastPlayedDate)
    }

    /// The row split into what shows and what's hidden, each in the row's order.
    func split(_ items: [Item], now: Date = Date()) -> (visible: [Item], hidden: [Item]) {
        let result = continueVisible(items.map { ($0.id, Self.lastPlayed($0)) }, now: now,
                                     staleDays: KodeLabContinue.staleDays, hideStale: hideStale, unhidden: unhidden)
        guard !result.hidden.isEmpty else { return (items, []) }
        let hiddenIds = Set(result.hidden)
        return (items.filter { !hiddenIds.contains($0.id) }, items.filter { hiddenIds.contains($0.id) })
    }

    func visible(_ items: [Item]) -> [Item] { split(items).visible }

    /// What's hidden from the row Home last built.
    var hidden: [Item] { split(source).hidden }

    /// Home's latest row, before the filter.
    func note(_ items: [Item]) {
        if items != source { source = items }
    }

    /// Puts a title back in Continue watching on this Apple TV.
    func showAgain(_ id: String) {
        guard !account.isEmpty, unhidden.insert(id).inserted else { return }
        defaults.set(unhidden.sorted(), forKey: unhiddenKey)
    }

    /// Next-up episodes that aired after their show was last watched, by the server's dates only.
    func newEpisodeIds(_ nextUp: [Item], now: Date = Date()) -> Set<String> {
        Set(nextUp.filter {
            $0.isEpisode && hasNewEpisode(nextUpPremiere: parseDate($0.premiereDate),
                                          showWatchedAt: parseDate($0.aiostreams?.showWatchedAt), now: now)
        }.map(\.id))
    }
}

extension View {
    /// Tells the store Home's Continue watching row, before the filter, whenever it changes.
    func kodelabContinueSource(_ items: [Item]) -> some View {
        onChange(of: items, initial: true) { _, latest in ContinueStore.shared.note(latest) }
    }
}

/// The "New episode" tag over a Continue watching still: off-white, small, never red.
struct NewEpisodeTag: View {
    var body: some View {
        Text(L("New episode"))
            .font(Theme.font(Theme.xs, .semibold))
            .foregroundStyle(Color(red: 12 / 255, green: 12 / 255, blue: 12 / 255))
            .padding(.horizontal, Theme.px(8))
            .padding(.vertical, Theme.px(3))
            .background(Capsule().fill(Color(red: 239 / 255, green: 239 / 255, blue: 239 / 255)))
            .shadow(color: .black.opacity(0.35), radius: Theme.px(4), y: Theme.px(1))
            .padding(Theme.px(8))
            .accessibilityLabel(L("New episode"))
    }
}
