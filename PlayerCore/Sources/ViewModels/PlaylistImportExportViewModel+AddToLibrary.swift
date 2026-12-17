// PlaylistImportExportViewModel+AddToLibrary — finishing an import whose files are
// on disk but not in the library.
//
// Split out of `PlaylistImportExportViewModel.swift` for its SwiftLint file budget.
//
// A MacAMP playlist holds library tracks, not paths, so an import can only match
// entries against tracks the library already has. An entry naming a file that exists
// but was never scanned comes back with its real path
// (``UnresolvedPlaylistEntry/onDiskPath``). This adds those files, or the folders
// holding them as new library folders, through the same pipeline a drag-and-drop
// uses, then matches the playlist file again and rewrites the imported playlist in
// the file's order. The shell passes that pipeline in as a closure, which keeps the
// model free of the macOS folder coordinator.
import Foundation
import Persistence
import Services

// MARK: - Import context

/// The text an import parsed, kept so its entries can be matched again.
struct ImportSource {
    let contents: String
    let format: PlaylistFormat
    let basePath: String
}

/// The playlist an import created and the library tracks it holds, in order.
struct ImportContext {
    let source: ImportSource
    let playlistId: Int64
    let trackIds: [Int64]
}

// MARK: - LibraryAddition

/// How files from a playlist that exist on disk join the library.
public enum LibraryAddition: Sendable {
    /// Import just those files.
    case files
    /// Add each folder holding one of them as a library folder: everything in it
    /// is scanned, and it is watched for changes from then on.
    case folders
}

// MARK: - Adding unresolved files

public extension PlaylistImportExportViewModel {
    /// Unresolved entries naming an audio file that exists on disk but is not in
    /// the library, which ``addUnresolvedToLibrary(_:using:)`` can still add.
    var addableEntries: [UnresolvedPlaylistEntry] {
        unresolved.filter { entry in
            guard let path = entry.onDiskPath else { return false }
            return Self.isAudioFile(path) && !failedAdditionPaths.contains(path)
        }
    }

    /// The distinct files behind ``addableEntries`` (a playlist may list one file
    /// twice), in playlist order.
    var addableFiles: [URL] {
        Self.uniqued(addableEntries.compactMap(\.onDiskPath)).map { Self.fileURL($0, isDirectory: false) }
    }

    /// The distinct folders holding ``addableFiles``, in playlist order.
    var addableFolders: [URL] {
        let folders = addableEntries.compactMap { entry in
            entry.onDiskPath.map { ($0 as NSString).deletingLastPathComponent }
        }
        return Self.uniqued(folders).map { Self.fileURL($0, isDirectory: true) }
    }

    /// Unresolved entries whose file an earlier add scanned without it becoming a
    /// track (damaged, or in a format the scanner cannot read).
    var failedAdditions: [UnresolvedPlaylistEntry] {
        unresolved.filter { entry in entry.onDiskPath.map(failedAdditionPaths.contains) ?? false }
    }

    /// Adds the files behind ``addableEntries`` to the library, then matches the
    /// most recent import again and rewrites its playlist in the file's order, so
    /// each added track lands where the file lists it rather than at the end.
    ///
    /// - Parameters:
    ///   - addition: Whether to import the files alone or add their folders.
    ///   - importToLibrary: Runs a plan through the library's import pipeline and
    ///     returns once its scan has landed (macOS: the folder coordinator's drop
    ///     import).
    /// - Returns: The updated outcome, or nil when there was nothing to add.
    /// - Throws: ``PlaylistMembershipError/changed(id:)`` if the playlist changed
    ///   since the import; the files stay in the library either way.
    @discardableResult
    func addUnresolvedToLibrary(
        _ addition: LibraryAddition,
        using importToLibrary: @MainActor (DropImportPlan) async -> Void
    ) async throws -> ImportOutcome? {
        guard let context = importContext, !addableEntries.isEmpty else { return nil }
        let attempted = Set(addableEntries.compactMap(\.onDiskPath))
        let plan = switch addition {
        case .files: DropImportPlan(looseFiles: addableFiles)
        case .folders: DropImportPlan(roots: addableFolders)
        }
        isBusy = true
        defer { isBusy = false }
        await importToLibrary(plan)

        let importer = playlistIO
        let source = context.source
        let result = try await Task.detached {
            try importer.importPlaylist(contents: source.contents, format: source.format, basePath: source.basePath)
        }.value
        let trackIds = result.tracks.compactMap(\.id)
        try await repository.reorder(
            playlistId: context.playlistId,
            orderedTrackIds: trackIds,
            expectedTrackIds: context.trackIds
        )
        importContext = ImportContext(source: source, playlistId: context.playlistId, trackIds: trackIds)
        unresolved = result.unresolved
        failedAdditionPaths.formUnion(attempted.intersection(result.unresolved.compactMap(\.onDiskPath)))
        return ImportOutcome(
            playlistId: context.playlistId,
            resolvedCount: result.tracks.count,
            unresolved: result.unresolved
        )
    }
}

// MARK: - Helpers

private extension PlaylistImportExportViewModel {
    /// Whether the scanner imports a file with `path`'s extension.
    nonisolated static func isAudioFile(_ path: String) -> Bool {
        DropImporter.audioExtensions.contains((path as NSString).pathExtension.lowercased())
    }

    /// A file URL whose `path` is exactly `path`. Built from the bytes because
    /// `URL(fileURLWithPath:)` rewrites a path to NFD, while the scanner stores
    /// `url.path` as given and a library-folder scan stores the volume's own
    /// spelling: the real path, as in ``UnresolvedPlaylistEntry/onDiskPath``.
    nonisolated static func fileURL(_ path: String, isDirectory: Bool) -> URL {
        path.withCString { URL(fileURLWithFileSystemRepresentation: $0, isDirectory: isDirectory, relativeTo: nil) }
    }

    /// `paths` without repeats, first occurrence kept.
    nonisolated static func uniqued(_ paths: [String]) -> [String] {
        var seen = Set<String>()
        return paths.filter { seen.insert($0).inserted }
    }
}
