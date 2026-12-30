import DesignSystem
import Persistence
import SwiftUI

/// The line above the songs. Each heading sorts by its column, a second press turns the
/// order round. The key at its end, or a right-click, chooses the columns.
struct SongListHeadings: View {
    let columns: SongColumns
    /// `nil` where the list stands in an order of its own.
    let order: SongOrder?
    /// `nil` where it cannot be put in another one; the headings are then only labels.
    var onSort: ((SongOrder?) -> Void)?
    /// Whether the list can go back to an order of its own.
    var hasOwnOrder = false

    @Environment(AppSettings.self) private var settings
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
            ForEach(columns.shown) { column in
                heading(column.sortKey, column.title, help: column == .bpm ? SongListStrings.bpmHelp : nil)
                    .frame(width: columns.width(of: column), alignment: .leading)
            }
            columnKey
                .frame(width: SongColumns.heartWidth)
        }
        .padding(.horizontal, SongColumns.edge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: SongColumns.headingHeight)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9, style: .continuous)
                .fill(tokens.hifi.panel.resolve(scheme).opacity(0.76))
        }
        .overlay(alignment: .bottom) {
            tokens.hifi.veil.resolve(scheme).opacity(0.16).frame(height: 1)
        }
        .contentShape(Rectangle())
        .contextMenu { choices }
    }

    @ViewBuilder
    private func heading(
        _ key: SongOrder.Key?,
        _ title: LocalizedStringResource,
        help: LocalizedStringResource? = nil
    ) -> some View {
        if let onSort, let key {
            let isActive = order?.key == key
            Button { onSort(order?.clicking(key) ?? .natural(key)) } label: {
                HStack(spacing: 4) {
                    label(title, isActive: isActive)
                    if isActive {
                        Image(systemName: order?.direction == .ascending ? "chevron.up" : "chevron.down")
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
            .help(Text(help ?? SongListStrings.sortHelp))
            .accessibilityAddTraits(isActive ? .isSelected : [])
            .accessibilityIdentifier("songs.sort.\(key.rawValue)")
        } else if let help {
            label(title).help(Text(help))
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

    // MARK: Columns

    private var columnKey: some View {
        Menu { choices } label: {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .frame(width: SongColumns.heartWidth, height: SongColumns.headingHeight)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(SongListStrings.chooseColumns))
        .accessibilityLabel(Text(SongListStrings.chooseColumns))
        .accessibilityIdentifier("songs.columns")
    }

    @ViewBuilder
    private var choices: some View {
        Section {
            ForEach(SongColumn.allCases) { column in
                Toggle(isOn: Binding(
                    get: { settings.songColumns.contains(column) },
                    set: { isOn in
                        if isOn { settings.songColumns.insert(column) } else { settings.songColumns.remove(column) }
                    }
                )) { Text(column.title) }
            }
        } header: {
            Text(SongListStrings.columns)
        }
        Divider()
        Button { settings.songColumns = SongColumn.standard } label: { Text(SongListStrings.standardColumns) }
            .disabled(settings.songColumns == SongColumn.standard)
        if hasOwnOrder, let onSort {
            Button { onSort(nil) } label: { Text(SongListStrings.ownOrder) }
                .disabled(order == nil)
        }
    }
}

extension SongColumn {
    var title: LocalizedStringResource {
        switch self {
        case .album: MacAMPStrings.columnAlbum
        case .genre: SongListStrings.genreMenu
        case .year: SongListStrings.columnYear
        case .bpm: SongListStrings.columnBPM
        case .extras: SongListStrings.columnExtras
        case .plays: SongListStrings.columnPlays
        case .time: SongListStrings.columnTime
        }
    }
}
