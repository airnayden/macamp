// SongCoverStore — the small covers in the song lists, kept in memory.
//
// A cover is read out of the music file itself, which takes a few milliseconds of disk
// and decoding. That is nothing for a screen of albums and far too much for a list that
// is being thrown past at a hundred rows a second, so three things stand between the
// two: a row only asks once it has stayed on screen for a moment, songs of one album
// share one cover, and no more than a few files are read at the same time.
import CoreGraphics
import Foundation
import Persistence

@MainActor
final class SongCoverStore {
    enum Key: Hashable {
        case album(Int64)
        case file(String)

        init(_ track: TrackRecord) {
            self = track.albumId.map(Key.album) ?? .file(track.filePath)
        }
    }

    private struct Entry {
        let image: CGImage?
        /// The library's revision when it was read. A song with no cover is looked at
        /// again after the library changed; a cover that was found stays.
        let revision: Int
        var lastUse: Int
    }

    private let limit: Int
    private let maxReads: Int
    private var entries: [Key: Entry] = [:]
    private var reads: [Key: Task<CGImage?, Never>] = [:]
    private var clock = 0
    private var running = 0
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(limit: Int = 600, maxReads: Int = 3) {
        self.limit = limit
        self.maxReads = maxReads
    }

    /// The cover, if it has been read already.
    func cached(_ key: Key) -> CGImage? {
        entries[key]?.image
    }

    /// Reads a cover, once, however many rows ask for it at the same moment.
    func cover(
        for key: Key,
        revision: Int,
        read: @escaping @MainActor () async -> CGImage?
    ) async -> CGImage? {
        if let known = entries[key], known.image != nil || known.revision == revision {
            entries[key]?.lastUse = tick()
            return known.image
        }
        if let current = reads[key] { return await current.value }
        let task = Task { () -> CGImage? in
            await enter()
            let image = await read()
            leave()
            return image
        }
        reads[key] = task
        let image = await task.value
        reads[key] = nil
        entries[key] = Entry(image: image, revision: revision, lastUse: tick())
        trim()
        return image
    }

    /// Forgets the covers of songs whose files were just edited.
    func forget(_ tracks: [TrackRecord]) {
        for track in tracks {
            entries[Key(track)] = nil
        }
    }

    private func tick() -> Int {
        clock += 1
        return clock
    }

    private func trim() {
        guard entries.count > limit else { return }
        let oldest = entries.sorted { $0.value.lastUse < $1.value.lastUse }.prefix(entries.count - limit * 3 / 4)
        for (key, _) in oldest {
            entries[key] = nil
        }
    }

    private func enter() async {
        if running < maxReads {
            running += 1
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    /// Hands the free place to whoever asked last: those rows are the ones on screen.
    private func leave() {
        if let next = waiting.popLast() {
            next.resume()
        } else {
            running -= 1
        }
    }
}
