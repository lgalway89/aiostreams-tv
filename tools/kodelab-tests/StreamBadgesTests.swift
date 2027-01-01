import Foundation

// Task 3: stream badges on the version picker. A badge shows only when the stream's own data proves it.

/// Stands in for Jellyfin's MediaStream with the same lenient fields, to prove the decode stays safe.
private struct LenientProbe: Decodable {
    var codec: String?
    @KodeLabLenient var height: Int?
    @KodeLabLenient var videoRangeType: String?
}

private func decodeProbe(_ json: String) -> LenientProbe? {
    try? JSONDecoder().decode(LenientProbe.self, from: Data(json.utf8))
}

/// Decodes the way the app's Jellyfin client does: PascalCase keys, first letter lowered.
private func decodeJellyfinProbe(_ json: String) -> LenientProbe? {
    struct AnyKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ string: String) { stringValue = string }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .custom { path in
        let key = path.last!.stringValue
        return AnyKey(key.prefix(1).lowercased() + key.dropFirst())
    }
    return try? decoder.decode(LenientProbe.self, from: Data(json.utf8))
}

func runStreamBadgesTests() {
    // The plan's cases.
    check(streamBadges(BadgeInput(name: "RD+ 2160p", videoHeight: 2160, videoRangeType: "DOVIWithHDR10",
                                  audioProfiles: ["Dolby TrueHD + Dolby Atmos"]))
          == [.realDebridCached, .uhd4k, .dolbyVision, .atmos], "badges: RD+ 4K DV Atmos, in order")
    check(streamBadges(BadgeInput(isUsenet: true)) == [.usenet], "badges: usenet extension alone gives USENET")
    check(streamBadges(BadgeInput(name: "TB+ 1080p")) == [.torboxCached], "badges: TB+ 1080p gives only TB+")
    check(streamBadges(BadgeInput(name: "Some Release")) == [], "badges: nothing proven gives no badges")
    check(streamBadges(BadgeInput(videoRangeType: "HDR10Plus")) == [.hdr10Plus], "badges: HDR10Plus gives HDR10+")
    check(streamBadges(BadgeInput(name: "BTB+X")) == [], "badges: TB+ needs a word boundary")

    // Review focus 1: a debrid link with no media streams shows only what its text proves.
    check(streamBadges(BadgeInput(name: "RD+ • 4K • BLURAY REMUX • HDR", description: "HEVC • HDR • DV • DTS-HD MA • 5.1"))
          == [.realDebridCached], "badges: no media streams, formatter words like 4K/HDR/DV prove nothing")

    // Cache tokens, the way formatters write them.
    check(streamBadges(BadgeInput(name: "[TB+] Movie")) == [.torboxCached], "badges: [TB+]")
    check(streamBadges(BadgeInput(name: "[RD+] Movie")) == [.realDebridCached], "badges: [RD+]")
    check(streamBadges(BadgeInput(name: "TB⚡ Movie")) == [.torboxCached], "badges: TB⚡")
    check(streamBadges(BadgeInput(name: "RD\u{26A1}\u{FE0F} Movie")) == [.realDebridCached], "badges: RD⚡ with variation selector")
    check(streamBadges(BadgeInput(name: "TB • USENET • 4K")) == [.usenet], "badges: uncached TB is no badge, USENET word is")
    check(streamBadges(BadgeInput(name: "RD 2160p")) == [], "badges: uncached RD is no badge")
    check(streamBadges(BadgeInput(name: "tb+ movie")) == [], "badges: cache tokens are case sensitive")
    check(streamBadges(BadgeInput(name: "RD+3")) == [], "badges: RD+ followed by a digit is not a token")
    check(streamBadges(BadgeInput(name: "Movie", description: "⚡ TB+ cached")) == [.torboxCached], "badges: token in description")
    check(streamBadges(BadgeInput(name: "TB+ RD+")) == [.torboxCached, .realDebridCached], "badges: both caches, TB+ first")

    // Usenet words.
    check(streamBadges(BadgeInput(description: "Newznab • Usenet")) == [.usenet], "badges: Usenet word in description")
    check(streamBadges(BadgeInput(name: "MyUsenetPack")) == [], "badges: usenet inside a word is no badge")
    check(streamBadges(BadgeInput(name: "USENET", isUsenet: true)) == [.usenet], "badges: no duplicate USENET")

    // Resolution.
    check(streamBadges(BadgeInput(videoWidth: 3840)) == [.uhd4k], "badges: width 3840 gives 4K (scope crop)")
    check(streamBadges(BadgeInput(videoHeight: 1080, videoWidth: 1920)) == [], "badges: 1080p gives no 4K")
    check(streamBadges(BadgeInput(resolution: "2160p")) == [.uhd4k], "badges: resolution 2160p")
    check(streamBadges(BadgeInput(resolution: "4k")) == [.uhd4k], "badges: resolution 4k any case")
    check(streamBadges(BadgeInput(resolution: "1080p")) == [], "badges: resolution 1080p")

    // HDR.
    check(streamBadges(BadgeInput(videoRangeType: "HDR10")) == [.hdr10], "badges: HDR10")
    check(streamBadges(BadgeInput(videoRangeType: "dovi")) == [.dolbyVision], "badges: DOVI any case")
    check(streamBadges(BadgeInput(videoRangeType: "DOVIWithHDR10Plus")) == [.dolbyVision], "badges: DV wins, one HDR badge")
    check(streamBadges(BadgeInput(videoRangeType: "DOVIInvalid")) == [], "badges: invalid DV metadata proves nothing")
    check(streamBadges(BadgeInput(videoRangeType: "SDR")) == [], "badges: SDR")
    check(streamBadges(BadgeInput(videoRangeType: "HLG")) == [], "badges: HLG has no badge")

    // Audio.
    check(streamBadges(BadgeInput(audioTitles: ["English - Dolby TrueHD + Dolby Atmos - 7.1"])) == [.atmos], "badges: Atmos in title")
    check(streamBadges(BadgeInput(audioProfiles: ["Dolby TrueHD"], audioTitles: ["English - TrueHD 7.1"])) == [], "badges: TrueHD alone is not Atmos")
    check(streamBadges(BadgeInput(audioProfiles: ["atmos", "Dolby Atmos"])) == [.atmos], "badges: one Atmos however many tracks")

    // Labels.
    check(StreamBadge.dolbyVision.rawValue == "DOLBY VISION" && StreamBadge.torboxCached.rawValue == "TB+", "badges: labels")
    check(StreamBadge.realDebridCached.isCache && StreamBadge.torboxCached.isCache && !StreamBadge.usenet.isCache
          && !StreamBadge.uhd4k.isCache, "badges: only TB+ and RD+ are cache badges")

    // The new MediaStream fields decode leniently, so an odd payload never loses the versions list.
    check(decodeProbe(#"{"codec":"hevc"}"#).map { $0.codec == "hevc" && $0.height == nil } == true, "lenient: old payload decodes")
    check(decodeProbe(#"{"height":2160,"videoRangeType":"DOVI"}"#).map { $0.height == 2160 && $0.videoRangeType == "DOVI" } == true,
          "lenient: new fields decode")
    check(decodeProbe(#"{"codec":"x","height":"tall","videoRangeType":7}"#).map { $0.codec == "x" && $0.height == nil && $0.videoRangeType == nil } == true,
          "lenient: wrong types become nil, the rest still decodes")
    check(decodeJellyfinProbe(#"{"Codec":"hevc","Height":2160,"VideoRangeType":"DOVIWithHDR10"}"#)
          .map { $0.codec == "hevc" && $0.height == 2160 && $0.videoRangeType == "DOVIWithHDR10" } == true,
          "lenient: PascalCase server keys decode through the app's key strategy")
    check(decodeProbe(#"{"height":null}"#).map { $0.height == nil } == true, "lenient: null decodes as nil")
}
