// The cards of the Karaoke Queue screen: the version being made, with its progress, and the
// ones waiting.
import DesignSystem
import Persistence
import SwiftUI

/// The song whose singer is being taken out.
struct KaraokeNowCard: View {
    let path: String
    /// `nil` until it was looked up, and for a song outside this profile's library.
    let song: TrackRecord?
    let onStop: () -> Void

    var body: some View {
        VStack(spacing: 11) {
            HStack(spacing: 14) {
                KaraokeCardLabel(song: song, path: path)
                KaraokePercent()
                CardButton(
                    icon: "stop.fill",
                    label: MacAMPStrings.karaokeQueueStop,
                    identifier: "karaokeQueue.row.stop",
                    action: onStop
                )
            }
            KaraokeProgressBar()
        }
        .padding(.leading, DownloadCard.edge)
        .padding(.trailing, DownloadCard.edge - 8)
        .frame(height: DownloadsActiveRow.height)
        .hiFiCard()
    }
}

struct WaitingFile: Identifiable {
    let path: String
    /// `nil` until it was looked up, and for a song outside this profile's library.
    let song: TrackRecord?

    var id: String {
        path
    }
}

/// A song waiting for its turn. The first of them comes next.
struct KaraokeWaitingCard: View {
    let item: WaitingFile
    let canMove: Bool
    let onStart: () -> Void
    let onRemove: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            KaraokeCardLabel(song: item.song, path: item.path)
            HStack(spacing: 2) {
                CardButton(
                    icon: "play.fill",
                    label: MacAMPStrings.karaokeQueueStartNow,
                    identifier: "karaokeQueue.row.startNow",
                    action: onStart
                )
                CardButton(
                    icon: "xmark",
                    label: MacAMPStrings.karaokeQueueRemove,
                    identifier: "karaokeQueue.row.remove",
                    action: onRemove
                )
                if canMove {
                    // Says that the card can be dragged; all of it is the handle.
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                        .frame(width: 22)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.leading, DownloadCard.edge)
        .padding(.trailing, DownloadCard.edge - 8)
        .frame(height: DownloadCard.height)
        .hiFiCard()
        .contextMenu {
            Button(action: onStart) {
                Label { Text(MacAMPStrings.karaokeQueueStartNow) } icon: { Image(systemName: "play.fill") }
            }
            Button(role: .destructive, action: onRemove) {
                Label { Text(MacAMPStrings.karaokeQueueRemove) } icon: { Image(systemName: "trash") }
            }
        }
    }
}

private struct KaraokeCardLabel: View {
    let song: TrackRecord?
    let path: String

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            SongPicture(track: song)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                if let artist = song?.artistName, !artist.isEmpty {
                    Text(verbatim: artist)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A part of a longer file stands for all of it, by the name of the album.
    private var title: String {
        if let song, song.cueStartFrame == TrackRecord.wholeFileCueStartFrame { return song.displayTitle }
        if let album = song?.albumTitle, !album.isEmpty { return album }
        return URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }
}

/// "Taking out the singer 62%". By itself, like the bar below it, so that the cards are not
/// drawn again each time the progress moves.
private struct KaraokePercent: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(MacAMPStrings.karaokeQueueRenderingCaption)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            Text(
                environment.karaokeQueueStore.currentProgress,
                format: .percent.precision(.fractionLength(0)).rounded(rule: .down)
            )
            .font(HiFiFont.display(15, bold: true))
            .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            .frame(minWidth: 40, alignment: .trailing)
        }
        .lineLimit(1)
        .fixedSize()
    }
}

private struct KaraokeProgressBar: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        SegmentBar(fraction: environment.karaokeQueueStore.currentProgress, height: 11, segments: 24)
            .padding(.trailing, 8)
    }
}
