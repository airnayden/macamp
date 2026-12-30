// SongRow — one song in the main lists: all songs, a folder, search results.
//
// The row only draws. Whether it is selected, playing or a favourite is worked out by
// the list and handed over as plain values, so a list of a hundred thousand songs costs
// what its twenty visible rows cost.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

/// What a row is told about its song.
struct SongRowState: Equatable {
    var isCurrent = false
    /// Current, and not paused.
    var isPlaying = false
    var isSelected = false
    /// Every row shows its checkbox, not only the one under the pointer.
    var isChecking = false
    var isFavourite = false
    var plays: Int?
    var bpm: Double?
    var hasLyrics = false
    /// The lyrics follow the music. Only the lyrics screen knows.
    var isSynced = false
    var karaoke: TrackRowKaraokeState?
}

struct SongRowActions {
    var play: () -> Void
    var toggleSelection: () -> Void
    var toggleFavourite: () -> Void
    var makeKaraoke: (() -> Void)?
    var dequeueKaraoke: (() -> Void)?
}

struct SongRow: View {
    let track: TrackRecord
    let state: SongRowState
    let columns: SongColumns
    let actions: SongRowActions
    /// How deep the song sits in an open folder.
    var indent: CGFloat = 0
    /// Where no other song adjoins, so that the shade behind the words ends softly.
    var fade = WordShadeFade.never

    var body: some View {
        SongRowFace(track: track, state: state, columns: columns, actions: actions, indent: indent, fade: fade)
            .litDial(state.isCurrent)
    }
}

private struct SongRowFace: View {
    let track: TrackRecord
    let state: SongRowState
    let columns: SongColumns
    let actions: SongRowActions
    let indent: CGFloat
    let fade: WordShadeFade

