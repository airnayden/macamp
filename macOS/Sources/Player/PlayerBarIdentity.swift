// PlayerBarIdentity — what is playing: cover, title, artist, format and heart.
//
// Cover and title open the full player, the artist opens their page, the format line
// opens the signal path. Re-renders on a track or cover change only, never on elapsed
// progress. The title takes two still lines instead of one that slides: a name that
// has to be read should hold still, and the tooltip has the rest of a very long one.
import CoreGraphics
import DesignSystem
import Persistence
import SwiftUI

struct PlayerBarIdentity: View {
    let layout: PlayerBarLayout
    var trackRecord: TrackRecord?
    var onIdentityTap: (() -> Void)?

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var artworkImage: CGImage?

    var body: some View {
        HStack(spacing: layout.isCompact ? 10 : 13) {
            cover
            words
                .frame(maxWidth: .infinity, alignment: .leading)
            if let trackRecord, trackRecord.id == environment.player.currentTrack?.trackID {
                PlayerBarHeart(track: trackRecord)
            }
        }
        .frame(width: layout.songWidth)
        .task(id: artworkHash) { decodeArtwork() }
    }

    private var cover: some View {
        Button { onIdentityTap?() } label: {
            coverFace
                .frame(width: layout.coverSize, height: layout.coverSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(MacAMPStrings.playerOpen))
        .accessibilityLabel(Text(MacAMPStrings.playerOpen))
        .accessibilityIdentifier("player.cover")
    }

    @ViewBuilder
    private var coverFace: some View {
        if let artworkImage {
            Image(decorative: artworkImage, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: layout.coverSize, height: layout.coverSize)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: tokens.hifi.keyShadow.resolve(scheme), radius: 5, y: 3)
        } else {
            Image(systemName: environment.player.currentTrack == nil ? "recordingtape" : "music.note")
                .font(.system(size: layout.coverSize * 0.36))
                .foregroundStyle(tokens.hifi.textSoft.dark.color.opacity(0.6))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onGlass(cornerRadius: 6)
        }
    }

    @ViewBuilder
    private var words: some View {
        if let track = environment.player.currentTrack {
            VStack(alignment: .leading, spacing: 3) {
                title(Text(verbatim: track.title ?? track.filePath))
                    .help(Text(verbatim: track.title ?? track.filePath))
                    .onTapGesture { onIdentityTap?() }
                    .pointingHandCursor()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onIdentityTap?() }
                    .accessibilityIdentifier("player.identity")
                if let artist = track.artist, !artist.isEmpty {
                    ArtistLink(name: artist, artistId: trackRecord?.artistId)
                        .font(.system(size: 13))
                        .lineLimit(1)
                        .transformEnvironment(\.designTokens) { tokens in
                            // The metal needs its own ink: the lists' grey fades on silver.
                            tokens.colors.textSecondary = tokens.hifi.textSoft
                            tokens.colors.accent = tokens.hifi.gold
                        }
                }
                SignalPathButton(trackRecord: trackRecord)
                    .padding(.top, 1)
            }
            .contextMenu {
                CopySongButton(text: SongCopy.line(title: track.shownTitle, artist: track.artist))
            }
        } else {
            VStack(alignment: .leading, spacing: 3) {
                title(Text(MacAMPStrings.notPlaying))
                    .accessibilityIdentifier("player.identity")
                if nav.isWelcoming {
                    Text(WelcomeStrings.playerHint)
                        .font(.system(size: 13))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                        .lineLimit(2)
                }
            }
        }
    }

    private func title(_ text: Text) -> some View {
        text
            .font(.system(size: layout.isCompact ? 14 : 15, weight: .semibold))
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var artworkHash: String? {
        environment.player.artwork?.contentHash
    }

    private func decodeArtwork() {
        artworkImage = AlbumArtImage.decode(environment.player.artwork?.data, maxPixel: 176)
    }
}

/// The heart of the song that is playing, in step with the hearts in the lists.
struct PlayerBarHeart: View {
    let track: TrackRecord

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var isFavourite = false

    var body: some View {
        Button(action: toggle) {
            Image(systemName: isFavourite ? "heart.fill" : "heart")
                .font(.system(size: 17))
                .foregroundStyle(
                    isFavourite ? tokens.hifi.gold.resolve(scheme) : tokens.hifi.textSoft.resolve(scheme)
                )
                .frame(width: 26, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(label))
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier("player.favourite")
        .task(id: loadKey) { await load() }
        .onFavouriteChange(in: environment) { change in
            guard let id = track.id, change.trackIds.contains(id) else { return }
            isFavourite = change.isFavourite
        }
    }

    private var label: LocalizedStringResource {
        isFavourite ? FavouritesStrings.remove : FavouritesStrings.add
    }

    private var loadKey: ScrubberHeatLoadKey {
        ScrubberHeatLoadKey(profileId: TrackRowActions(environment: environment).activeProfileId, trackId: track.id)
    }

    private func load() async {
        guard let trackId = track.id else { return }
        let repository = TrackRepository(environment.database)
        let resolved = try? await repository.resolvedTracks(profileId: loadKey.profileId, trackIds: [trackId])
        guard !Task.isCancelled else { return }
        isFavourite = resolved?[trackId]?.isFavourite ?? false
    }

    private func toggle() {
        let was = isFavourite
        isFavourite = !was
        TrackRowActions(environment: environment).toggleFavourite(track, wasFavourite: was)
    }
}
