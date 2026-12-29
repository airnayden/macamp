import CoreGraphics
import Foundation
@testable import MacAMP
import Persistence
import Testing

@Suite("Song columns")
struct SongColumnsTests {
    private func total(_ columns: SongColumns) -> CGFloat {
        let count: CGFloat = 3 + (columns.showsExtras ? 1 : 0) + (columns.showsPlays ? 1 : 0)
        return SongColumns.titleLeading + columns.titleWidth + columns.albumWidth + columns.extrasWidth
            + columns.playsWidth + columns.timeWidth + SongColumns.heartWidth + SongColumns.edge
            + SongColumns.gap * count
    }

    @Test("the columns fill the list exactly", arguments: [480, 600, 640, 916, 1300, 2400] as [CGFloat])
    func fill(width: CGFloat) {
        #expect(abs(total(SongColumns(width: width)) - width) < 0.001)
    }

    @Test("a narrow list first drops the marks and then the plays")
    func narrow() {
        let narrow = SongColumns(width: SongColumns.playsFrom - 1)
        #expect(!narrow.showsPlays && !narrow.showsExtras)
        #expect(narrow.titleWidth > narrow.albumWidth)
        #expect(narrow.albumWidth > 80)
        #expect(narrow.timeWidth > 0)
        let middle = SongColumns(width: SongColumns.playsFrom)
        #expect(middle.showsPlays && !middle.showsExtras)
        let wide = SongColumns(width: SongColumns.extrasFrom)
        #expect(wide.showsPlays && wide.showsExtras)
    }

    @Test("no width makes a column negative")
    func nothingNegative() {
        let columns = SongColumns(width: 0)

        #expect(columns.titleWidth >= 0 && columns.albumWidth >= 0)
    }
}

@Suite("Songs without an album")
struct RareAlbumsTests {
    private func songs(_ albums: [String?]) -> [TrackRecord] {
        albums.map { TrackRecord(filePath: "/a.flac", albumTitle: $0) }
    }

    @Test("a column of albums is only shaded where there is one")
    func rare() {
        #expect(!albumsAreRare(among: songs(["One", "Two", nil])))
        #expect(!albumsAreRare(among: songs(["One", nil])))
        #expect(albumsAreRare(among: songs(["One", nil, "", nil])))
        #expect(!albumsAreRare(among: songs([])))
    }
}

@Suite("Tape labels")
struct TapeLabelTests {
    @Test("a playlist keeps its tape, and neighbours look different")
    func stable() {
        #expect(TapeLabel.label(forPlaylist: 4) == TapeLabel.label(forPlaylist: 4))
        #expect(TapeLabel.label(forPlaylist: 4) != TapeLabel.label(forPlaylist: 5))
    }

    @Test("any id has a tape", arguments: [nil, 0, -1, Int64.min, Int64.max] as [Int64?])
    func total(id: Int64?) {
        #expect(TapeLabel.all.contains(TapeLabel.label(forPlaylist: id)))
    }
}

@Suite("Song marks")
@MainActor
struct SongMarksTests {
    @Test("a change made elsewhere reaches the list")
    func applies() {
        let marks = SongMarks()
        marks.apply([1, 2], isFavourite: true)
        marks.apply([2], isFavourite: false)

        #expect(marks.favourites == [1])
        #expect(marks.isFavourite(TrackRecord(id: 1, filePath: "/a.flac")))
        #expect(!marks.isFavourite(TrackRecord(id: 2, filePath: "/b.flac")))
        #expect(!marks.isFavourite(TrackRecord(filePath: "/unsaved.flac")))
    }
}

@Suite("Song covers")
@MainActor
struct SongCoverStoreTests {
    /// Counts reads and how many of them ran at the same time.
    @MainActor
    private final class Reader {
        private(set) var reads = 0
        private(set) var atOnce = 0
        private(set) var order: [Int] = []
        private var running = 0

        func read(_ number: Int = 0, _ image: CGImage?) async -> CGImage? {
            reads += 1
            running += 1
            atOnce = max(atOnce, running)
            order.append(number)
            try? await Task.sleep(for: .milliseconds(20))
            running -= 1
            return image
        }
    }

    private static func image() -> CGImage? {
        CGContext(
            data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )?.makeImage()
    }

    @Test("songs of one album share one read")
    func oneReadPerAlbum() async {
        let store = SongCoverStore()
        let reader = Reader()
        let image = Self.image()

        async let first = store.cover(for: .album(1), revision: 0) { await reader.read(0, image) }
        async let second = store.cover(for: .album(1), revision: 0) { await reader.read(0, image) }
        let found = await [first, second]

        #expect(found.allSatisfy { $0 != nil })
        #expect(reader.reads == 1)
        #expect(store.cached(.album(1)) != nil)
    }

    @Test("a missing cover is looked for again only after the library changed")
    func missingCover() async {
        let store = SongCoverStore()
        let reader = Reader()

        for revision in [0, 0, 1] {
            _ = await store.cover(for: .file("/a.flac"), revision: revision) { await reader.read(0, nil) }
        }

        #expect(reader.reads == 2)
    }

    @Test("a flick through the list opens a few files at a time, the newest rows first")
    func boundedReads() async {
        let store = SongCoverStore(maxReads: 2)
        let reader = Reader()
        let image = Self.image()

        let rows = (0 ..< 8).map { number in
            Task { @MainActor in
                _ = await store.cover(for: .album(Int64(number)), revision: 0) { await reader.read(number, image) }
            }
        }
        for row in rows {
            await row.value
        }

        #expect(reader.reads == 8)
        #expect(reader.atOnce == 2)
        // The first two start at once; of those left waiting the last to ask is next.
        #expect(reader.order[2] > reader.order[7])
    }

    @Test("the least used covers make room for new ones")
    func eviction() async {
        let store = SongCoverStore(limit: 4)
        let reader = Reader()
        let image = Self.image()

        for number in 0 ..< 4 {
            _ = await store.cover(for: .album(Int64(number)), revision: 0) { await reader.read(number, image) }
        }
        _ = await store.cover(for: .album(0), revision: 0) { await reader.read(0, image) }
        _ = await store.cover(for: .album(4), revision: 0) { await reader.read(4, image) }

        #expect(store.cached(.album(4)) != nil)
        #expect(store.cached(.album(0)) != nil)
        #expect(store.cached(.album(1)) == nil)
    }

    @Test("editing a song's tags drops the cover it had")
    func forget() async {
        let store = SongCoverStore()
        let reader = Reader()
        let track = TrackRecord(id: 1, filePath: "/a.flac", albumId: 7)
        let image = Self.image()
        _ = await store.cover(for: .init(track), revision: 0) { await reader.read(0, image) }

        store.forget([track])

        #expect(store.cached(.album(7)) == nil)
    }
}
