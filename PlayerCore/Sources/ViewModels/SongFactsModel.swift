import Foundation
import Observation
import Persistence

/// Plays, lyrics marks and tempo for the rows on screen, read in batches beside the rows.
///
/// Apart from the rows because every list — the library, a folder, a search — brings its
/// songs from a different query, while these belong to the song and the profile alone.
@MainActor
@Observable
public final class SongFactsModel {
    public private(set) var facts: [Int64: SongFacts] = [:]

    @ObservationIgnored private var repository: (any SongListReading)?
    @ObservationIgnored private var profileId: Int64 = 0

    public init() {}

    /// Points the model at a profile and forgets what it knew about another one.
    public func configure(repository: any SongListReading, profileId: Int64) {
        self.repository = repository
        guard profileId != self.profileId else { return }
        self.profileId = profileId
        facts = [:]
    }

    /// Reads the songs it does not know yet.
    public func load(_ trackIds: [Int64]) async {
        await read(trackIds.filter { facts[$0] == nil })
    }

    /// Reads the given songs again: one was just played, or its lyrics were found.
    public func refresh(_ trackIds: [Int64]) async {
        await read(trackIds)
    }

    private func read(_ trackIds: [Int64]) async {
        guard let repository, !trackIds.isEmpty else { return }
        let reader = profileId
        guard let found = try? await repository.songFacts(profileId: reader, trackIds: trackIds),
              reader == profileId
        else { return }
        let merged = facts.merging(found) { _, new in new }
        if merged != facts { facts = merged }
    }
}
