import CoreGraphics
import Persistence

extension AppEnvironment {
    /// The cover in a song row of the Mac app.
    func songCover(for track: TrackRecord, online: Bool) async -> CGImage? {
        await songCover(
            for: track,
            maxPixel: Int(SongColumns.coverSize) * 2,
            revision: libraryFolders.revision,
            online: online
        )
    }
}
