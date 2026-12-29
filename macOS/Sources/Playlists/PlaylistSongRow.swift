// PlaylistSongRow — one song on a cassette. It only draws, like `SongRow`, and has fewer
// columns: what matters on a tape is what plays, how long, and in which order.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct PlaylistSongRow: View {
    /// `nil` until the song was read.
    let song: TrackRecord?
    let state: SongRowState
    /// Whether the row can be dragged to another place.
    let canMove: Bool
    let actions: SongRowActions
    let onRemove: () -> Void

    static let height: CGFloat = 46

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            if let song {
                SongCover(
                    track: song,
                    isCurrent: state.isCurrent,
                    isPlaying: state.isPlaying,
                    isRowHovered: isHovered,
                    onPlay: actions.play
                )
                words(song)
                marks
                time(song)
                    .frame(width: 58, alignment: .trailing)
            } else {
                Spacer()
            }
            edges
        }
        .padding(.horizontal, 10)
        .frame(height: Self.height)
        .opacity(song.map { $0.availability == .present } ?? true ? 1 : 0.55)
        .background { highlight }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(state.isSelected ? .isSelected : [])
    }

    private func words(_ song: TrackRecord) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Text(verbatim: song.displayTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(
                        state.isCurrent
                            ? CoverGlow.macAMP.glyph(for: scheme).color
                            : tokens.hifi.text.resolve(scheme)
                    )
                    .help(Text(verbatim: song.displayTitle))
                SongAvailabilityMark(availability: song.availability)
            }
            if let artist = song.artistName, !artist.isEmpty {
                ArtistLink(name: artist, artistId: song.artistId)
                    .font(.system(size: 12.5, weight: .medium))
                    .hiFiInk()
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var marks: some View {
        HStack(spacing: 10) {
            if let karaoke = state.karaoke {
                KaraokeBadge(state: karaoke, onDequeue: actions.dequeueKaraoke)
            } else if let makeKaraoke = actions.makeKaraoke, isHovered {
                KaraokeRenderButton(action: makeKaraoke)
            }
            // An empty heart on every row would be a column of nothing.
            FavouriteButton(isFavourite: state.isFavourite, action: actions.toggleFavourite)
                .opacity(state.isFavourite || isHovered ? 1 : 0)
        }
        .font(.system(size: 13, weight: .medium))
        .hiFiInk()
        .fixedSize()
    }

    private func time(_ song: TrackRecord) -> some View {
        Text(verbatim: song.duration.map(SongWaveGeometry.clock) ?? "")
            .font(.system(size: 13.5, weight: .medium).monospacedDigit())
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .lineLimit(1)
    }

    private var edges: some View {
        HStack(spacing: 4) {
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .frame(width: 28, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help(Text(MacAMPStrings.playlistRemove))
            .accessibilityLabel(Text(MacAMPStrings.playlistRemove))
            .accessibilityIdentifier("playlist.remove")
            if canMove {
                // Says that the row can be dragged; the whole row is the handle.
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 20)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        .opacity(isHovered ? 1 : 0.7)
    }

    @ViewBuilder
    private var highlight: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        if state.isSelected {
            shape.fill(tokens.hifi.pick.resolve(scheme).opacity(isHovered ? 0.24 : 0.18))
        } else if state.isCurrent || isHovered {
            shape.fill(tokens.hifi.veil.resolve(scheme).opacity(state.isCurrent ? 0.12 : 0.06))
        }
    }
}

/// Says that a song's file is gone, or on a disk that is not connected.
struct SongAvailabilityMark: View {
    let availability: Availability

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch availability {
        case .present:
            EmptyView()
        case .missing:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(tokens.colors.warning.resolve(scheme))
                .help(Text(MacAMPStrings.badgeMissing))
                .accessibilityLabel(Text(MacAMPStrings.badgeMissing))
        case .externalOffline:
            Image(systemName: "externaldrive.badge.xmark")
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .help(Text(MacAMPStrings.badgeOffline))
                .accessibilityLabel(Text(MacAMPStrings.badgeOffline))
        }
    }
}
