import SwiftUI

// KodeLab: stream badges. A quiet row of capsules above a version's name in the version picker:
// cache badges (TB+, RD+) filled off-white, USENET frosted, quality badges (4K, HDR, audio)
// outlined. No colour, no motion. Nothing at all when the version's data proves nothing.

extension MediaSource {
    /// What the badges read from this version: its own text, the server's extension and its media streams.
    var badgeInput: BadgeInput {
        let streams = mediaStreams ?? []
        let video = streams.first { $0.type?.caseInsensitiveCompare("Video") == .orderedSame }
        let audio = streams.filter { $0.type?.caseInsensitiveCompare("Audio") == .orderedSame }
        return BadgeInput(
            name: aiostreams?.name ?? name ?? "",
            description: aiostreams?.description ?? "",
            isUsenet: aiostreams?.usenet != nil,
            resolution: aiostreams?.resolution,
            videoHeight: video?.height,
            videoWidth: video?.width,
            videoRangeType: video?.videoRangeType,
            audioProfiles: audio.compactMap(\.profile),
            audioTitles: audio.flatMap { [$0.title, $0.displayTitle].compactMap { $0 } }
        )
    }
}

struct StreamBadgeRow: View {
    let badges: [StreamBadge]

    init(source: MediaSource) { badges = streamBadges(source.badgeInput) }
    init(badges: [StreamBadge]) { self.badges = badges }

    var body: some View {
        if !badges.isEmpty {
            HStack(spacing: 8) {
                ForEach(badges, id: \.self) { StreamBadgeView(badge: $0) }
            }
            .fixedSize()
            .padding(.bottom, 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(badges.map(\.spokenName).joined(separator: ", "))
        }
    }
}

private struct StreamBadgeView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let badge: StreamBadge

    /// KodeLab off-white #efefef.
    private static let offWhite = Color(red: 239 / 255, green: 239 / 255, blue: 239 / 255)

    var body: some View {
        Text(L(badge.rawValue))
            .font(.system(size: 16, weight: .semibold))
            .tracking(0.5)
            .lineLimit(1)
            .foregroundStyle(badge.isCache ? Color.black : Self.offWhite)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(fill)
            .overlay(border)
    }

    @ViewBuilder private var fill: some View {
        if badge.isCache {
            Capsule().fill(Self.offWhite)
        } else if badge == .usenet {
            Capsule().fill(reduceTransparency ? Color(white: 0.2) : Color.white.opacity(0.14))
        } else if badge == .dolbyVision {
            Capsule().fill(Color.black.opacity(reduceTransparency ? 1 : 0.55))
        }
    }

    @ViewBuilder private var border: some View {
        if !badge.isCache && badge != .usenet {
            Capsule().strokeBorder(Self.offWhite.opacity(badge == .dolbyVision ? 0.85 : 0.55), lineWidth: 1)
        }
    }
}

extension StreamBadge {
    /// What VoiceOver says for the badge.
    var spokenName: String {
        switch self {
        case .torboxCached: L("Cached on TorBox")
        case .realDebridCached: L("Cached on Real-Debrid")
        case .usenet: L("Usenet")
        case .uhd4k: L("4K")
        case .dolbyVision: L("Dolby Vision")
        case .hdr10Plus: L("HDR10+")
        case .hdr10: L("HDR10")
        case .atmos: L("Dolby Atmos")
        }
    }
}
