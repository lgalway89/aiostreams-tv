import SwiftUI

// KodeLab: Top 10 rows. A Home row for a FlixPatrol-style Top 10 catalog (found by its name, see
// Top10Logic.swift): the first 10 titles in the server's order, each poster in front of its rank.
// The posters are the app's own PosterLink, so focus, the card preview, the item menu, the following
// hero and navigation all work as in every other row.
struct Top10Row: View {
    @EnvironmentObject private var prefs: Preferences
    let title: String
    let items: [Item]
    /// The row's id for Custom CSS, as ItemRow's `data-row`.
    var rowId: String? = nil

    var body: some View {
        let ranked = top10Ranked(items)
        // A catalog with nothing in it shows no row.
        if !ranked.isEmpty {
            let landscape = Item.landscape(Array(items.prefix(10)))
            VStack(alignment: .leading, spacing: Theme.px(12)) {
                Text(title)
                    .css("media-row-title")
                    .font(Theme.font(Theme.lg, .semibold))
                    .pagePadding()
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: Theme.px(8)) {
                        ForEach(ranked, id: \.item.id) { entry in
                            Top10Slot(rank: entry.rank, posterHeight: cardHeight(entry.item, landscape: landscape),
                                      lineWidth: Theme.px(2.5)) {
                                PosterLink(item: entry.item, landscape: landscape, previews: true)
                                    .css("media-row-item", index: entry.rank, count: ranked.count)
                            }
                        }
                    }
                    .pagePadding()
                    .padding(.vertical, Theme.px(8))
                }
                .edgeToEdge()
            }
            .focusSection()
            .css("media-row", ["data-row": rowId.map { "view:" + $0 } ?? title, "data-shape": "top10"])
        }
    }

    /// The card's image height, as PosterLink sizes it, which the numeral stands against.
    private func cardHeight(_ item: Item, landscape: Bool) -> CGFloat {
        let shape: Item.CardShape = landscape ? .landscape : item.cardShape
        if item.isEpisode || shape == .landscape { return WideCard.size.height }
        let width = PosterLink.width(prefs.posterSize)
        return shape == .square ? width : width * 1.5
    }
}
