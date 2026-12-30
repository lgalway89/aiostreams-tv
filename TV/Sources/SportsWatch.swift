import SwiftUI

// LG build: pressing a game plays the channel showing it; holding it lists them. English only.

/// Finds a game's channels and plays one, for a page of games.
@MainActor
final class GameWatcher: ObservableObject {
    /// The channels to pick from, over the page.
    struct Choice: Identifiable {
        let id = UUID()
        let event: SportsEvent
        let found: GameChannels
    }

    @Published var choice: VersionChoice?
    @Published var choosing: Choice?
    /// A line said at the foot of the page.
    @Published private(set) var notice: String?
    private var busy = false
    private var clearing: Task<Void, Never>?

    func watch(_ event: SportsEvent, list: Bool, session: Session) {
        once {
            let found = try await SportsStore.shared.channels(for: event)
            guard let best = found.channels.first else {
                self.say(found.message ?? "No channel is showing this.")
                return
            }
            if list || found.state != "ready" {
                self.say(nil)
                self.choosing = Choice(event: event, found: found)
            } else {
                try await self.start(best, session: session)
            }
        }
    }

    func play(_ channel: GameChannel, session: Session) {
        once { try await self.start(channel, session: session) }
    }

    /// A channel Live TV listed.
    func play(_ channel: Item, mode: PlayMode) {
        RecentChannels.note(channel.id)
        choice = VersionChoice(item: channel, startMs: nil, mode: mode)
    }

    private func once(_ work: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        say("Finding a channel…", clears: false)
        Task {
            do { try await work() } catch {
                AppLog.warn("sports", "no channel for a game: \(error.localizedDescription)")
                say("Couldn't find a channel. Try again in a moment.")
            }
            busy = false
        }
    }

    private func start(_ channel: GameChannel, session: Session) async throws {
        guard let client = session.client, let userId = session.userId else { throw URLError(.userAuthenticationRequired) }
        let item = try await Self.item(channel.id, client: client, userId: userId)
        say(nil)
        play(item, mode: .straight)
    }

    /// The channel as Live TV has it. The server knows one only once it has listed it.
    private static func item(_ id: String, client: JellyfinClient, userId: String) async throws -> Item {
        if let item: Item = try? await client.get("/LiveTv/Channels/" + id, ["userId": userId]) { return item }
        let _: ItemsResult = try await client.get("/LiveTv/Channels", ["userId": userId, "StartIndex": "0", "Limit": "500",
                                                                      "AddCurrentProgram": "false"])
        return try await client.get("/LiveTv/Channels/" + id, ["userId": userId])
    }

    private func say(_ text: String?, clears: Bool = true) {
        clearing?.cancel()
        notice = text
        guard text != nil, clears else { return }
        clearing = Task {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { notice = nil }
        }
    }
}

/// Lets the games on a page be watched: its cards find the watcher in the environment.
private struct WatchesGames: ViewModifier {
    @EnvironmentObject private var session: Session
    @StateObject private var watcher = GameWatcher()
    /// Picked in the list, and played once it has closed, as one screen can't open over another closing.
    @State private var picked: GameChannel?

    func body(content: Content) -> some View {
        content
            .environmentObject(watcher)
            .overlay(alignment: .bottom) {
                if let notice = watcher.notice {
                    Text(notice)
                        .font(Theme.font(Theme.base, .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, Theme.px(20))
                        .padding(.vertical, Theme.px(12))
                        .background(Capsule().fill(Color(white: 17 / 255).opacity(0.95)))
                        .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: Theme.px(1)))
                        .padding(.bottom, Theme.px(40))
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: watcher.notice)
            .fullScreenCover(item: $watcher.choosing, onDismiss: {
                guard let channel = picked else { return }
                picked = nil
                watcher.play(channel, session: session)
            }) { choice in
                ChooseChannelPanel(event: choice.event, found: choice.found) { channel in
                    picked = channel
                    watcher.choosing = nil
                }
                .presentationBackground(.clear)
            }
            .playFlow($watcher.choice)
    }
}

extension View {
    func watchesGames() -> some View { modifier(WatchesGames()) }
}

/// The channels showing a game, best first. Back closes it.
private struct ChooseChannelPanel: View {
    let event: SportsEvent
    let found: GameChannels
    /// The channel picked, or nil to close.
    let done: (GameChannel?) -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            VStack(alignment: .leading, spacing: Theme.px(16)) {
                VStack(alignment: .leading, spacing: Theme.px(4)) {
                    Text(event.title).font(Theme.font(Theme.xl2, .bold))
                    Text(found.message ?? "Choose a channel. The best match is first.")
                        .font(Theme.font(Theme.sm)).foregroundStyle(Theme.gray400)
                }
                ScrollView {
                    VStack(spacing: Theme.px(8)) {
                        ForEach(found.channels) { channel in
                            Button { done(channel) } label: {
                                VStack(alignment: .leading, spacing: Theme.px(2)) {
                                    Text(channel.name).font(Theme.font(Theme.base, .semibold))
                                    if let note = channel.note {
                                        Text(note).font(Theme.font(Theme.sm)).foregroundStyle(Theme.gray400)
                                    }
                                }
                                .lineLimit(1)
                                .foregroundStyle(.white)
                                .padding(.horizontal, Theme.px(16))
                                .padding(.vertical, Theme.px(12))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(RowStyle(radius: Theme.px(10)))
                        }
                    }
                    .padding(Theme.px(8))
                }
                .focusSection()
            }
            .frame(width: Theme.px(640), alignment: .leading)
            .padding(.vertical, Theme.px(64))
            .foregroundStyle(.white)
        }
        .onExitCommand { done(nil) }
    }
}
