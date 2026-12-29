// AlbumActions — playing, queueing and collecting a whole album, wherever it is shown.
import Persistence
import Services
import SwiftUI
import ViewModels

@MainActor
struct AlbumActions {
    let environment: AppEnvironment

    private var rows: TrackRowActions {
        TrackRowActions(environment: environment)
    }

    /// The album's songs in the order they are on the record.
    func songs(of albumId: Int64) async -> [TrackRecord] {
        let repository = TrackRepository(environment.database)
        return await (try? repository.songs(profileId: rows.activeProfileId, albumId: albumId)) ?? []
    }

    func play(_ albumId: Int64, shuffled: Bool = false) {
        Task { await play(songs(of: albumId), of: albumId, shuffled: shuffled) }
    }

    /// - Parameter first: where to start; the first song when `nil`.
    func play(_ songs: [TrackRecord], of albumId: Int64, from first: Int64? = nil, shuffled: Bool = false) {
        guard !songs.isEmpty else { return }
        let refs = songs.map { TrackRef(record: $0) }
        rows.play(shuffled ? refs.shuffled() : refs, startingAt: first, source: .albumDetail(id: albumId))
        // A song that was clicked starts the album from there, however it is set to go on.
        if first == nil { environment.player.setShuffle(shuffled) }
    }

    func playNext(_ albumId: Int64) {
        Task { await rows.playNext(songs(of: albumId).map { TrackRef(record: $0) }) }
    }

    func enqueue(_ albumId: Int64) {
        Task { await rows.enqueue(songs(of: albumId).map { TrackRef(record: $0) }) }
    }

    func add(_ albumId: Int64, to playlist: PlaylistRecord) {
        Task { await rows.addTracks(songs(of: albumId).compactMap(\.id), toPlaylist: playlist) }
    }
}

/// What an album can be asked to do as a whole.
struct AlbumMenu: View {
    let albumId: Int64
    let artistId: Int64?
    let sheets: SongSheets

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        let actions = AlbumActions(environment: environment)
        Button { actions.play(albumId) } label: {
            Label { Text(MacAMPStrings.menuPlay) } icon: { Image(systemName: "play.fill") }
        }
        Button { actions.play(albumId, shuffled: true) } label: {
            Label { Text(LibraryGridStrings.shuffle) } icon: { Image(systemName: "shuffle") }
        }
        Button { actions.playNext(albumId) } label: {
            Label { Text(MacAMPStrings.menuPlayNext) } icon: { Image(systemName: "text.insert") }
        }
        Button { actions.enqueue(albumId) } label: {
            Label { Text(MacAMPStrings.menuAddToQueue) } icon: { Image(systemName: "text.append") }
        }
        Divider()
        Menu {
            Button { Task { await sheets.namePlaylist(for: actions.songs(of: albumId)) } } label: {
                Label { Text(MacAMPStrings.menuNewPlaylist) } icon: { Image(systemName: "plus") }
            }
            if !environment.playlists.playlists.isEmpty { Divider() }
            ForEach(environment.playlists.playlists, id: \.playlist.id) { item in
                Button(item.playlist.name) { actions.add(albumId, to: item.playlist) }
            }
        } label: {
            Label { Text(MacAMPStrings.menuAddToPlaylist) } icon: { Image(systemName: "music.note.list") }
        }
        if let artistId {
            Button { nav.openArtist(artistId) } label: {
                Label { Text(SongListStrings.showArtist) } icon: { Image(systemName: "music.mic") }
            }
        }
        Divider()
        Button { Task { await sheets.editTags(actions.songs(of: albumId)) } } label: {
            Label { Text(SongListStrings.editTags) } icon: { Image(systemName: "tag") }
        }
    }
}
