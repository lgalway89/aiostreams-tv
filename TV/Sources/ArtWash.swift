import SwiftUI

// Background from artwork, after the web app's (components/shell/art-wash.tsx): with it on, the whole
// app's background is the art of the title you're on, blurred and darkened, fading from one title to
// the next. The hero's title sets it on Home, a title's page on its page, and the version list.

@MainActor
final class ArtWash: ObservableObject {
    /// The title whose art the background is, the last one set.
    @Published private(set) var item: Item?
    /// The kind of page on screen, as the web app's `artPageOf`: `item` (a title's page), `browse`
    /// (Home, Discover, a library, Search, Favourites, a person, Live TV) or `other`.
    @Published var page = "browse"

    func show(_ next: Item) {
        guard next.id != item?.id else { return }
        item = next
    }
}

/// The background behind every page: the wash where it's on and set, else the page colour.
struct WashBackground: View {
    @EnvironmentObject private var session: Session
    @EnvironmentObject private var prefs: Preferences
    @EnvironmentObject private var wash: ArtWash
    @StateObject private var colours = GlassWash() // KodeLab: glass home
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var art: URL? {
        wash.item.flatMap { session.client?.backdrop($0, height: 360) ?? session.client?.still($0, height: 360) }
    }

    var body: some View {
        ZStack {
            Theme.background
            // KodeLab: glass home. The title's own colours over the whole page, fading over a second
            // from one title to the next; the last ones stay until the next are ready.
            if prefs.artPages.contains(wash.page) {
                ZStack {
                    ForEach(colours.layers) { layer in
                        Image(uiImage: layer.image)
                            .resizable()
                            .interpolation(.high)
                            .transition(.asymmetric(insertion: .opacity, removal: .identity))
                    }
                    // A title's page carries more text, so it sits a little darker.
                    Color.black.opacity(wash.page == "browse" ? 0 : 0.2)
                }
                .css("art-wash")
                .transition(.opacity)
            }
        }
        .css("page-background")
        .task(id: art) { await colours.show(art, animated: !reduceMotion) }
        .ignoresSafeArea()
    }
}

extension View {
    /// The kind of page this is, for which pages the background from artwork shows behind.
    func artPage(_ page: String) -> some View {
        modifier(ArtPageKind(page: page))
    }

    /// The kind of page a panel over the page counts as while it's open.
    func artPageOver(_ page: String) -> some View {
        modifier(ArtPageOver(page: page))
    }

    /// Makes `item` the background from artwork while this view shows.
    func washed(by item: Item) -> some View {
        modifier(Washed(item: item))
    }
}

private struct Washed: ViewModifier {
    @EnvironmentObject private var wash: ArtWash
    let item: Item

    func body(content: Content) -> some View {
        content
            .onAppear { wash.show(item) }
            .onChange(of: item.id) { _, _ in wash.show(item) }
    }
}

private struct ArtPageKind: ViewModifier {
    @EnvironmentObject private var wash: ArtWash
    let page: String

    func body(content: Content) -> some View {
        content.onAppear { wash.page = page }
    }
}

/// A panel over the page, such as the version list, which shows the background from artwork as
/// title pages do, and hands the page beneath its own kind back as it closes.
private struct ArtPageOver: ViewModifier {
    @EnvironmentObject private var wash: ArtWash
    let page: String
    @State private var beneath: String?

    func body(content: Content) -> some View {
        content
            .onAppear {
                beneath = wash.page
                wash.page = page
            }
            .onDisappear { if let beneath { wash.page = beneath } }
    }
}
