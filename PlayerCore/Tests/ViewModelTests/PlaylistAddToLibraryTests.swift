import Foundation
import Persistence
import Services
import Testing
@testable import ViewModels

/// A playlist whose files are on disk but not yet in the library: the import offers
/// them, and adding them puts each track where the playlist file lists it.
///
/// The folder lives under the temporary directory, which is reached through the
/// `/var` → `/private/var` symlink, so the playlist spells every path differently
/// from the real path the library stores: the same gap a real playlist has.
@MainActor
struct PlaylistAddToLibraryTests {
    @Test func importOffersOnlyAudioFilesThatExistOnDisk() async throws {
        let folder = try MusicFolder()
        defer { folder.remove() }
        let database = try AppDatabase.makeEmpty()
        try folder.add(["In Library.flac"], toLibrary: database)
        try folder.create(["On Disk.flac", "Notes.txt"])
        let model = makeModel(database)
        let playlist = try folder.playlist([
            "In Library.flac", "On Disk.flac", "Notes.txt", "Gone.flac", "On Disk.flac",
        ])

        let outcome = try await model.importPlaylist(from: playlist)

        #expect(outcome.resolvedCount == 1)
        #expect(model.unresolved.map(\.lineNumber) == [3, 4, 5, 6])
        #expect(model.addableEntries.map(\.lineNumber) == [3, 6])
        #expect(model.addableFiles.map(\.path) == [folder.realPath("On Disk.flac")])
        #expect(model.addableFolders.map(\.path) == [folder.realPath("")])
        #expect(model.failedAdditions.isEmpty)
    }

    @Test func addingFilesPutsEachTrackWhereThePlaylistListsIt() async throws {
        let folder = try MusicFolder()
        defer { folder.remove() }
        let database = try AppDatabase.makeEmpty()
        try folder.add(["a.flac", "c.flac"], toLibrary: database)
        try folder.create(["b.flac", "d.flac"])
        let model = makeModel(database)
        let imported = try await model.importPlaylist(
            from: folder.playlist(["b.flac", "a.flac", "d.flac", "c.flac", "Gone.flac"])
        )
        var plans: [DropImportPlan] = []

        let outcome = try await model.addUnresolvedToLibrary(.files) { plan in
            plans.append(plan)
            scan(plan.looseFiles, into: database)
        }

        #expect(plans.map { $0.looseFiles.map(\.path) } == [[folder.realPath("b.flac"), folder.realPath("d.flac")]])
        let noRoots = plans.allSatisfy(\.roots.isEmpty)
        #expect(noRoots)
        #expect(outcome?.resolvedCount == 4)
        let order = try await filePaths(database, playlistId: imported.playlistId)
        let expected = ["b.flac", "a.flac", "d.flac", "c.flac"].map { folder.realPath($0) }
        #expect(order == expected)
        #expect(model.unresolved.map(\.rawPath) == ["Gone.flac"])
        #expect(model.addableEntries.isEmpty)
        #expect(model.isBusy == false)
    }

    @Test func addingFoldersAddsEachFolderOnce() async throws {
        let folder = try MusicFolder()
        defer { folder.remove() }
        let database = try AppDatabase.makeEmpty()
        try folder.create(["One/x.flac", "One/y.flac", "Two/z.flac"])
        let model = makeModel(database)
        let imported = try await model.importPlaylist(from: folder.playlist(["One/x.flac", "Two/z.flac", "One/y.flac"]))
        var plans: [DropImportPlan] = []

        try await model.addUnresolvedToLibrary(.folders) { plan in
            plans.append(plan)
            for root in plan.roots {
                let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
                scan(names.map { root.appendingPathComponent($0) }, into: database)
            }
        }

        #expect(plans.map { $0.roots.map(\.path) } == [[folder.realPath("One"), folder.realPath("Two")]])
        let noLooseFiles = plans.allSatisfy(\.looseFiles.isEmpty)
        #expect(noLooseFiles)
        let order = try await filePaths(database, playlistId: imported.playlistId)
        let expected = ["One/x.flac", "Two/z.flac", "One/y.flac"].map { folder.realPath($0) }
        #expect(order == expected)
        #expect(model.unresolved.isEmpty)
    }

