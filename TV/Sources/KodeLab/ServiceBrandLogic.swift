import Foundation

// KodeLab: Crystal glass Streaming Services tiles. Foundation only, so tools/kodelab-tests can compile it.
// A Streaming Services folder's name picks its brand style; an unknown name gets nil, and the
// tile keeps its own art. Client only: no collection, art URL or config is read or changed.

/// How a service's glass tile draws its name: the wordmark colour (brightened where the real
/// brand colour is too dark to read on dark glass) and the SF Pro weight ("heavy", "black" or "bold").
struct ServiceStyle: Equatable {
    let display: String
    let hex: UInt32
    let weight: String
}

/// Lowercased, "+" and "&" dropped, "-", "_", "." read as spaces, the word "plus" removed,
/// whitespace collapsed: "  Disney  Plus " and "Disney+" both give "disney".
func normalizeServiceName(_ s: String) -> String {
    var text = s.lowercased()
    for drop in ["+", "&", "-", "_", "."] { text = text.replacingOccurrences(of: drop, with: " ") }
    return text.split(whereSeparator: { $0.isWhitespace })
        .filter { $0 != "plus" }
        .joined(separator: " ")
}

private let offWhite: UInt32 = 0xEFEFEF

/// Brand colours, keyed by normalized name. Verified brand hexes, with a brightened value where
/// the original (in the comment) reads too dark on dark glass. Services whose wordmark is white,
/// or that have no single brand colour, use the app's off-white #efefef.
private let serviceStyles: [String: ServiceStyle] = [
    "netflix": ServiceStyle(display: "Netflix", hex: 0xE50914, weight: "heavy"),
    "hulu": ServiceStyle(display: "Hulu", hex: 0x1CE783, weight: "heavy"),
    "prime video": ServiceStyle(display: "Prime Video", hex: 0x00A8E1, weight: "bold"),
    "disney": ServiceStyle(display: "Disney+", hex: 0x4F7CFF, weight: "bold"),           // from 113CCF
    "max": ServiceStyle(display: "HBO Max", hex: 0x5B7CFF, weight: "black"),             // from 002BE7
    "paramount": ServiceStyle(display: "Paramount+", hex: 0x4D8DFF, weight: "bold"),     // from 0064FF
    "peacock": ServiceStyle(display: "Peacock", hex: 0xF5F5F5, weight: "heavy"),
    "apple tv": ServiceStyle(display: "Apple TV+", hex: offWhite, weight: "bold"),
    "starz": ServiceStyle(display: "Starz", hex: offWhite, weight: "black"),
    "crunchyroll": ServiceStyle(display: "Crunchyroll", hex: 0xF47521, weight: "heavy"),
    "showtime": ServiceStyle(display: "Showtime", hex: 0xFF2B2B, weight: "black"),       // from FF0000
    "amc": ServiceStyle(display: "AMC+", hex: offWhite, weight: "black"),
    "discovery": ServiceStyle(display: "discovery+", hex: 0x4A90F0, weight: "bold"),     // from 2175D9
    "tubi": ServiceStyle(display: "Tubi", hex: 0xFAE100, weight: "black"),               // from FFFF13
    "pluto tv": ServiceStyle(display: "Pluto TV", hex: 0xF5E400, weight: "black"),       // from FFF200
    "youtube": ServiceStyle(display: "YouTube", hex: 0xFF3355, weight: "bold"),          // from FF0033
    "bet": ServiceStyle(display: "BET+", hex: offWhite, weight: "black"),
    "shudder": ServiceStyle(display: "Shudder", hex: 0xF0383E, weight: "heavy"),         // from E01F25
    "mgm": ServiceStyle(display: "MGM+", hex: 0xD4AF37, weight: "bold"),
    "hallmark": ServiceStyle(display: "Hallmark", hex: offWhite, weight: "bold"),
    "britbox": ServiceStyle(display: "BritBox", hex: 0x00B4E5, weight: "heavy"),
    "acorn tv": ServiceStyle(display: "Acorn TV", hex: offWhite, weight: "bold"),
    "mubi": ServiceStyle(display: "MUBI", hex: offWhite, weight: "black"),
    "criterion": ServiceStyle(display: "Criterion", hex: offWhite, weight: "bold"),
    "fubo": ServiceStyle(display: "Fubo", hex: offWhite, weight: "heavy"),
    "sling": ServiceStyle(display: "Sling", hex: 0x0A7BFF, weight: "heavy"),
    "bbc iplayer": ServiceStyle(display: "BBC iPlayer", hex: offWhite, weight: "bold"),
    "itvx": ServiceStyle(display: "ITVX", hex: offWhite, weight: "black"),
    "channel 4": ServiceStyle(display: "Channel 4", hex: offWhite, weight: "black"),
    "sky": ServiceStyle(display: "Sky", hex: 0x4D8DFF, weight: "bold"),
    "philo": ServiceStyle(display: "Philo", hex: 0x8F6BFF, weight: "bold"),              // from 6C3CE9
    // Off-white (no single verified colour) so
    // the whole grid is glass rather than a mix.
    "crave": ServiceStyle(display: "Crave", hex: offWhite, weight: "heavy"),
    "curiosity stream": ServiceStyle(display: "Curiosity Stream", hex: offWhite, weight: "bold"),
    "hayu": ServiceStyle(display: "hayu", hex: offWhite, weight: "black"),
    "magellan tv": ServiceStyle(display: "MagellanTV", hex: offWhite, weight: "bold"),
]

