import Foundation

/// LG build: takes scores out of text, by the same rules as sports-hub's hub/spoilers.py and the web
/// app's spoilers.ts; tools/sports-tests/score_vectors.json holds all three to them.
enum SportsSpoilers {
    private static let dash = "[-\\u2010-\\u2015\\u2212]"
    private static let score = try! NSRegularExpression(
        pattern: "(?<![\\d:.,/\\-\\u2013\\u2014])(\\(?\\b\\d{1,3}\\s?\(dash)\\s?\\d{1,3}\\b\\)?)(?![:.,/]?\\d)(?!\\s?\(dash)\\s?\\d)")
    /// Numbers in pairs that aren't scores: "Episodes 1-3", "Under 18-21".
    private static let notAfter = "\\b(episodes?|eps?|parts?|days?|weeks?|matchdays?|rounds?|season|series|ages?|aged|under|top|chapters?|stages?|legs?|holes?|laps?|formation|channels?|numbers?|nos?)\\.?\\s*$"
    private static let never: Set<String> = ["24-7", "50-50", "9-5"]

    static func hide(_ text: String) -> String {
        // Most names have no digits at all.
        guard text.rangeOfCharacter(from: .decimalDigits) != nil else { return text }
        var out = "", from = text.startIndex
        for match in score.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let range = Range(match.range, in: text) else { continue }
            let before = text[..<range.lowerBound], after = text[range.upperBound...]
            let numbers = text[range].split { !$0.isNumber }.joined(separator: "-")
            out += text[from..<range.lowerBound]
            from = range.upperBound
            if never.contains(numbers) || before.range(of: notAfter, options: [.regularExpression, .caseInsensitive]) != nil {
                out += text[range]
                continue
            }
            // Between two names it reads "v"; elsewhere it goes.
            let named = before.hasSuffix(" ") && after.hasPrefix(" ")
                && before.range(of: "\\p{L}\\)?\\s*$", options: .regularExpression) != nil
                && after.range(of: "^\\s*\\(?\\p{L}", options: .regularExpression) != nil
            out += named ? "v" : "\u{2022}-\u{2022}"
        }
        return out + text[from...]
    }
}
