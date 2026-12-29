import DesignSystem
import Persistence
import SwiftUI

/// The line above the songs. Each heading sorts by its column, a second press turns the
/// order round.
struct SongListHeadings: View {
    let columns: SongColumns
    /// `nil` where the list has an order of its own; the headings are then only labels.
    let order: SongOrder?
    var onSort: (SongOrder.Key) -> Void = { _ in }

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: SongColumns.gap) {
            HStack(spacing: 16) {
                heading(.title, MacAMPStrings.columnTitle)
                heading(.artist, MacAMPStrings.columnArtist)
            }
            .padding(.leading, SongColumns.titleLeading - SongColumns.edge)
            .frame(
                width: SongColumns.titleLeading - SongColumns.edge + columns.titleWidth,
                alignment: .leading
            )
            heading(.album, MacAMPStrings.columnAlbum)
                .frame(width: columns.albumWidth, alignment: .leading)
            if columns.showsExtras {
                label(SongListStrings.columnExtras)
                    .frame(width: columns.extrasWidth, alignment: .leading)
            }
            if columns.showsPlays {
                heading(.plays, SongListStrings.columnPlays)
                    .frame(width: columns.playsWidth, alignment: .leading)
            }
            heading(.duration, SongListStrings.columnTime)
                .frame(width: columns.timeWidth, alignment: .leading)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SongColumns.edge)
        .frame(height: SongColumns.headingHeight)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9, style: .continuous)
                .fill(tokens.hifi.panel.resolve(scheme).opacity(0.76))
        }
        .overlay(alignment: .bottom) {
            tokens.hifi.veil.resolve(scheme).opacity(0.16).frame(height: 1)
        }
    }

    @ViewBuilder
    private func heading(_ key: SongOrder.Key, _ title: LocalizedStringResource) -> some View {
        if let order {
            let isActive = order.key == key
            Button { onSort(key) } label: {
                HStack(spacing: 4) {
                    label(title, isActive: isActive)
                    if isActive {
                        Image(systemName: order.direction == .ascending ? "chevron.up" : "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                            .accessibilityHidden(true)
                    }
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help(Text(SongListStrings.sortHelp))
            .accessibilityAddTraits(isActive ? .isSelected : [])
            .accessibilityIdentifier("songs.sort.\(key.rawValue)")
        } else {
            label(title)
        }
    }

    private func label(_ title: LocalizedStringResource, isActive: Bool = false) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle((isActive ? tokens.hifi.text : tokens.hifi.textSoft).resolve(scheme))
            .lineLimit(1)
    }
}
