// SongRow — one song in a list: cover, name, artist, its marks and how long it is.
//
// The song that plays stands on a lighter ground, in the tube look on a lit dial.
import DesignSystem
import Persistence
import SwiftUI

struct SongRow: View {
    enum Leading { case cover, number }

    let track: TrackRecord
    var leading = Leading.cover

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        SongRowFace(track: track, leading: leading, isCurrent: isCurrent)
            .padding(.horizontal, 10)
            .frame(minHeight: 56)
            .background {
                if isCurrent, tokens.look == .neon {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(tokens.hifi.veil.resolve(scheme).opacity(scheme == .dark ? 0.16 : 0.12))
                }
            }
            .litDial(isCurrent, cornerRadius: 9)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .opacity(track.availability == .present ? 1 : 0.55)
            .contentShape(Rectangle())
    }

    private var isCurrent: Bool {
        track.id != nil && track.id == environment.player.currentTrack?.trackID
    }
}

private struct SongRowFace: View {
    let track: TrackRecord
    let leading: SongRow.Leading
    let isCurrent: Bool

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            switch leading {
            case .cover: SongPicture(track: track)
            case .number: number
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: track.shownTitle)
                    .modifier(SongTitleWords())
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                if let artist = track.artistName, !artist.isEmpty {
                    Text(verbatim: artist)
                        .words(14)
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            marks
        }
        .accessibilityElement(children: .combine)
    }

    private var number: some View {
        Text(verbatim: track.trackNumber.map(String.init) ?? "")
            .words(14, .semibold)
            .monospacedDigit()
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .frame(minWidth: 28)
            .accessibilityHidden(true)
    }

    private var marks: some View {
        HStack(spacing: 11) {
            switch track.availability {
            case .present: EmptyView()
            case .missing:
                mark("exclamationmark.triangle.fill", MacAMPStrings.badgeMissing, tokens.colors.warning.resolve(scheme))
            case .externalOffline:
                mark("externaldrive.badge.xmark", MacAMPStrings.badgeOffline, tokens.hifi.textSoft.resolve(scheme))
            }
            if isCurrent {
                PlayingBars(
                    color: tokens.look == .tube ? DialInk.strong : tokens.playingInk(scheme),
                    isMoving: environment.player.isPlaying,
                    size: CGSize(width: 19, height: 16)
                )
            }
            if environment.favourites.contains(track.id) {
                mark("heart.fill", MacAMPStrings.favourite, tokens.hifi.gold.resolve(scheme))
            }
            if let seconds = track.duration {
                Text(verbatim: SongWaveGeometry.clock(seconds))
                    .words(14)
                    .monospacedDigit()
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .frame(minWidth: 34, alignment: .trailing)
            }
        }
    }

    private func mark(_ icon: String, _ name: LocalizedStringResource, _ color: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 13))
            .foregroundStyle(color)
            .accessibilityLabel(Text(name))
    }
}

/// The name of a song in a list. The tube look prints it in its own face.
struct SongTitleWords: ViewModifier {
    @Environment(\.designTokens) private var tokens

    func body(content: Content) -> some View {
        if tokens.look == .tube { content.headingWords(16) } else { content.words(16, .semibold) }
    }
}

extension TrackRecord {
    /// Its name, or that of its file.
    var shownTitle: String {
        title ?? URL(fileURLWithPath: filePath).deletingPathExtension().lastPathComponent
    }
}
