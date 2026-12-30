// SongMenu — what a song, or several picked ones, can be asked to do. The same on every
// screen; a screen adds what only it can do, such as taking a song off a playlist.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct SongMenu<Extra: View>: View {
    /// In the order they are listed: a `Set` has none, and songs picked from an album should
    /// not arrive in a playlist shuffled.
    let songs: [TrackRecord]
    let sheets: SongSheets
    /// Whether the songs may be taken out of the library from here.
    var canDelete = false
    let onPlay: () -> Void
    @ViewBuilder var extra: Extra

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        Button(action: onPlay) {
            Label { Text(MacAMPStrings.menuPlay) } icon: { Image(systemName: "play.fill") }
        }
        Button { actions.playNext(refs) } label: {
            Label { Text(MacAMPStrings.menuPlayNext) } icon: { Image(systemName: "text.insert") }
        }
        Button { actions.enqueue(refs) } label: {
            Label { Text(MacAMPStrings.menuAddToQueue) } icon: { Image(systemName: "text.append") }
        }
        KaraokeRenderMenuButton(filePaths: songs.map(\.filePath), enabled: settings.karaokeEnabled)
        Divider()
        Menu {
            SongPlaylistChoices(songs: songs, sheets: sheets)
        } label: {
            Label { Text(MacAMPStrings.menuAddToPlaylist) } icon: { Image(systemName: "music.note.list") }
        }
        moreLikeThis
        places
        CopySongButton(text: SongCopy.text(songs))
        Divider()
        Button { sheets.editTags(songs) } label: {
            Label { editTagsTitle } icon: { Image(systemName: "tag") }
        }
        Button { sheets.analyzeLoudness(songs, in: environment) } label: {
            Label {
                Text(ReplayGainTagStrings.analyze)
            } icon: {
                Image(systemName: "waveform.badge.magnifyingglass")
            }
        }
        Button { sheets.askToWriteReplayGain(songs, in: environment) } label: {
            Label { Text(ReplayGainTagStrings.write) } icon: { Image(systemName: "tag.square") }
        }
        Button { sheets.verifyFiles(songs) } label: {
            Label { Text(IntegrityStrings.menuVerify) } icon: { Image(systemName: "checkmark.shield") }
        }
        .accessibilityIdentifier("track.action.verifyFiles")
        extra
        if canDelete {
            Divider()
            Button(role: .destructive) { sheets.deletion = Set(songs.compactMap(\.id)) } label: {
                Label { Text(MacAMPStrings.menuDeleteTracks(songs.count)) } icon: { Image(systemName: "trash") }
            }
        }
    }

    private var actions: TrackRowActions {
        TrackRowActions(environment: environment)
    }

    private var refs: [TrackRef] {
        songs.map { TrackRef(record: $0) }
    }

    private var editTagsTitle: Text {
        songs.count > 1 ? Text(MacAMPStrings.tagsMenuMulti(songs.count)) : Text(MacAMPStrings.tagsMenuSingle)
    }

    /// Where a single song belongs. The screen it would lead to is not offered on itself.
    @ViewBuilder
    private var places: some View {
        if songs.count == 1, let song = songs.first {
            if let album = song.albumId, nav.sidebar != .fixed(.albums) {
                Button { nav.openAlbum(album) } label: {
                    Label { Text(SongListStrings.showAlbum) } icon: { Image(systemName: "square.stack") }
                }
            }
            if let artist = song.artistId {
                Button { nav.openArtist(artist) } label: {
                    Label { Text(SongListStrings.showArtist) } icon: { Image(systemName: "music.mic") }
                }
            }
        }
    }

    // MARK: More like this

    /// Built around the first picked song. The bundle is `.nlCreation` because the action
    /// makes a new playlist the same way a typed request does. Missing altogether where
    /// that is switched off; greyed out, not hidden, for a song whose file is missing.
    @ViewBuilder
    private var moreLikeThis: some View {
        if environment.intelligence != nil, settings.isEnabled(.nlCreation) {
            let seed = songs.first
            let isUsable = seed?.availability == .present
            Button { proposeMore(like: seed) } label: {
                Label { Text(Self.moreLikeThisLabel(for: seed)) } icon: { Image(systemName: "wand.and.stars") }
            }
            .disabled(!isUsable)
            .help(isUsable ? AIActionStrings.moreLikeThisHelp : AIActionStrings.moreLikeThisUnavailable)
            .accessibilityIdentifier("track.action.moreLikeThis")
        }
    }

    /// Names the song it starts from, unless all there is to name is a piece of a path.
    static func moreLikeThisLabel(for seed: TrackRecord?) -> LocalizedStringResource {
        guard let title = seed?.title, !title.isEmpty else { return AIActionStrings.moreLikeThis }
        return AIActionStrings.moreLikeThisNamed(track: title)
    }

    /// Writes nothing: the proposal goes to the window's review sheet first.
    private func proposeMore(like seed: TrackRecord?) {
        guard let assistant = environment.intelligence?.assistant,
              let seed,
              let trackId = seed.id,
              seed.availability == .present
        else { return }
        let title = seed.title ?? (seed.filePath as NSString).lastPathComponent
        let profileId = actions.activeProfileId
        Task { @MainActor in
            let proposal = await assistant.proposeMix(
                from: .similaritySeed(trackId: trackId),
                named: String(localized: AIActionStrings.moreLikeName(track: title)),
                profileId: profileId
            )
            guard let proposal else {
                environment.toast.show(text: String(localized: AIActionStrings.nothingToPropose))
                return
            }
            nav.review(proposal)
        }
    }
}

/// The listener's playlists to add songs to, and a new one. In the song menu and on the
/// bar for picked songs.
struct SongPlaylistChoices: View {
    let songs: [TrackRecord]
    let sheets: SongSheets

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        Button { sheets.namePlaylist(for: songs) } label: {
            Label { Text(MacAMPStrings.menuNewPlaylist) } icon: { Image(systemName: "plus") }
        }
        if !environment.playlists.playlists.isEmpty { Divider() }
        ForEach(environment.playlists.playlists, id: \.playlist.id) { item in
            Button(item.playlist.name) {
                TrackRowActions(environment: environment)
                    .addTracks(songs.compactMap(\.id), toPlaylist: item.playlist)
            }
        }
    }
}
