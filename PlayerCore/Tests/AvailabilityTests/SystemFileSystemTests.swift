import Foundation
@testable import Persistence
import Testing

/// Which drive a path belongs to, asked of the real file system. The reconciler's own tests
/// use a fake one, which never noticed that the startup disk claimed every unplugged drive.
struct SystemFileSystemTests {
    private let startupDisk = URL(fileURLWithPath: "/")

    @Test("A file on a drive that is not plugged in is offline, not deleted")
    func unpluggedDrive() {
        let volume = SystemFileSystem.volume(forPath: "/Volumes/Unplugged/Music/a.mp3", mounted: [startupDisk])

        #expect(volume.root.path == "/Volumes/Unplugged")
        #expect(volume.isExternal)
        #expect(!volume.isMounted)
    }

    @Test("Another drive being plugged in changes nothing about that")
    func anotherDriveIsThere() {
        let other = URL(fileURLWithPath: "/Volumes/Unplugged 2")
        let volume = SystemFileSystem.volume(forPath: "/Volumes/Unplugged/a.mp3", mounted: [startupDisk, other])

        #expect(!volume.isMounted)
    }

    @Test("A drive that is plugged in is mounted")
    func pluggedInDrive() {
        let drive = URL(fileURLWithPath: "/Volumes/Plugged In")
        let volume = SystemFileSystem.volume(forPath: "/Volumes/Plugged In/a.mp3", mounted: [startupDisk, drive])

        #expect(volume.root.path == "/Volumes/Plugged In")
        #expect(volume.isMounted)
    }

    @Test("The startup disk's own files are never offline")
    func startupDiskFile() {
        let volume = SystemFileSystem.volume(forPath: "/Users/someone/Music/a.mp3", mounted: [startupDisk])

        #expect(volume.root.path == "/")
        #expect(volume.isMounted)
        #expect(!volume.isExternal)
    }

    #if os(macOS)
        @Test("Nor are they under the startup disk's name in /Volumes")
        func startupDiskByName() throws {
            let names = try FileManager.default.contentsOfDirectory(atPath: "/Volumes")
            let link = names.map { "/Volumes/\($0)" }.first {
                (try? FileManager.default.destinationOfSymbolicLink(atPath: $0)) == "/"
            }
            guard let link else { return }

            #expect(SystemFileSystem().volume(forPath: "\(link)/Users/gone.mp3").isMounted)
        }

        @Test("The launch check keeps the songs of an unplugged drive, and marks them")
        func launchCheckKeepsThem() throws {
            let database = try AppDatabase.makeEmpty()
            let tracks = TrackRepository(database)
            let drive = "/Volumes/MacAMP \(UUID().uuidString)"
            let away = try #require(tracks.insert(TrackRecord(filePath: "\(drive)/a.mp3", title: "Away")).id)
            let gone = try #require(tracks.insert(TrackRecord(filePath: "/nowhere/b.mp3", title: "Gone")).id)
            let reconciler = AvailabilityReconciler(database)

            _ = try reconciler.reconcile()
            try reconciler.pruneOrphanedMissingTracks()

            #expect(try tracks.fetchTrack(id: away)?.availability == .externalOffline)
            #expect(try tracks.fetchTrack(id: gone) == nil)
        }
    #endif
}
