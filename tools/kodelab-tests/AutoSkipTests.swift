import Foundation
// KodeLab: auto skip intro and recap. Segment type strings match Jellyfin.swift MediaSegment
// ("Intro", "Recap", "Outro", "Preview", "Commercial").
func runAutoSkipTests() {
    check(kodelabSegmentAction(type: "Intro", synced: "ask", autoSkip: true) == "skip", "autoskip: Intro ask on -> skip")
    check(kodelabSegmentAction(type: "Recap", synced: "ask", autoSkip: true) == "skip", "autoskip: Recap ask on -> skip")
    check(kodelabSegmentAction(type: "Intro", synced: "ask", autoSkip: false) == "ask", "autoskip: Intro ask off -> ask")
    check(kodelabSegmentAction(type: "Outro", synced: "ask", autoSkip: true) == "ask", "autoskip: Outro untouched when on")
    check(kodelabSegmentAction(type: "Intro", synced: "none", autoSkip: false) == "none", "autoskip: Intro none off -> none")
    check(kodelabSegmentAction(type: "Recap", synced: "skip", autoSkip: false) == "skip", "autoskip: synced skip kept when off")
    check(kodelabSegmentAction(type: "Preview", synced: "none", autoSkip: true) == "none", "autoskip: Preview untouched when on")
    check(kodelabSegmentAction(type: "Commercial", synced: "skip", autoSkip: true) == "skip", "autoskip: Commercial untouched when on")
    check(kodelabSegmentAction(type: "intro", synced: "ask", autoSkip: true) == "ask", "autoskip: type match is exact, as the player's")
    check(KodeLabAutoSkip.key == "kodelab.autoSkipIntroRecap", "autoskip: device-local key")
    check(kodelabSkipTitle("Intro") == "Skip Intro", "autoskip: button title Intro")
    check(kodelabSkipTitle("Recap") == "Skip Recap", "autoskip: button title Recap")
    check(kodelabSkipTitle("Outro") == "Skip Credits", "autoskip: button title Outro")
    check(kodelabSkipTitle("Unknown") == "Skip", "autoskip: button title fallback")
}
