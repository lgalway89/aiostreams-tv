import Foundation
import UIKit

// LG build: the Sports tab's data, from sports-hub on the AIOStreams server's own machine.

struct SportsTeam: Decodable, Hashable, Identifiable {
    var id: String
    var name: String
    var short: String
    var crest: String?
}

struct SportsLeague: Decodable, Hashable {
    var id: String
    var name: String
}

struct SportsEvent: Decodable, Hashable, Identifiable {
    struct Score: Decodable, Hashable {
        var home: Int
        var away: Int
    }

    var id: String
    var sport: String
    var league: SportsLeague
    var title: String
    /// A Formula 1 session, such as Qualifying.
    var session: String?
    /// The service's path to a competition's or show's logo, where there aren't two sides.
    var logo: String?
    var home: SportsTeam?
    var away: SportsTeam?
    /// UK time and day, worked out by the service so both apps agree.
    var time: String
    var day: String
    var status: String
    var statusText: String
    /// Sent only to a profile that shows scores.
    var score: Score?
}

struct SportsGroup: Decodable, Hashable {
    var title: String
    var events: [SportsEvent]
}

struct SportsSection: Decodable, Hashable, Identifiable {
    var id: String
    var name: String
    var count: Int
    var groups: [SportsGroup]
}

struct SportsProfile: Decodable, Hashable {
    var showScores: Bool
}

struct SportsSource: Decodable, Hashable {
    var id: String
    var ok: Bool
    var message: String?
}

struct SportsBoard: Decodable, Hashable {
    struct Home: Decodable, Hashable {
        var live: [SportsEvent]
    }

    var profile: SportsProfile
    var sources: [SportsSource]
    var sections: [SportsSection]
    var home: Home
}

/// A channel showing a game, by the id AIOStreams' Live TV knows it by.
struct GameChannel: Decodable, Hashable, Identifiable {
    var id: String
    var name: String
    /// What its guide says is on, for a channel that is always there.
    var note: String?
}

struct GameChannels: Decodable, Hashable {
    /// `ready` has a channel sure enough to play; `choose` only has ones to ask about.
    var state: String
    var message: String?
    var channels: [GameChannel]
}

@MainActor
final class SportsStore: ObservableObject {
    static let shared = SportsStore()

    @Published private(set) var board: SportsBoard?
    /// The service didn't answer the last time it was asked.
    @Published private(set) var failed = false

    private static let port = 43805
    private var host: String?
    private var userId: String?

    /// A session of its own, which keeps nothing: the server asks for https by its name, and the
    /// service, on another port there, speaks plain http.
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()

    /// Keeps the fixtures fresh for this profile until cancelled.
    func run(client: JellyfinClient, userId: String) async {
        if self.userId != userId { board = nil }
        host = client.base.host
        self.userId = userId
        LiveScores.use(userId)
        while !Task.isCancelled {
            await load()
            try? await Task.sleep(for: .seconds(60))
        }
    }

    /// Signed out or switching profile: scores are hidden until the next one's choice is known.
    func stop() { LiveScores.use(nil) }

    func load() async {
        guard let userId else { return }
        do {
            let fresh: SportsBoard = try await ask("GET", "sports", [])
            guard userId == self.userId else { return }
            LiveScores.note(userId, shown: fresh.profile.showScores)
            // Set only on a change, so the focused card stays where it is.
            if fresh != board { board = fresh }
            if failed { failed = false }
        } catch {
            guard !Task.isCancelled else { return }
            AppLog.warn("sports", "fixtures didn't load: \(error.localizedDescription)")
            failed = true
        }
    }

    /// The channels showing a game, best first.
    func channels(for event: SportsEvent) async throws -> GameChannels {
        try await ask("GET", "channels", [URLQueryItem(name: "event", value: event.id)])
    }

    /// Shows or hides scores for this profile.
    func showScores(_ on: Bool) {
        struct Answer: Decodable { var profile: SportsProfile }
        Task {
            let query = [URLQueryItem(name: "kind", value: "scores"), URLQueryItem(name: "on", value: on ? "1" : "0")]
            do {
                let _: Answer = try await ask("POST", "profile", query)
            } catch {
                AppLog.warn("sports", "a change didn't save: \(error.localizedDescription)")
                failed = true
                return
            }
            await load()
        }
    }

    private var logos: [String: UIImage] = [:]

    /// A logo the service named, kept until the app closes.
    func logo(_ path: String) async -> UIImage? {
        if let kept = logos[path] { return kept }
        let root = "/api/v1/"
        guard path.hasPrefix(root), let data = try? await send("GET", String(path.dropFirst(root.count)), []),
              let image = await UIImage(data: data)?.byPreparingForDisplay() else { return nil }
        logos[path] = image
        return image
    }

    private func ask<T: Decodable>(_ method: String, _ path: String, _ query: [URLQueryItem]) async throws -> T {
        try JSONDecoder().decode(T.self, from: await send(method, path, query))
    }

    private func send(_ method: String, _ path: String, _ query: [URLQueryItem]) async throws -> Data {
        guard let host, let userId, let address = await Self.address(of: host) else { throw URLError(.cannotFindHost) }
        var components = URLComponents()
        components.scheme = "http"
        components.host = address
        components.port = Self.port
        components.path = "/api/v1/" + path
        components.queryItems = [URLQueryItem(name: "profile", value: userId)] + query
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// The server's IPv4 address, looked up each time as it differs at home and over Tailscale.
    private nonisolated static func address(of host: String) async -> String? {
        await Task.detached(priority: .userInitiated) {
            var hints = addrinfo()
            hints.ai_family = AF_INET
            hints.ai_socktype = SOCK_STREAM
            var found: UnsafeMutablePointer<addrinfo>?
            guard getaddrinfo(host, nil, &hints, &found) == 0, let first = found else { return nil }
            defer { freeaddrinfo(found) }
            var name = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(first.pointee.ai_addr, first.pointee.ai_addrlen, &name, socklen_t(name.count),
                              nil, 0, NI_NUMERICHOST) == 0 else { return nil }
            return String(cString: name)
        }.value
    }
}