    @Environment(\.isOnLitDial) private var isOnLitDial
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.albumsAreRare) private var albumsAreRare
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: SongColumns.gap) {
            HStack(spacing: 0) {
                checkbox
                    .frame(width: SongColumns.checkWidth, alignment: .leading)
                SongCover(
                    track: track,
                    isCurrent: state.isCurrent,
                    isPlaying: state.isPlaying,
                    isRowHovered: isHovered,
                    onPlay: actions.play
                )
                // Above the title's shade, which reaches this far.
                .zIndex(1)
                .padding(.trailing, SongColumns.coverGap)
                .padding(.leading, indent)
                words
                    .frame(width: max(0, columns.titleWidth - indent), alignment: .leading)
            }
            ForEach(columns.shown) { column in
                cell(column)
                    .frame(width: columns.width(of: column), alignment: .leading)
            }
            heart
                .frame(width: SongColumns.heartWidth)
        }
        .padding(.horizontal, SongColumns.edge)
        .frame(height: SongColumns.rowHeight)
        .opacity(track.availability == .present ? 1 : 0.55)
        .background { highlight }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("song.row")
        .accessibilityAddTraits(state.isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func cell(_ column: SongColumn) -> some View {
        switch column {
        case .album: album
        case .genre: number(track.genre ?? "", isQuiet: true)
        case .year: number(track.year.flatMap { $0 > 0 ? String($0) : nil } ?? "", isQuiet: true)
        case .bpm: number(state.bpm.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "")
        case .extras: extras
        case .plays: number(state.plays.map { $0.formatted() } ?? "", isQuiet: state.plays == 0)
        case .time: number(track.duration.map(SongWaveGeometry.clock) ?? "")
        }
    }

    // MARK: Title and artist

    private var words: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Text(verbatim: track.displayTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(
                        state.isCurrent && !isOnLitDial
                            ? tokens.playingInk(scheme)
                            : tokens.hifi.text.resolve(scheme)
                    )
                    .lineLimit(1)
                    .help(Text(verbatim: track.displayTitle))
                SongAvailabilityMark(availability: track.availability)
            }
            if let artist = track.artistName, !artist.isEmpty {
                ArtistLink(name: artist, artistId: track.artistId)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                    .hiFiInk()
            }
        }
        .rowShade(!isHighlighted, minWidth: columns.titleWidth * 0.45, fade: fade)
    }

    @ViewBuilder
    private var album: some View {
        let title = track.albumTitle ?? ""
        let width = columns.albumWidth * 0.55
        if !title.isEmpty {
            Text(verbatim: title)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(tokens.hifi.label.resolve(scheme))
                .lineLimit(1)
                .help(Text(verbatim: title))
                .wordShade(
                    !isHighlighted,
                    height: SongColumns.rowHeight,
                    minWidth: albumsAreRare ? nil : width,
                    fade: albumsAreRare ? .around : fade
                )
        } else {
            // Among albums the shade stays, or the column would have a hole in it. Where
            // hardly any song has one there is no column, and nothing to read here.
            Color.clear
                .frame(width: 1, height: 1)
                .rowShade(!isHighlighted && !albumsAreRare, minWidth: width, fade: fade)
        }
    }

    // MARK: Marks

    private var extras: some View {
        HStack(spacing: 10) {
            if let karaoke = state.karaoke {
                KaraokeBadge(state: karaoke, onDequeue: actions.dequeueKaraoke)
            } else if let makeKaraoke = actions.makeKaraoke {
                KaraokeRenderButton(action: makeKaraoke)
                    .opacity(isHovered ? 1 : 0.5)
            }
            if state.isSynced {
                Image(systemName: "waveform")
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .help(Text(MacAMPStrings.lyricsBrowserSyncedBadge))
                    .accessibilityLabel(Text(MacAMPStrings.lyricsBrowserSyncedBadge))
            } else if state.hasLyrics {
                Image(systemName: "text.alignleft")
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .help(Text(SongListStrings.hasLyrics))
                    .accessibilityLabel(Text(SongListStrings.hasLyrics))
            }
        }
        .font(.system(size: 13, weight: .medium))
        .rowShade(!isHighlighted && hasExtras, fade: fade)
        .hiFiInk()
    }

    private var hasExtras: Bool {
        state.hasLyrics || state.isSynced || state.karaoke != nil || actions.makeKaraoke != nil
    }

    @ViewBuilder
    private func number(_ text: String, isQuiet: Bool = false) -> some View {
        if text.isEmpty {
            Color.clear.frame(height: 1)
        } else {
            Text(verbatim: text)
                .font(.system(size: 13.5, weight: .medium).monospacedDigit())
                .foregroundStyle((isQuiet ? tokens.hifi.textSoft : tokens.hifi.text).resolve(scheme))
                .lineLimit(1)
                .rowShade(!isHighlighted, fade: fade)
        }
    }

    private var heart: some View {
        FavouriteButton(isFavourite: state.isFavourite, action: actions.toggleFavourite)
            .font(.system(size: 14))
            .hiFiInk()
            .rowShade(!isHighlighted, fade: fade)
    }

    // MARK: Selection

    @ViewBuilder
    private var checkbox: some View {
        if state.isChecking || isHovered {
            SongCheckbox(isOn: state.isSelected, action: actions.toggleSelection)
        } else {
            Color.clear.frame(width: 1, height: 1)
        }
    }

    private var isHighlighted: Bool {
        state.isSelected || state.isCurrent || isHovered
    }

    /// A highlighted row is shaded as a whole, so its words need no shade of their own.
    @ViewBuilder
    private var highlight: some View {
        if isHighlighted {
            let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
            shape
                .fill(isOnLitDial ? .clear : tokens.hifi.stage.resolve(scheme).opacity(scheme == .dark ? 0.58 : 0.72))
                .overlay { shape.fill(tint) }
        }
    }

    private var tint: Color {
        if state.isSelected { return tokens.hifi.pick.resolve(scheme).opacity(isHovered ? 0.24 : 0.18) }
        if isOnLitDial { return .clear }
        return tokens.hifi.veil.resolve(scheme).opacity(state.isCurrent ? 0.12 : 0.07)
    }
}

extension EnvironmentValues {
    /// Most songs of the list have no album; see ``SongRow``.
    @Entry var albumsAreRare = false
}

/// The square that picks a song without leaving the others.
struct SongCheckbox: View {
    let isOn: Bool
    var name: LocalizedStringResource = SongListStrings.select
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        Button(action: action) {
            ZStack {
                if isOn {
                    shape.fill(tokens.hifi.gold.resolve(scheme))
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(tokens.hifi.onPrimary.resolve(scheme))
                } else {
                    shape.fill(tokens.hifi.panel.resolve(scheme).opacity(0.6))
                    shape.strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.62), lineWidth: 1.5)
                }
            }
            .frame(width: 17, height: 17)
            .frame(width: SongColumns.checkWidth, height: SongColumns.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(name))
        .accessibilityLabel(Text(name))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension View {
    /// The shade behind one cell of a row, as tall as the row.
    func rowShade(_ isOn: Bool = true, minWidth: CGFloat? = nil, fade: WordShadeFade) -> some View {
        wordShade(isOn, height: SongColumns.rowHeight, minWidth: minWidth, fade: fade)
    }

    /// Lends the small shared controls (artist link, heart, karaoke marks) the ink that
    /// reads on the artwork, without changing how they look on the other screens.
    func hiFiInk() -> some View {
        transformEnvironment(\.designTokens) { tokens in
            tokens.colors.textSecondary = tokens.hifi.textSoft
            tokens.colors.textTertiary = tokens.hifi.textSoft
            tokens.colors.accent = tokens.hifi.gold
        }
    }
}
