// SongDrag — a song or an album on its way to a playlist, the favourites or the queue.
//
// Songs carry a type of their own rather than their file. The window takes dropped files
// as "add these to the library", and a song that is already in the library must not land
// there by letting go of it a little early.
import CoreTransferable
import Foundation
import Persistence
import Services
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Declared in the app's `Info.plist`.
    static let macAMPSong = UTType(exportedAs: "com.example.macamp.song")
}

struct SongDrag: Codable, Transferable {
    var trackId: Int64?
    /// A whole album. Its songs are looked up where it is let go.
    var albumId: Int64?

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .macAMPSong)
    }

    /// One song of a drag. The list itself gathers the providers of every selected row,
    /// so dragging one of five selected songs brings all five.
    static func provider(for track: TrackRecord) -> NSItemProvider? {
        track.id.map { SongDrag(trackId: $0).provider }
    }

    var provider: NSItemProvider {
        let provider = NSItemProvider()
        provider.register(self)
        return provider
    }
}

/// Where songs may be dropped in the sidebar.
enum SongDropTarget: Equatable {
    case playlist(PlaylistRecord)
    case favourites
    case queue
}

@MainActor
extension AppEnvironment {
    /// Puts dropped songs where they were let go. `false` when there was nothing to do.
    func receive(_ songs: [SongDrag], on target: SongDropTarget) -> Bool {
        guard songs.contains(where: { $0.trackId != nil || $0.albumId != nil }) else { return false }
        Task {
            let ids = await trackIds(of: songs)
            guard !ids.isEmpty else { return }
            let actions = TrackRowActions(environment: self)
            switch target {
            case let .playlist(playlist): actions.addTracks(ids, toPlaylist: playlist)
            case .favourites: actions.addFavourites(ids)
            case .queue: await actions.enqueue(ids: ids)
            }
        }
        return true
    }

    /// Every song once, in the order they were picked up.
    private func trackIds(of drags: [SongDrag]) async -> [Int64] {
        var seen: Set<Int64> = []
        var ids: [Int64] = []
        for drag in drags {
            var found = [drag.trackId].compactMap(\.self)
            if let album = drag.albumId {
                found += await AlbumActions(environment: self).songs(of: album).compactMap(\.id)
            }
            ids += found.filter { seen.insert($0).inserted }
        }
        return ids
    }
}
