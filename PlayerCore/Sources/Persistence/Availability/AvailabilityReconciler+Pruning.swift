import Foundation
import GRDB

// Removing a library folder used to only mark its tracks missing, so they stayed
// in All Tracks with a warning badge until each was deleted by hand. Removing a
// folder now removes its tracks from the library, and a sweep clears the tracks
// such removals left behind before.
//
// Tracks are library-wide while folders belong to a profile, so a track is only
// ever removed when NO profile still has a folder that contains it. Deleting a
// track row cascades to its play history and playlist entries, exactly like
// "Delete from Library" in the track list.

public extension AvailabilityReconciling {
    /// Default for conformers that predate pruning: fall back to marking the
    /// root's tracks missing, the previous behaviour.
    @discardableResult
    func removeTracks(underRemovedRoot rootPath: String) throws -> Int {
        try markMissing(rootPath: rootPath)
    }

    /// Default for conformers that predate pruning: nothing to sweep.
    @discardableResult
    func pruneOrphanedMissingTracks() throws -> Int {
        0
    }
}

public extension AvailabilityReconciler {
    /// Deletes the tracks under `rootPath`, a library folder the user just
    /// removed, except those still covered by a configured folder in any profile
    /// (another profile's copy of the folder, or an enclosing folder).
    ///
    /// Call it after the folder's own `libraryRoot` row is gone.
    /// - Returns: The number of tracks removed from the library.
    @discardableResult
    func removeTracks(underRemovedRoot rootPath: String) throws -> Int {
        try dbWriter.write { db in
            try Self.deleteTracks(db, underRemovedRoot: rootPath)
        }
    }

    /// Deletes tracks that are missing from disk and sit outside every
    /// configured library folder in every profile: the leftovers of folders
    /// removed before ``removeTracks(underRemovedRoot:)`` existed, or of loose
    /// files (drops, downloads) that were later deleted.
    ///
    /// This runs with no folders configured too. That is the case where the
    /// leftovers show most: with no folders every track counts as a loose file,
    /// so every one of them is listed in All Tracks. Only `missing` rows are
    /// deleted, and the reconcile pass that runs first has just checked each of
    /// them on disk, so a file that is still there is never swept.
    ///
    /// Tracks on an unplugged drive are `externalOffline`, not `missing`, so they
    /// are never swept.
    /// - Returns: The number of tracks removed from the library.
    @discardableResult
    func pruneOrphanedMissingTracks() throws -> Int {
        try dbWriter.write { db in
            try db.execute(
                sql: """
                DELETE FROM \(TrackRecord.databaseTableName)
                WHERE availability = ?
                AND \(Self.notUnderAnyRootSQL)
                """,
                arguments: [Availability.missing]
            )
            return db.changesCount
        }
    }
}

extension AvailabilityReconciler {
    /// Deletes the tracks under `rootPath` that no remaining `libraryRoot` row
    /// covers, inside the caller's transaction. Shared by folder removal and
    /// profile deletion, so both agree on which tracks leave with a folder.
    /// - Returns: The number of tracks deleted.
    @discardableResult
    static func deleteTracks(_ db: Database, underRemovedRoot rootPath: String) throws -> Int {
        try db.execute(
            sql: """
            DELETE FROM \(TrackRecord.databaseTableName)
            WHERE filePath LIKE ? ESCAPE '\\'
            AND \(notUnderAnyRootSQL)
            """,
            arguments: [TrackRepository.likePrefixPattern(forRoot: rootPath)]
        )
        return db.changesCount
    }

    /// `track.filePath` is not inside any `libraryRoot.path`. The root is turned
    /// into a LIKE prefix the same way ``TrackRepository/likePrefixPattern(forRoot:)``
    /// does it in Swift: trailing slashes dropped, `\`, `%` and `_` escaped, then
    /// `/%` appended, so `/Music` never matches `/Music Videos`.
    private static let notUnderAnyRootSQL = #"""
    NOT EXISTS (
        SELECT 1 FROM libraryRoot AS root
        WHERE track.filePath LIKE
            replace(replace(replace(rtrim(root.path, '/'), '\', '\\'), '%', '\%'), '_', '\_') || '/%'
            ESCAPE '\'
    )
    """#
}
