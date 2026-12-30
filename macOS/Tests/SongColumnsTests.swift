import Foundation
@testable import MacAMP
import Persistence
import Testing
import ViewModels

@Suite("Song columns")
struct SongColumnsTests {
    private static let every = Set(SongColumn.allCases)

    private func total(_ columns: SongColumns) -> CGFloat {
        SongColumns.titleLeading + columns.titleWidth + SongColumns.gap
            + columns.shown.reduce(0) { $0 + columns.width(of: $1) + SongColumns.gap }
            + SongColumns.heartWidth + SongColumns.edge
    }

    @Test("the columns fill the list exactly", arguments: [480, 600, 640, 916, 1300, 2400] as [CGFloat])
    func fill(width: CGFloat) {
        for choice in [SongColumn.standard, Self.every, [], [.bpm], [.album, .genre]] {
            #expect(abs(total(SongColumns(width: width, choice: choice)) - width) < 0.001, "\(choice)")
        }
    }

    @Test("a narrow list first drops the marks and then the plays, never the names")
    func narrow() {
        var width: CGFloat = 1000
        var shown = SongColumns(width: width).shown
        #expect(shown == [.album, .extras, .plays, .time])
        for lost in [SongColumn.extras, .plays, .time] {
            while width > 300, SongColumns(width: width).shown == shown {
                width -= 1
            }
            let next = SongColumns(width: width)
            #expect(next.shown == shown.filter { $0 != lost })
            #expect(next.titleWidth + next.albumWidth >= SongColumns.namesFrom)
            shown = next.shown
        }
    }

    @Test("only chosen columns are shown, in their fixed places")
    func choice() {
        #expect(SongColumns(width: 1400, choice: Self.every).shown == SongColumn.allCases)
        #expect(SongColumns(width: 1400, choice: [.time, .bpm]).shown == [.bpm, .time])
        let bare = SongColumns(width: 1400, choice: [])
        #expect(bare.shown.isEmpty && bare.albumWidth == 0)
    }

    @Test("no width makes a column negative")
    func nothingNegative() {
        let columns = SongColumns(width: 0, choice: Self.every)

        #expect(columns.titleWidth >= 0 && columns.albumWidth >= 0)
    }
}

@Suite("Chosen song columns")
@MainActor
struct SongColumnSettingsTests {
    private static let key = "com.example.macamp.settings.songColumns"

    private static func store(_ name: String) throws -> UserDefaults {
        let suite = "com.example.macamp.tests.songColumns.\(name)"
        let store = try #require(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite)
        return store
    }

    @Test("a fresh install shows the standard columns")
    func fresh() throws {
        #expect(try AppSettings(defaults: Self.store("fresh")).songColumns == SongColumn.standard)
    }

    @Test("a choice outlives the app, an empty one too", arguments: [[.bpm, .year], []] as [Set<SongColumn>])
    func roundTrip(choice: Set<SongColumn>) throws {
        let store = try Self.store("roundTrip\(choice.count)")
        AppSettings(defaults: store).songColumns = choice
        #expect(AppSettings(defaults: store).songColumns == choice)
    }

    @Test("a column this version does not know is left out")
    func unknown() throws {
        let store = try Self.store("unknown")
        store.set(["bpm", "mood"], forKey: Self.key)
        #expect(AppSettings(defaults: store).songColumns == [.bpm])
        store.set(12, forKey: Self.key)
        #expect(AppSettings(defaults: store).songColumns == SongColumn.standard)
    }
}

@Suite("Songs copied as words")
struct SongCopyTests {
    @Test("artist and title, one song a line")
    func lines() {
        let songs = [
            TrackRecord(filePath: "/a.flac", title: "Causeway", artistName: "Vera Kordell"),
            TrackRecord(filePath: "/b.flac", title: "Low Tide"),
            TrackRecord(filePath: "/c.flac", title: "Vacancy", artistName: ""),
        ]
        #expect(SongCopy.text(songs) == "Vera Kordell – Causeway\nLow Tide\nVacancy")
        #expect(SongCopy.text([]).isEmpty)
    }
}

@Suite("Finding a genre")
struct GenreSearchTests {
    private let options: [GenreFilter] = [.all, .genre("Acid Jazz"), .genre("Jazz"), .genre("Música"), .untagged]

    @Test("nothing typed shows all of them")
    func empty() {
        #expect(GenreFilter.found("  ", in: options) == options)
    }

    @Test("those that begin with the word come first; case and accents do not matter")
    func finds() {
        #expect(GenreFilter.found("JAZZ", in: options) == [.genre("Jazz"), .genre("Acid Jazz")])
        #expect(GenreFilter.found("musica", in: options) == [.genre("Música")])
        #expect(GenreFilter.found("polka", in: options).isEmpty)
    }
}
