import SwiftUI

// KodeLab: sleep timer. One timer for the app, so it carries on from one episode to the next. It only
// closes the player, as Back does, so the place is kept and the Apple TV goes to sleep by its own setting.

@MainActor final class SleepTimer: ObservableObject {
    static let shared = SleepTimer()

    @Published private(set) var choice: SleepChoice = .off
    @Published private(set) var endsAt: Date?
    @Published private(set) var phase: SleepPhase = .idle
    private var ticking: Task<Void, Never>?

    private init() {}

    func set(_ next: SleepChoice) {
        ticking?.cancel()
        ticking = nil
        choice = next
        if case .minutes(let minutes) = next {
            endsAt = Date().addingTimeInterval(Double(minutes) * 60)
        } else {
            endsAt = nil
        }
        phase = sleepPhase(endsAt: endsAt, now: Date())
        guard endsAt != nil else { return }
        ticking = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { return }
                let now = sleepPhase(endsAt: self.endsAt, now: Date())
                if now != self.phase { self.phase = now }
                guard now == .due else { continue }
                // In the Picture in Picture window there is no player screen to close.
                if TVPictureInPicture.shared.model != nil {
                    TVPictureInPicture.shared.stop()
                    self.set(.off)
                }
                return
            }
        }
    }

    /// A timer that ran out with nothing playing doesn't stop the next thing played.
    func playerOpened() { if phase == .due { set(.off) } }

    /// Leaving the title it was set for ends "End of episode".
    func playerClosed() { if choice == .endOfTitle { set(.off) } }
}
