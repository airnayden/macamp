@testable import MacAMP
import Persistence
import Services
import Testing
import ViewModels

/// What the display of the Sound screen says, and whether there is any music at all.
@Suite("Sound display and empty library")
@MainActor
struct SoundReadingTests {
    @Test("the filters for headphones count only while they are switched on")
    func headphoneFilters() {
        let environment = AppEnvironment.preview()
        environment.parametricEqualizer.addFilter()
        let off = SignalPathReading.inputs(environment, record: nil, deviceRate: nil)
        #expect(off.parametricConfiguration == nil)

        environment.parametricEqualizer.setMode(.parametric)
        let inUse = SignalPathReading.inputs(environment, record: nil, deviceRate: nil)
        #expect(inUse.parametricConfiguration == environment.parametricEqualizer.configuration)
    }

    @Test("a library without a folder and without a song has no music")
    func emptyLibrary() throws {
        let environment = AppEnvironment.preview()
        try environment.database.writer.write { _ = try TrackRecord.deleteAll($0) }
        guard environment.libraryAccess.roots.isEmpty else { return }
        #expect(environment.hasNoMusic)

        try environment.database.writer.write { database in
            var song = TrackRecord(filePath: "/music/a.mp3", title: "A")
            try song.insert(database)
        }
        #expect(!environment.hasNoMusic)
    }
}
