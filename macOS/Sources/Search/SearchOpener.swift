import DesignSystem
import SwiftUI

/// Looks like the search field and opens the real one. While a list of found songs is on
/// screen it says what was looked for, with a cross that puts the list away.
struct SearchOpener: View {
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        let soft = tokens.hifi.textSoft.resolve(scheme)
        HStack(spacing: 8) {
            Button(action: nav.openSearch) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(soft)
                    if nav.showsFoundSongs {
                        Text(verbatim: nav.searchText)
                            .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    } else {
                        Text(SearchStrings.prompt)
                            .foregroundStyle(soft)
                    }
                    Spacer(minLength: 0)
                }
                .lineLimit(1)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .help(Text(SearchStrings.help))
            .accessibilityLabel(Text(SearchStrings.prompt))
            .accessibilityIdentifier("sidebar.search")
            if nav.showsFoundSongs {
                Button(action: nav.endSearch) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(soft)
                }
                .help(Text(MacAMPStrings.searchClear))
                .accessibilityLabel(Text(MacAMPStrings.searchClear))
                .accessibilityIdentifier("sidebar.search.clear")
            }
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 10)
        .hiFiControl(isActive: nav.showsFoundSongs, isHovered: isHovered)
        .onHover { isHovered = $0 }
    }
}
