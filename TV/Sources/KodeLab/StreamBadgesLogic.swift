import Foundation

// KodeLab: stream badges. Which badges a version earns, from its own data only: the server's media
// streams (height, width, VideoRangeType, audio profile and title), the `aiostreams` extension
// (resolution, usenet) and cache tokens the formatter writes into the name or description.
// Formatter words like "4K", "HDR" or "DV" prove nothing on their own, so they never make a badge.

enum StreamBadge: String {
    case torboxCached = "TB+", realDebridCached = "RD+", usenet = "USENET", uhd4k = "4K"
    case dolbyVision = "DOLBY VISION", hdr10Plus = "HDR10+", hdr10 = "HDR10", atmos = "ATMOS"

    /// A debrid cache hit: drawn filled, the others outlined.
    var isCache: Bool { self == .torboxCached || self == .realDebridCached }
}

struct BadgeInput {
    var name: String = ""
    var description: String = ""
    var isUsenet: Bool = false
    var resolution: String? = nil
    var videoHeight: Int? = nil
    var videoWidth: Int? = nil
    var videoRangeType: String? = nil
    var audioProfiles: [String] = []
    var audioTitles: [String] = []
}

/// Cache or service first, then resolution, HDR, audio; each at most once.
func streamBadges(_ input: BadgeInput) -> [StreamBadge] {
    let text = Array(input.name.unicodeScalars) + ["\n"] + Array(input.description.unicodeScalars)
    var badges: [StreamBadge] = []

    if ["TB+", "TB\u{26A1}"].contains(where: { hasToken($0, in: text) }) { badges.append(.torboxCached) }
    if ["RD+", "RD\u{26A1}"].contains(where: { hasToken($0, in: text) }) { badges.append(.realDebridCached) }
    if input.isUsenet || ["USENET", "Usenet"].contains(where: { hasToken($0, in: text) }) { badges.append(.usenet) }

    let resolution = input.resolution?.trimmingCharacters(in: .whitespaces).lowercased()
    if (input.videoHeight ?? 0) >= 2160 || (input.videoWidth ?? 0) >= 3840 || resolution == "2160p" || resolution == "4k" {
        badges.append(.uhd4k)
    }

    if let range = input.videoRangeType?.trimmingCharacters(in: .whitespaces), !range.isEmpty {
        let lower = range.lowercased()
        if lower.contains("dovi") {
            // Jellyfin's DOVIInvalid means the Dolby Vision metadata is broken: not proof of DV.
            if lower != "doviinvalid" { badges.append(.dolbyVision) }
        } else if lower == "hdr10plus" {
            badges.append(.hdr10Plus)
        } else if lower.contains("hdr10") && !lower.contains("plus") {
            badges.append(.hdr10)
        }
    }

    if (input.audioProfiles + input.audioTitles).contains(where: { $0.range(of: "atmos", options: .caseInsensitive) != nil }) {
        badges.append(.atmos)
    }
    return badges
}

/// The token stands alone: no letter or digit right before or after it ("BTB+X" holds no "TB+").
/// Compared scalar by scalar, so "RD⚡️" (with its variation selector) still holds "RD⚡".
private func hasToken(_ token: String, in text: [Unicode.Scalar]) -> Bool {
    let needle = Array(token.unicodeScalars)
    guard !needle.isEmpty, text.count >= needle.count else { return false }
    func isWord(_ scalar: Unicode.Scalar) -> Bool {
        scalar.properties.isAlphabetic || scalar.properties.numericType != nil
    }
    for start in 0...(text.count - needle.count) where Array(text[start..<start + needle.count]) == needle {
        let before = start > 0 ? text[start - 1] : nil
        let after = start + needle.count < text.count ? text[start + needle.count] : nil
        if !(before.map(isWord) ?? false) && !(after.map(isWord) ?? false) { return true }
    }
    return false
}

/// KodeLab: a field added to a server model that decodes to nil when it's missing, null or of an
/// unexpected type, so a new optional field can never make the whole response fail to decode.
@propertyWrapper
struct KodeLabLenient<Value: Decodable & Hashable>: Decodable, Hashable {
    var wrappedValue: Value?
    init(wrappedValue: Value?) { self.wrappedValue = wrappedValue }
    init(from decoder: Decoder) throws {
        wrappedValue = try? decoder.singleValueContainer().decode(Value.self)
    }
}

extension KeyedDecodingContainer {
    /// A missing key is nil too, which a synthesized decoder otherwise treats as an error.
    func decode<Value>(_ type: KodeLabLenient<Value>.Type, forKey key: Key) throws -> KodeLabLenient<Value> {
        (try? decodeIfPresent(type, forKey: key)) ?? KodeLabLenient(wrappedValue: nil)
    }
}
