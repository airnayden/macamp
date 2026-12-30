// NewSongLookup — has the missing details of new songs looked up as they come in.
//
// It goes by the library itself and not by who put a song there: a folder, a drop, a
// download or the folder watcher all end in a newer "added" date. How far it has got is
// kept in the defaults, so a pass that is cut short by quitting goes on the next time.
//
// This file MUST NOT import AppKit or UIKit (PlayerCore portability invariant).
import Foundation
import GRDB
import Persistence

@MainActor
public final class NewSongLookup {
    static let key = "com.example.macamp.enrichment.lookedUpTo"

    private let service: EnrichmentService
    private let database: AppDatabase
    private let defaults: UserDefaults
    private let isOn: @MainActor () -> Bool
    private let isImporting: @MainActor () -> Bool
    private let pause: Duration
    private var watch: Task<Void, Never>?

    /// - Parameters:
    ///   - isOn: whether the listener wants new songs looked up.
    ///   - isImporting: whether more songs are on their way. A pass waits for the last one.
    ///   - pause: how long it waits between two looks at that.
    public init(
        service: EnrichmentService,
        database: AppDatabase,
        defaults: UserDefaults = .standard,
        pause: Duration = .seconds(2),
        isOn: @escaping @MainActor () -> Bool,
        isImporting: @escaping @MainActor () -> Bool
    ) {
        self.service = service
        self.database = database
        self.defaults = defaults
        self.pause = pause
        self.isOn = isOn
        self.isImporting = isImporting
    }

    /// The "added" date of the newest song that has been seen to. The songs that were there
    /// before the first look are nobody's new songs.
    private var lookedUpTo: Double {
        get { defaults.object(forKey: Self.key) as? Double ?? 0 }
        set { defaults.set(newValue, forKey: Self.key) }
    }

    public func start() {
        guard watch == nil else { return }
        if defaults.object(forKey: Self.key) == nil { lookedUpTo = Date().timeIntervalSince1970 }
        let newest = ValueObservation
            .tracking { try Double.fetchOne($0, sql: "SELECT MAX(dateAdded) FROM track") }
            .removeDuplicates()
            .values(in: database.writer, bufferingPolicy: .bufferingNewest(1))
        watch = Task { [weak self] in
            do {
                for try await moment in newest {
                    await self?.songsCame(upTo: moment ?? 0)
                }
            } catch {
                // The library cannot be read; the button in Settings says so soon enough.
            }
        }
    }

    public func stop() {
        watch?.cancel()
        watch = nil
    }

    private func songsCame(upTo moment: Double) async {
        guard moment > lookedUpTo else { return }
        repeat {
            try? await Task.sleep(for: pause)
        } while !Task.isCancelled && (isImporting() || service.isRunning)
        guard !Task.isCancelled else {
            return
        }
        let newest = await newestSong() ?? moment
        if isOn() {
            service.start(.newSongs(after: lookedUpTo))
            await service.finished()
            // Cut short by quitting, not by the listener's Stop.
            guard !Task.isCancelled else { return }
        }
        lookedUpTo = max(newest, lookedUpTo)
    }

    private func newestSong() async -> Double? {
        try? await database.writer.read { try Double.fetchOne($0, sql: "SELECT MAX(dateAdded) FROM track") }
    }
}
