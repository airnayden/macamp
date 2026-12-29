// DeckModel — which tape is in the cassette deck.
//
// A playlist or an album that is playing is a tape with two sides, in the order the songs
// really play. Anything else (one song out of the library, a song from the queue) has no
// sides, so the deck shows that song on the label instead of making a tape up.
import DesignSystem
import Foundation
import Observation
import Persistence
import Services
import ViewModels

@MainActor
@Observable
final class DeckModel {
    struct Content: Equatable {
        /// Stays the same while the same tape plays on, whatever song it has got to.
        let tapeID: String
        let title: String
        let detail: String
        /// `nil` for the colours of the cover.
        let label: TapeLabel?
        /// `nil` when what is playing is not a tape.
        let tape: Tape?
        let songs: [TrackRef]
        /// Which of them is playing.
        let song: Int

        var side: Tape.Side {
            tape?.side(ofSong: song) ?? .front
        }

        /// How far the whole song or side has got.
        func played(elapsed: Double, duration: Double) -> Double {
            if let tape { return tape.position(song: song, elapsed: elapsed)?.share ?? 0 }
            return duration > 0 ? min(1, max(0, elapsed / duration)) : 0
        }
    }

    /// What the deck depends on, all of it cheap to compare.
    struct Key: Equatable {
        let song: UUID?
        let source: PlaybackSource?
        let shuffle: Bool
        let count: Int
        /// The playlist may be renamed, or put on another cassette.
        let playlists: Int
    }

    private(set) var content: Content?

    static func key(_ environment: AppEnvironment) -> Key {
        Key(
            song: environment.player.currentTrack?.id,
            source: environment.currentSource,
            shuffle: environment.player.shuffle,
            count: environment.queue.entries.count,
            playlists: environment.playlists.revision
        )
    }

    func refresh(_ environment: AppEnvironment) async {
        guard let track = environment.player.currentTrack else {
            content = nil
            return
        }
        let list = await Self.list(environment)
        guard !Task.isCancelled else { return }
        content = Self.content(track: track, list: list, order: { environment.queue.playOrder() })
    }

    /// The playlist or album the songs come from.
    struct List: Equatable {
        let tapeID: String
        let title: String
        let label: TapeLabel?
        /// See ``Tape/init(lengths:side:)``.
        var side: Double?
    }

    static func content(track: TrackRef, list: List?, order: () -> [TrackRef]) -> Content {
        let song = track.title ?? track.url.deletingPathExtension().lastPathComponent
        if let list {
            let songs = order()
            if let index = songs.firstIndex(where: { $0.id == track.id }) {
                return Content(
                    tapeID: list.tapeID,
                    title: list.title,
                    detail: song,
                    label: list.label,
                    tape: Tape(lengths: songs.map(\.duration), side: list.side),
                    songs: songs,
                    song: index
                )
            }
        }
        return Content(
            tapeID: "song.\(track.id)",
            title: song,
            detail: track.artist ?? "",
            label: nil,
            tape: nil,
            songs: [track],
            song: 0
        )
    }

    static func tapeID(ofPlaylist id: Int64) -> String {
        "playlist.\(id)"
    }

    private static func list(_ environment: AppEnvironment) async -> List? {
        switch environment.currentSource {
        case let .playlist(id):
            // Read, not taken from the loaded playlists: those are a moment behind a change.
            let playlist = try? await environment.database.writer.read { try PlaylistRecord.fetchOne($0, key: id) }
            return playlist.map {
                List(
                    tapeID: Self.tapeID(ofPlaylist: id),
                    title: $0.name,
                    label: .label(forPlaylist: id),
                    side: PlaylistTapeModel.sideLength(minutes: $0.tapeMinutes)
                )
            }
        case let .albumDetail(id):
            let title = try? await environment.database.writer.read { try AlbumRecord.fetchOne($0, key: id)?.title }
            guard let title, !title.isEmpty else { return nil }
            return List(tapeID: "album.\(id)", title: title, label: nil)
        default:
            return nil
        }
    }
}
