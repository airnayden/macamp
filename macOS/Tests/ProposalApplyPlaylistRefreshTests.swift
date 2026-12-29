// ProposalApplyPlaylistRefreshTests — a proposal of the assistant shows up in the playlist
// that is open.
//
// Applying a proposal used to read only the LIST of playlists again, so an open playlist kept
// its old order until the listener left it and came back. Now every change to a playlist
// raises `PlaylistViewModel.revision`, and an open playlist reads itself again when that
// happens. Each page has a model of its own, so another playlist's songs cannot land in it.
//
// A real repository rather than `PlayerCoreTestSupport`'s fake: `macampMacTests` does not
// expose that product.
import Foundation
import GRDB
@testable import MacAMP
import Persistence
import Services
import Testing
import ViewModels

@Suite("Proposal apply playlist refresh")
@MainActor
struct ProposalApplyPlaylistRefreshTests {
    @Test("a change made elsewhere raises the revision an open playlist watches")
    func aChangeRaisesTheRevision() throws {
        let fixture = try ProposalRefreshFixture()
        let playlists = PlaylistViewModel(
            repository: fixture.repository,
            activeProfileId: ProfileRecord.guestID
        )
        let before = playlists.revision

        playlists.noteChange()

        #expect(playlists.revision > before)
    }

    @Test("the sheet says that something changed, and the page listens")
    func theSheetAndThePageAreConnected() throws {
        #expect(try Source.text("macOS/Sources/Assistant/ProposalPreviewSheet.swift")
            .contains("environment.playlists.noteChange()"))
        #expect(try Source.text("macOS/Sources/Playlists/PlaylistPage.swift")
            .contains("playlists: environment.playlists.revision"))
    }

    @Test("reading again brings the open playlist's new order")
    func readingAgainBringsTheNewOrder() async throws {
        let fixture = try ProposalRefreshFixture()
        let page = try fixture.page(of: fixture.openPlaylistId)
        await page.load()
        #expect(page.entries.map(\.trackId) == [1, 2])

        try fixture.reorder(playlistId: fixture.openPlaylistId, to: [2, 1])
        await page.load()

        #expect(page.entries.map(\.trackId) == [2, 1])
    }

    @Test("another playlist's change leaves the open one's songs alone")
    func anotherPlaylistsChangeLeavesTheOpenOneAlone() async throws {
        let fixture = try ProposalRefreshFixture()
        let page = try fixture.page(of: fixture.openPlaylistId)
        await page.load()

        try fixture.reorder(playlistId: fixture.otherPlaylistId, to: [4, 3])
        await page.load()

        #expect(page.entries.map(\.trackId) == [1, 2])
    }
}

// MARK: - Library fixture

/// Two Guest playlists over four tracks: "Open" holds tracks 1–2, "Other" holds 3–4.
///
/// Distinct memberships are what makes a mix-up observable: it would put `[3, 4]` where
/// `[1, 2]` belongs.
private struct ProposalRefreshFixture {
    let database: AppDatabase
    let repository: PlaylistRepository
    let openPlaylistId: Int64
    let otherPlaylistId: Int64

    init() throws {
        database = try AppDatabase(DatabaseQueue())
        try database.writer.write { db in
            for index in 1 ... 4 {
                var track = TrackRecord(
                    filePath: "/fixtures/track-\(index).mp3",
                    title: "Fixture \(index)",
                    sortTitle: "fixture \(index)",
                    artistName: "Fixture Artist",
                    duration: 100,
                    availability: .present
                )
                try track.insert(db)
            }
        }
        repository = PlaylistRepository(database)
        openPlaylistId = try Self.playlist(named: "Open", holding: [1, 2], in: repository)
        otherPlaylistId = try Self.playlist(named: "Other", holding: [3, 4], in: repository)
    }

    @MainActor
    func page(of playlistId: Int64) throws -> PlaylistTapeModel {
        let playlist = try database.writer.read { try PlaylistRecord.fetchOne($0, key: playlistId) }
        return try PlaylistTapeModel(
            playlist: #require(playlist),
            playlists: repository,
            tracks: TrackRepository(database)
        )
    }

    /// Stands in for what an applied `.organize` writes: one transactional rewrite.
    func reorder(playlistId: Int64, to orderedTrackIds: [Int64]) throws {
        try repository.reorder(playlistId: playlistId, orderedTrackIds: orderedTrackIds)
    }

    private static func playlist(
        named name: String,
        holding trackIds: [Int64],
        in repository: PlaylistRepository
    ) throws -> Int64 {
        let created = try repository.create(named: name, profileId: ProfileRecord.guestID)
        let playlistId = try #require(created.id)
        try repository.reorder(playlistId: playlistId, orderedTrackIds: trackIds)
        return playlistId
    }
}
