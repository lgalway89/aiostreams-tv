import SwiftUI

// KodeLab: recent searches, kept on this Apple TV for each server and user, never synced.

@MainActor enum RecentSearches {
    private static func key(_ account: String) -> String { "kodelab.recentSearches." + account }

    static func load(_ account: String) -> [String] {
        account.isEmpty ? [] : UserDefaults.standard.stringArray(forKey: key(account)) ?? []
    }

    static func save(_ list: [String], _ account: String) {
        guard !account.isEmpty else { return }
        if list.isEmpty { UserDefaults.standard.removeObject(forKey: key(account)) }
        else { UserDefaults.standard.set(list, forKey: key(account)) }
    }
}

/// The last few searches as buttons, shown while nothing is typed.
struct RecentSearchRow: View {
    let terms: [String]
    let pick: (String) -> Void
    let clear: () -> Void
    @State private var asking = false
    /// The newest search takes focus from the keyboard above, wherever along it the press came from.
    @FocusState private var focus: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(L("Recent searches"))
                .font(.system(size: 27, weight: .semibold))
                .pagePadding()
            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(terms, id: \.self) { term in
                        Button { pick(term) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock.arrow.circlepath").opacity(0.7)
                                Text(term.count > 32 ? term.prefix(31) + "…" : term)
                            }
                        }
                        .buttonStyle(GlassPillStyle())
                        .focused($focus, equals: term)
                    }
                    Button { asking = true } label: { Image(systemName: "trash") }
                        .buttonStyle(GlassPillStyle(circle: true))
                        .accessibilityLabel(L("Clear recent searches"))
                }
                .pagePadding()
                .padding(.vertical, 12)
            }
            .scrollClipDisabled()
        }
        .padding(.top, 24)
        .focusSection()
        .defaultFocus($focus, terms.first, priority: .userInitiated)
        // One press never empties the list.
        .confirmationDialog(L("Clear recent searches?"), isPresented: $asking, titleVisibility: .visible) {
            Button(L("Clear"), role: .destructive, action: clear)
            Button(L("Cancel"), role: .cancel) {}
        }
    }
}
