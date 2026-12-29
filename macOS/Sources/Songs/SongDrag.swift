// SongDrag — a song on its way from a list to a playlist, the favourites or the queue.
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
    let trackId: Int64

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .macAMPSong)
    }

    /// One song of a drag. The list itself gathers the providers of every selected row,
    /// so dragging one of five selected songs brings all five.
    static func provider(for track: TrackRecord) -> NSItemProvider? {
        guard let id = track.id else { return nil }
        let provider = NSItemProvider()
        provider.register(SongDrag(trackId: id))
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
        var seen: Set<Int64> = []
        let ids = songs.map(\.trackId).filter { seen.insert($0).inserted }
        guard !ids.isEmpty else { return false }
        let actions = TrackRowActions(environment: self)
        switch target {
        case let .playlist(playlist):
            actions.addTracks(ids, toPlaylist: playlist)
        case .favourites:
            actions.addFavourites(ids)
        case .queue:
            Task { await actions.enqueue(ids: ids) }
        }
        return true
    }
}
