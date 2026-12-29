import DesignSystem
import SwiftUI
import ViewModels

/// Shows one genre of the list. A menu rather than a row of chips: a library has more
/// genres than a row has room for, and a menu of them can also be typed into.
struct GenreMenu: View {
    let options: [GenreFilter]
    @Binding var selection: GenreFilter

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.showsControlWords) private var showsWords

    var body: some View {
        Menu {
            Picker(selection: $selection) {
                ForEach(options) { option in
                    title(option).tag(option)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 7) {
                if showsWords {
                    title(selection)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: 130)
                } else {
                    Image(systemName: "guitars")
                        .foregroundStyle((selection.isAll ? tokens.hifi.text : tokens.hifi.gold).resolve(scheme))
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .accessibilityHidden(true)
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(HiFiControlStyle())
        .fixedSize()
        .pointingHandCursor()
        .help(Text(SongListStrings.genreMenu))
        .accessibilityLabel(Text(SongListStrings.genreMenu))
        .accessibilityValue(title(selection))
        .accessibilityIdentifier("library.genreMenu")
    }

    private func title(_ option: GenreFilter) -> Text {
        switch option {
        case .all: Text(MacAMPStrings.genreFilterAll)
        case .untagged: Text(MacAMPStrings.genreFilterUntagged)
        case let .genre(name): Text(verbatim: name)
        }
    }
}
