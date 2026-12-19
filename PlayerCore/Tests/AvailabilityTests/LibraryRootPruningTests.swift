import Foundation
import GRDB
@testable import Persistence
import Testing

/// Removing a library folder removes its tracks, and the orphan sweep clears
/// missing tracks that no folder covers. Without this, a removed folder's tracks
/// fell outside every root and showed up in every profile's All Tracks as
/// "loose" files with a warning badge.
struct LibraryRootPruningTests {
    private let guest = ProfileRecord.guestID

    private func makeTrack(_ path: String, _ availability: Availability = .present) -> TrackRecord {
        TrackRecord(filePath: path, title: "Song", availability: availability)
    }

    private func paths(_ database: AppDatabase) throws -> Set<String> {
        try database.writer.read { db in
            try Set(String.fetchAll(db, sql: "SELECT filePath FROM track"))
        }
    }

    @Test("Removing a folder removes the tracks inside it, and only those")
    func removedFolderTakesItsTracks() throws {
        let database = try AppDatabase.makeEmpty()
        let tracks = TrackRepository(database)
        try LibraryRootRepository(database).addRoot(profileId: guest, path: "/Music/Kept")
        try tracks.insert(makeTrack("/Music/Removed/a.mp3"))
        try tracks.insert(makeTrack("/Music/Removed/sub/b.flac", .missing))
        try tracks.insert(makeTrack("/Music/Kept/c.mp3"))
        try tracks.insert(makeTrack("/Music/Removed Videos/d.mp3"))

        let removed = try AvailabilityReconciler(database).removeTracks(underRemovedRoot: "/Music/Removed/")

        #expect(removed == 2)
        #expect(try paths(database) == ["/Music/Kept/c.mp3", "/Music/Removed Videos/d.mp3"])
    }

    @Test("A folder another profile still has keeps its tracks")
    func folderSharedWithAnotherProfileIsKept() throws {
        let database = try AppDatabase.makeEmpty()
        let alex = try #require(ProfileRepository(database).create(ProfileRecord(name: "Alex")).id)
        try LibraryRootRepository(database).addRoot(profileId: alex, path: "/Music/Shared")
        try TrackRepository(database).insert(makeTrack("/Music/Shared/a.mp3"))

        // Guest removed its copy of /Music/Shared; Alex's row is still there.
        let removed = try AvailabilityReconciler(database).removeTracks(underRemovedRoot: "/Music/Shared")

        #expect(removed == 0)
        #expect(try paths(database) == ["/Music/Shared/a.mp3"])
    }

    @Test("Removing a subfolder of a configured folder keeps its tracks")
    func enclosingFolderStillCoversTracks() throws {
        let database = try AppDatabase.makeEmpty()
        try LibraryRootRepository(database).addRoot(profileId: guest, path: "/Music")
        try TrackRepository(database).insert(makeTrack("/Music/Rock/a.mp3"))

        let removed = try AvailabilityReconciler(database).removeTracks(underRemovedRoot: "/Music/Rock")

        #expect(removed == 0)
    }

    @Test("The sweep removes missing tracks outside every folder, and nothing else")
    func sweepRemovesOnlyOrphanedMissingTracks() throws {
        let database = try AppDatabase.makeEmpty()
        let tracks = TrackRepository(database)
        try LibraryRootRepository(database).addRoot(profileId: guest, path: "/Music/Library")
        try tracks.insert(makeTrack("/Old/Folder/gone.mp3", .missing)) // leftover of a removed folder
        try tracks.insert(makeTrack("/Old/Folder/drive.mp3", .externalOffline)) // unplugged drive
        try tracks.insert(makeTrack("/Downloads/loose.mp3")) // loose import, still on disk
        try tracks.insert(makeTrack("/Music/Library/moved.mp3", .missing)) // inside a folder: keep the badge

        let removed = try AvailabilityReconciler(database).pruneOrphanedMissingTracks()

        #expect(removed == 1)
        #expect(try paths(database) == [
            "/Old/Folder/drive.mp3", "/Downloads/loose.mp3", "/Music/Library/moved.mp3",
        ])
    }

    @Test("With no folders configured the sweep still clears missing tracks, and nothing else")
    func sweepRunsWithoutAnyFolder() throws {
        let database = try AppDatabase.makeEmpty()
        let tracks = TrackRepository(database)
        try tracks.insert(makeTrack("/Old/Folder/gone.mp3", .missing))
        try tracks.insert(makeTrack("/Volumes/Drive/offline.mp3", .externalOffline))
        try tracks.insert(makeTrack("/Downloads/loose.mp3"))

        let removed = try AvailabilityReconciler(database).pruneOrphanedMissingTracks()

        #expect(removed == 1)
        #expect(try paths(database) == ["/Volumes/Drive/offline.mp3", "/Downloads/loose.mp3"])
    }

    @Test("Removing the last folder removes its tracks too")
    func removingLastFolderTakesItsTracks() throws {
        let database = try AppDatabase.makeEmpty()
        let tracks = TrackRepository(database)
        try tracks.insert(makeTrack("/Music/Last/a.mp3"))
        try tracks.insert(makeTrack("/Music/Last/sub/b.flac", .missing))
        try tracks.insert(makeTrack("/Downloads/loose.mp3"))

        let removed = try AvailabilityReconciler(database).removeTracks(underRemovedRoot: "/Music/Last")

        #expect(removed == 2)
        #expect(try paths(database) == ["/Downloads/loose.mp3"])
    }

    @Test("Deleting a profile removes its folders' tracks, except those another profile's folder covers")
    func deletingProfileRemovesItsFoldersTracks() throws {
        let database = try AppDatabase.makeEmpty()
        let tracks = TrackRepository(database)
        let roots = LibraryRootRepository(database)
        let departing = try #require(try ProfileRepository(database).create(ProfileRecord(name: "Departing")).id)
        try roots.addRoot(profileId: departing, path: "/Music/Departing")
        try roots.addRoot(profileId: departing, path: "/Music/Shared")
        try roots.addRoot(profileId: guest, path: "/Music/Shared")
        try tracks.insert(makeTrack("/Music/Departing/a.mp3"))
        try tracks.insert(makeTrack("/Music/Shared/b.mp3"))
        try tracks.insert(makeTrack("/Downloads/loose.mp3"))

        try ProfileRepository(database).delete(id: departing)

        #expect(try paths(database) == ["/Music/Shared/b.mp3", "/Downloads/loose.mp3"])
        #expect(try roots.rootsForProfile(guest).map(\.path) == ["/Music/Shared"])
    }

    @Test("Folder paths with LIKE wildcards only match themselves")
    func wildcardCharactersAreEscaped() throws {
        let database = try AppDatabase.makeEmpty()
        let tracks = TrackRepository(database)
        try LibraryRootRepository(database).addRoot(profileId: guest, path: "/Music/100%_Hits")
        try tracks.insert(makeTrack("/Music/100%_Hits/a.mp3", .missing))
        try tracks.insert(makeTrack("/Music/100XYHits/b.mp3", .missing))

        let removed = try AvailabilityReconciler(database).pruneOrphanedMissingTracks()

        #expect(removed == 1)
        #expect(try paths(database) == ["/Music/100%_Hits/a.mp3"])
    }
}