    @Test func aFileTheScanCannotImportIsNotOfferedAgain() async throws {
        let folder = try MusicFolder()
        defer { folder.remove() }
        let database = try AppDatabase.makeEmpty()
        try folder.create(["Damaged.flac"])
        let model = makeModel(database)
        try await model.importPlaylist(from: folder.playlist(["Damaged.flac"]))

        let outcome = try await model.addUnresolvedToLibrary(.files) { _ in }

        #expect(outcome?.resolvedCount == 0)
        #expect(model.addableEntries.isEmpty)
        #expect(model.failedAdditions.map(\.rawPath) == ["Damaged.flac"])
        #expect(try await model.addUnresolvedToLibrary(.files) { _ in } == nil)
    }

    @Test func aPlaylistChangedSinceTheImportIsNotRewritten() async throws {
        let folder = try MusicFolder()
        defer { folder.remove() }
        let database = try AppDatabase.makeEmpty()
        let trackIds = try folder.add(["a.flac"], toLibrary: database)
        try folder.create(["b.flac"])
        let model = makeModel(database)
        let imported = try await model.importPlaylist(from: folder.playlist(["a.flac", "b.flac"]))
        let trackId = try #require(trackIds.first)
        try await PlaylistRepository(database).removeTrack(trackId: trackId, fromPlaylist: imported.playlistId)

        await #expect(throws: PlaylistMembershipError.changed(id: imported.playlistId)) {
            try await model.addUnresolvedToLibrary(.files) { plan in scan(plan.looseFiles, into: database) }
        }
        #expect(try await filePaths(database, playlistId: imported.playlistId).isEmpty)
        #expect(model.isBusy == false)
    }

    @Test func dismissingTheResultForgetsTheImport() async throws {
        let folder = try MusicFolder()
        defer { folder.remove() }
        let database = try AppDatabase.makeEmpty()
        try folder.create(["b.flac"])
        let model = makeModel(database)
        try await model.importPlaylist(from: folder.playlist(["b.flac"]))

        model.clearUnresolved()

        #expect(model.addableEntries.isEmpty)
        #expect(try await model.addUnresolvedToLibrary(.files) { _ in Issue.record("nothing to add") } == nil)
    }

    // MARK: - Helpers

    private func makeModel(_ database: AppDatabase) -> PlaylistImportExportViewModel {
        PlaylistImportExportViewModel(
            playlistIO: PlaylistFileIO(database),
            repository: PlaylistRepository(database)
        )
    }

    /// Stands in for the scanner: records each file under `url.path`, as it does.
    private func scan(_ files: [URL], into database: AppDatabase) {
        let repository = TrackRepository(database)
        for file in files {
            _ = try? repository.insert(makeTrackRecord(filePath: file.path, title: file.lastPathComponent))
        }
    }

    private func filePaths(_ database: AppDatabase, playlistId: Int64) async throws -> [String] {
        let page = try await PlaylistRepository(database)
            .playlistTracksPage(playlistId: playlistId, after: nil, limit: 100)
        return page.items.map(\.track.filePath)
    }
}

/// A scratch folder of empty "audio" files and a playlist that lists them.
private struct MusicFolder {
    /// Spelled through the temporary directory's symlink, as a playlist might be.
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("macamp-add-to-library-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func create(_ names: [String]) throws {
        for name in names {
            let file = url.appendingPathComponent(name)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            FileManager.default.createFile(atPath: file.path, contents: Data())
        }
    }

    /// Creates `names` and records them in the library under their real paths, the
    /// way a library-folder scan does. Returns the new track ids.
    @discardableResult
    func add(_ names: [String], toLibrary database: AppDatabase) throws -> [Int64] {
        try create(names)
        let repository = TrackRepository(database)
        return try names.compactMap { name in
            try repository.insert(makeTrackRecord(filePath: realPath(name), title: name)).id
        }
    }

    /// The real path (`realpath(3)`) of `name` inside the folder; "" for the folder.
    func realPath(_ name: String) -> String {
        let path = name.isEmpty ? url.path : url.appendingPathComponent(name).path
        guard let resolved = realpath(path, nil) else { return path }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    func playlist(_ entries: [String]) throws -> URL {
        let file = url.appendingPathComponent("Mix.m3u")
        try ("#EXTM3U\n" + entries.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
        return file
    }

    func remove() {
        try? FileManager.default.removeItem(at: url)
    }
}
