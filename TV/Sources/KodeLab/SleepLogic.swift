import Foundation

// KodeLab: sleep timer. Foundation only, so tools/kodelab-tests can compile it.

/// What the sleep timer is set to.
enum SleepChoice: Equatable {
    case off
    case minutes(Int)
    /// The episode or movie playing now is the last one.
    case endOfTitle
}

/// The lengths the player offers, in minutes.
let sleepLengths = [15, 30, 45, 60, 90]

enum SleepPhase: Equatable {
    case idle, counting, lastMinute, due
}

/// Where a timer that ends at `endsAt` stands. With no end it is idle.
func sleepPhase(endsAt: Date?, now: Date) -> SleepPhase {
    guard let endsAt else { return .idle }
    let left = endsAt.timeIntervalSince(now)
    return left <= 0 ? .due : left <= 60 ? .lastMinute : .counting
}
