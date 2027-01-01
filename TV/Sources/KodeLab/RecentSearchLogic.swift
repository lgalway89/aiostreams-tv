import Foundation

// KodeLab: recent searches. Foundation only, so tools/kodelab-tests can compile it.

/// The searches kept, newest first, once `term` is used. One differing only in case or accents moves up
/// rather than showing twice, and what was typed on the way to it ("bat" before "batman") goes.
func recentSearches(adding term: String, to list: [String], limit: Int = 8) -> [String] {
    let term = term.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    guard term.count >= 2 else { return list }
    let fold = { (text: String) in text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
    let key = fold(term)
    // Only the latest one can be a half typed form of this one.
    let rest = list.enumerated().filter { at, old in
        let old = fold(old)
        return old != key && !(at == 0 && key.hasPrefix(old) && !key.hasPrefix(old + " "))
    }.map(\.element)
    return Array(([term] + rest).prefix(limit))
}
