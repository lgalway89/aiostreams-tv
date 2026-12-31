import Foundation

// KodeLab: auto skip intro and recap (premium pass, build 248.3).

/// The device-local switch "Auto skip intro & recap". Off by default; never synced.
enum KodeLabAutoSkip {
    static let key = "kodelab.autoSkipIntroRecap"
    /// Read when a segment starts, so a change in Settings applies to the next one.
    static var enabled: Bool { UserDefaults.standard.bool(forKey: key) }
}

/// What the player does as a segment starts. With auto skip on, an Intro or Recap is skipped;
/// everything else, and everything with it off, keeps the synced per-segment setting (`ask`,
/// `skip` or `none`) unchanged. Types are the player's exact strings (Jellyfin.swift MediaSegment).
func kodelabSegmentAction(type: String, synced: String, autoSkip: Bool) -> String {
    if autoSkip && (type == "Intro" || type == "Recap") { return "skip" }
    return synced
}

/// The Skip button's English title, the key the app localises with `L(_:)`.
func kodelabSkipTitle(_ type: String) -> String {
    switch type {
    case "Intro": return "Skip Intro"
    case "Recap": return "Skip Recap"
    case "Outro": return "Skip Credits"
    case "Preview": return "Skip Preview"
    case "Commercial": return "Skip Ad"
    default: return "Skip"
    }
}
