// FolderArtwork — cover art kept as an image FILE beside the music.
//
// Rippers and download stores commonly drop one `cover.jpg` / `folder.jpg` into the
// album's folder instead of (or as well as) embedding the picture in every track.
//
// Only well-known cover names count. "Any image in the folder" would let a booklet
// scan or an unrelated picture in a shared download folder stand in for the cover.
import Foundation

/// Finds a cover image file in the folders holding a set of media files.
enum FolderArtwork {
    /// Accepted file names without their extension, best first.
    static let baseNames = ["cover", "folder", "front", "album", "albumart"]
    /// Accepted extensions, best first.
    static let pathExtensions = ["jpg", "jpeg", "png", "webp"]

    /// The first readable cover beside `mediaURLs`, visiting each folder once in the
    /// order given. An image that does not decode is passed over.
    static func imageData(beside mediaURLs: [URL]) -> Data? {
        var visited = Set<URL>()
        for url in mediaURLs {
            let folder = url.deletingLastPathComponent()
            guard visited.insert(folder).inserted else { continue }
            for candidate in candidates(in: folder) {
                guard let data = try? Data(contentsOf: candidate),
                      ArtworkImageProcessing.pixelSize(of: data) != nil
                else { continue }
                return data
            }
        }
        return nil
    }

    /// The cover-named files in `folder`, best first.
    ///
    /// Matches against a directory listing rather than probing each spelling, so
    /// `Folder.JPG` is found on a case-sensitive volume too.
    private static func candidates(in folder: URL) -> [URL] {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return [] }
        return names
            .compactMap { name in rank(of: name).map { (name: name, rank: $0) } }
            .sorted { $0.rank < $1.rank }
            .map { folder.appendingPathComponent($0.name) }
    }

    private static func rank(of fileName: String) -> Int? {
        let name = fileName.lowercased() as NSString
        guard let base = baseNames.firstIndex(of: name.deletingPathExtension),
              let ext = pathExtensions.firstIndex(of: name.pathExtension)
        else { return nil }
        return base * pathExtensions.count + ext
    }
}
