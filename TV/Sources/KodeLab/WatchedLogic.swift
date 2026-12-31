import Foundation

// KodeLab: hide watched. Foundation only, so tools/kodelab-tests can compile it.

let hideWatchedKey = "kodelab.hideWatched"

/// What a random pick draws from: what hasn't been watched, or everything where all of it has.
func unwatchedFirst<T>(_ items: [T], watched: (T) -> Bool) -> [T] {
    let fresh = items.filter { !watched($0) }
    return fresh.isEmpty ? items : fresh
}
