import Foundation

/// LG build: scores hidden in Live TV's channels and programmes, wherever the server names them.
/// Hidden unless the signed-in profile is known to show them.
enum LiveScores {
    private static let current = "aioLG.scoresShownNow"
    private static func key(_ userId: String) -> String { "aioLG.scoresShown." + userId }

    static var shown: Bool { UserDefaults.standard.bool(forKey: current) }

    /// Whose choice counts from now on; nobody's hides them.
    static func use(_ userId: String?) {
        UserDefaults.standard.set(userId.map { UserDefaults.standard.bool(forKey: key($0)) } ?? false, forKey: current)
    }

    static func note(_ userId: String, shown: Bool) {
        UserDefaults.standard.set(shown, forKey: key(userId))
        UserDefaults.standard.set(shown, forKey: current)
    }

    /// An answer from the server, without the scores in its channels and programmes.
    static func hiding<T>(in answer: T) -> T {
        guard !shown else { return answer }
        if var result = answer as? ItemsResult {
            result.items = result.items?.map(hide)
            return result as? T ?? answer
        }
        if let item = answer as? Item { return hide(item) as? T ?? answer }
        if let items = answer as? [Item] { return items.map(hide) as? T ?? answer }
        return answer
    }

    private static func hide(_ item: Item) -> Item {
        guard item.isChannel || item.type == "Program" else { return item }
        var item = item
        item.name = item.name.map(SportsSpoilers.hide)
        item.channelName = item.channelName.map(SportsSpoilers.hide)
        item.episodeTitle = item.episodeTitle.map(SportsSpoilers.hide)
        item.overview = item.overview.map(SportsSpoilers.hide)
        if var programme = item.currentProgram {
            programme.name = programme.name.map(SportsSpoilers.hide)
            programme.episodeTitle = programme.episodeTitle.map(SportsSpoilers.hide)
            item.currentProgram = programme
        }
        return item
    }
}
