import Foundation
import Persistence
import Testing
@testable import ViewModels

@MainActor
@Suite("SongListViewModelTests")
struct SongListViewModelTests {
    private let database: AppDatabase
    private let repository: TrackRepository

    init() throws {
        database = try AppDatabase.makeEmpty()
        repository = TrackRepository(database)
    }

    private func seed(_ count: Int, from start: Int = 0) throws {
        for index in start ..< start + count {
            let title = String(format: "Song %03d", index)
            try repository.insert(TrackRecord(
                filePath: "/Music/\(index).flac", title: title, sortTitle: title.lowercased(), duration: 60
            ))
        }
    }

    private func model(pageSize: Int = 10) -> SongListViewModel {
        SongListViewModel(repository: repository, profileId: ProfileRecord.guestID, pageSize: pageSize)
    }

    @Test("pages grow the list and stop at its end")
    func paging() async throws {
        try seed(25)
        let list = model()
        try await list.load()
        #expect(list.tracks.count == 10)
        #expect(list.totals == SongTotals(count: 25, seconds: 1500))
        try await list.loadMore()
        try await list.loadMore()
        try await list.loadMore()
        #expect(list.tracks.count == 25)
        #expect(!list.hasMore)
    }

    @Test("a refresh keeps the depth the listener has scrolled to")
    func refreshKeepsDepth() async throws {
        try seed(40)
        let list = model()
        try await list.load()
        try await list.loadMore()
        try await list.loadMore()
        try seed(1, from: 900)
        try await list.load()
        #expect(list.tracks.count == 30)
        #expect(list.totals?.count == 41)
        try await list.loadMore()
        #expect(Set(list.tracks.compactMap(\.id)).count == 40)
    }

    @Test("the first load can fill a tall window")
    func minimum() async throws {
        try seed(40)
        let list = model()
        try await list.load(minimum: 35)
        #expect(list.tracks.count == 35)
        #expect(list.hasMore)
    }

    @Test("playing all takes the songs that are not loaded yet")
    func everySong() async throws {
        try seed(40)
        let list = model()
        try await list.load()
        #expect(try await list.everySong().count == 40)
        #expect(list.tracks.count == 10)
    }

    @Test("facts are remembered, refreshed on demand, and dropped with the profile")
    func facts() async throws {
        try seed(2)
        let ids = try await repository.songs(profileId: 1, genre: nil, order: .title, limit: 5).songs.compactMap(\.id)
        let first = try #require(ids.first)
        let model = SongFactsModel()
        model.configure(repository: repository, profileId: ProfileRecord.guestID)
        await model.load(ids)
        #expect(model.facts[first] == SongFacts())

        try await repository.incrementPlayCount(profileId: ProfileRecord.guestID, trackId: first)
        await model.load(ids)
        #expect(model.facts[first]?.plays == 0)
        await model.refresh([first])
        #expect(model.facts[first]?.plays == 1)

        model.configure(repository: repository, profileId: 2)
        #expect(model.facts.isEmpty)
    }
}