/// Other spellings of a service, normalized, to the table's key.
private let serviceAliases: [String: String] = [
    "amazon prime video": "prime video", "amazon prime": "prime video", "prime": "prime video",
    "amazon": "prime video", "amazon video": "prime video", "primevideo": "prime video",
    "hbo": "max", "hbo max": "max", "hbomax": "max",
    "appletv": "apple tv", "apple": "apple tv",
    "disneyplus": "disney", "paramountplus": "paramount",
    "peacock tv": "peacock",
    "tubi tv": "tubi", "pluto": "pluto tv", "plutotv": "pluto tv",
    "youtube tv": "youtube",
    "hallmark movies now": "hallmark",
    "acorn": "acorn tv", "acorntv": "acorn tv",
    "the criterion channel": "criterion", "criterion channel": "criterion",
    "fubotv": "fubo", "fubo tv": "fubo", "sling tv": "sling",
    "curiositystream": "curiosity stream",
    "magellan": "magellan tv", "magellantv": "magellan tv",
]

/// The brand style for a Streaming Services folder, or nil to keep its own art.
func serviceStyle(for name: String?) -> ServiceStyle? {
    guard let name else { return nil }
    let key = normalizeServiceName(name)
    guard !key.isEmpty else { return nil }
    return serviceStyles[serviceAliases[key] ?? key]
}

/// The name as the tile writes it, cased like the service's own wordmark.
func serviceWordmark(_ style: ServiceStyle) -> String {
    switch style.display {
    case "Netflix": return "NETFLIX"
    case "Hulu": return "hulu"
    case "HBO Max": return "HBO max"
    case "Prime Video": return "prime video"
    case "Peacock": return "peacock"
    case "Crunchyroll": return "crunchyroll"
    case "Tubi": return "tubi"
    case "Pluto TV": return "PLUTO TV"
    case "Sling": return "sling"
    case "Philo": return "philo"
    case "Fubo": return "fubo"
    default: return style.display
    }
}

/// Letter spacing for the wordmark, in points at a 54 pt name.
func serviceTracking(_ style: ServiceStyle) -> Double {
    switch style.display {
    case "Netflix": return 2
    case "Starz", "MUBI", "Pluto TV": return 1.5
    case "Hulu", "HBO Max", "Tubi": return -1
    case "Prime Video", "Peacock", "Crunchyroll": return -0.5
    default: return 0
    }
}

/// How strong the brand glow behind the name is: full for a coloured brand, faint for an
/// off-white or grey wordmark, whose glow would otherwise read as grey haze on the glass.
func serviceGlowStrength(_ hex: UInt32) -> Double {
    let r = Double(hex >> 16 & 0xFF), g = Double(hex >> 8 & 0xFF), b = Double(hex & 0xFF)
    let high = max(r, g, b), low = min(r, g, b)
    let saturation = high == 0 ? 0 : (high - low) / high
    return saturation < 0.2 ? 0.35 : 1
}
