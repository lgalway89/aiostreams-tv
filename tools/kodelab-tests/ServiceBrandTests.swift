import Foundation
// KodeLab: Crystal glass Streaming Services tiles. Folder name -> brand style, or nil for its own art.
func runServiceBrandTests() {
    // Plan cases
    check(serviceStyle(for: "Netflix")?.hex == 0xE50914, "tiles: Netflix red")
    check(serviceStyle(for: "  prime   video ")?.display == "Prime Video", "tiles: odd spacing still matches Prime Video")
    check(serviceStyle(for: "Disney Plus")?.hex == 0x4F7CFF, "tiles: Disney Plus matches Disney+ (brightened blue)")
    check(serviceStyle(for: "HBO Max") != nil && serviceStyle(for: "HBO Max") == serviceStyle(for: "Max"), "tiles: HBO Max == Max")
    check(serviceStyle(for: "Unknown Service") == nil, "tiles: unknown service falls back (nil)")
    check(serviceStyle(for: nil) == nil, "tiles: nil name falls back")
    // Review focus: casing, spacing, + and plus
    check(serviceStyle(for: "Prime  Video")?.display == "Prime Video", "tiles: double space")
    check(serviceStyle(for: "max")?.hex == 0x5B7CFF, "tiles: lowercase max")
    check(serviceStyle(for: "Disney+") != nil && serviceStyle(for: "Disney+") == serviceStyle(for: "Disney Plus"), "tiles: Disney+ == Disney Plus")
    check(serviceStyle(for: "Paramount Plus") == serviceStyle(for: "Paramount+") && serviceStyle(for: "Paramount+")?.hex == 0x4D8DFF, "tiles: Paramount Plus")
    check(serviceStyle(for: "Apple TV+")?.display == "Apple TV+" && serviceStyle(for: "apple tv") == serviceStyle(for: "Apple TV+"), "tiles: Apple TV aliases")
    check(serviceStyle(for: "Amazon Prime")?.display == "Prime Video", "tiles: Amazon Prime alias")
    check(serviceStyle(for: "HBO") != nil && serviceStyle(for: "HBO") == serviceStyle(for: "Max"), "tiles: HBO alias")
    check(serviceStyle(for: "AMC+")?.hex == 0xEFEFEF, "tiles: AMC+ off-white")
    check(serviceStyle(for: "discovery+")?.hex == 0x4A90F0, "tiles: discovery+ brightened")
    check(serviceStyle(for: "") == nil && serviceStyle(for: "   ") == nil, "tiles: empty names fall back")
    check(serviceStyle(for: "Netflix Originals") == nil, "tiles: no partial matches")
    check(normalizeServiceName("  Disney  Plus ") == "disney", "tiles: normalize strips plus and spaces")
    check(normalizeServiceName("HBO & Max+") == "hbo max", "tiles: normalize drops + and &")
    // Wordmark text
    check(serviceStyle(for: "Netflix").map(serviceWordmark) == "NETFLIX", "tiles: Netflix wordmark is caps")
    check(serviceStyle(for: "Hulu").map(serviceWordmark) == "hulu", "tiles: hulu wordmark is lowercase")
    check(serviceStyle(for: "Starz").map(serviceWordmark) == "Starz", "tiles: default wordmark is the display name")
    check(serviceTracking(serviceStyle(for: "Netflix")!) == 2 && serviceTracking(serviceStyle(for: "Disney+")!) == 0, "tiles: wordmark tracking")
    // Glow: a full splash for a coloured brand, a faint one for an off-white wordmark (no grey haze)
    check(serviceGlowStrength(0xE50914) == 1, "tiles: coloured brand glows fully")
    check(serviceGlowStrength(0xEFEFEF) < 0.5 && serviceGlowStrength(0xF5F5F5) < 0.5, "tiles: off-white glow is faint")
    check(serviceGlowStrength(0xD4AF37) == 1, "tiles: gold counts as coloured")
    check(["heavy", "black", "bold"].contains(serviceStyle(for: "Crunchyroll")?.weight ?? ""), "tiles: weight is a known value")
}
