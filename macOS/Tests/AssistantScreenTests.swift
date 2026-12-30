import Foundation
@testable import MacAMP
import Metadata
import Persistence
import Services
import Testing
import ViewModels

/// What the assistant's screens decide before anything is drawn.
@Suite("Assistant screens")
struct AssistantScreenTests {
    private func song(_ artist: String?, genre: String? = nil) -> TrackRecord {
        TrackRecord(filePath: "/music/\(UUID().uuidString).mp3", title: "Song", artistName: artist, genre: genre)
    }

    @Test("the example names the artist of most of the played songs, the higher one of several")
    @MainActor
    func favouriteArtist() {
        #expect(AssistantChips.mostFrequentArtist(in: []) == nil)
        #expect(AssistantChips.mostFrequentArtist(in: [song(nil), song("")]) == nil)
        #expect(AssistantChips.mostFrequentArtist(in: ["One", "Two", "Two"].map { song($0) }) == "Two")
        #expect(AssistantChips.mostFrequentArtist(in: ["One", "Two", "Two", "One"].map { song($0) }) == "One")
    }

    @Test("the meter is drawn only when nearly every song has been measured")
    @MainActor
    func energyBars() {
        #expect(EnergyBars.bars([]).isEmpty)
        #expect(EnergyBars.bars([0.1, 0.2]).isEmpty)
        #expect(EnergyBars.bars([0.1, nil, 0.3, nil]).isEmpty)
        #expect(EnergyBars.bars([0.1, 0.2, 0.3, 0.4, nil]) == [0.1, 0.2, 0.3, 0.4])
        #expect(EnergyBars.bars([-1, 0.5, 7]) == [0, 0.5, 1])
    }

    @Test("a long list is drawn as averages of neighbours, and keeps its shape")
    @MainActor
    func manyEnergyBars() {
        let bars = EnergyBars.bars((0 ..< 130).map { Double($0) / 130 })
        #expect(bars.count == 40)
        #expect(bars == bars.sorted())
        #expect(EnergyBars.bars(Array(repeating: 0.5, count: 90)).allSatisfy { abs($0 - 0.5) < 0.0001 })
    }

    @Test("a change names every field it touches, with what the file has now")
    func tagChanges() {
        let patch = WritableMetadata(title: "New", genre: "Synthwave", year: 1986)
        let rows = TagChangeRow.changes(patch, of: song("Someone", genre: "Pop"))
        #expect(rows.map(\.value) == ["New", "Synthwave", "1986"])
        #expect(rows.map(\.old) == ["Song", "Pop", nil])
        #expect(TagChangeRow.changes(WritableMetadata(), of: nil).isEmpty)
    }

    @Test("one genre for all of them is said once, anything else song by song")
    @MainActor
    func sharedGenre() {
        func patch(_ change: WritableMetadata) -> TagPatch {
            TagPatch(trackId: 1, fileURL: URL(fileURLWithPath: "/music/a.mp3"), patch: change)
        }
        let rock = patch(WritableMetadata(genre: "Rock"))
        #expect(SuggestedTags.sharedGenre(of: [rock, rock]) == "Rock")
        #expect(SuggestedTags.sharedGenre(of: [rock, patch(WritableMetadata(genre: "Pop"))]) == nil)
        #expect(SuggestedTags.sharedGenre(of: [patch(WritableMetadata(genre: "Rock", year: 1980))]) == nil)
        #expect(SuggestedTags.sharedGenre(of: []) == nil)
    }

    @Test("findings are counted by kind, and a kind without any is missing")
    @MainActor
    func findingCounts() {
        let findings: [HygieneFinding] = [
            .duplicate(HygieneFixtures.duplicateGroup(playlistId: 7)),
            .metadataGap(HygieneFixtures.gap(1, artist: nil)),
            .metadataGap(HygieneFixtures.gap(2, artist: nil)),
        ]
        #expect(HygieneDetailModel.SectionKind.counts(of: findings) == [.duplicates: 1, .gaps: 2])
        #expect(HygieneDetailModel.SectionKind.counts(of: []).isEmpty)
    }

    @Test("a reading that was stopped leaves alone what the one after it found")
    @MainActor
    func stoppedReading() async {
        let feed = AssistantFeedModel()
        let slow = StoppableHygieneService()
        let stopped = Task {
            await feed.load(profileId: HygieneFixtures.profileId, generated: nil, hygiene: slow)
        }
        await slow.hasStarted()

        let found = StubHygieneService(findings: [.genreCluster(HygieneFixtures.genreCluster())])
        await feed.load(profileId: HygieneFixtures.profileId, generated: nil, hygiene: found)
        #expect(feed.hygieneFindingCount == 1)

        stopped.cancel()
        _ = await stopped.value
        #expect(feed.hygieneFindingCount == 1)
        #expect(feed.hygieneKinds == [.genres: 1])
        #expect(!feed.isLoading)
    }
}

/// Finds nothing until it is stopped, and then fails, as a database read does.
private struct StoppableHygieneService: LibraryHygieneProviding {
    private let started = AsyncStream<Void>.makeStream()

    func hasStarted() async {
        for await _ in started.stream {
            return
        }
    }

    func duplicateGroups(profileId _: Int64, limit _: Int) async throws -> [DuplicateGroup] {
        []
    }

    func genreClusters(profileId _: Int64, limit _: Int) async throws -> [GenreCluster] {
        []
    }

    func metadataGaps(profileId _: Int64, limit _: Int) async throws -> [MetadataGap] {
        []
    }

    func findings(profileId _: Int64, limit _: Int) async throws -> [HygieneFinding] {
        started.continuation.yield()
        try await Task.sleep(for: .seconds(60))
        return []
    }
}
