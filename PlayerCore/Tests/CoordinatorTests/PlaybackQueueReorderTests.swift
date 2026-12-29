import Foundation
import PlayerCoreTestSupport
@testable import Services
import Testing

@Suite("Putting the queue in another order")
struct PlaybackQueueReorderTests {
    private var generator: any RandomNumberGenerator = SystemRandomNumberGenerator()

    private func song(_ id: Int64) -> TrackRef {
        TrackRef(trackID: id, filePath: "/music/\(id).flac", title: "\(id)")
    }

    private mutating func queue(_ songs: [TrackRef], playing index: Int) -> PlaybackQueue {
        var queue = PlaybackQueue()
        queue.setEntries(songs, using: &generator)
        queue.currentID = songs[index].id
        return queue
    }

    @Test("the playing song goes on, wherever it is put")
    mutating func keepsPlaying() {
        let songs = [song(1), song(2), song(3)]
        var queue = queue(songs, playing: 1)

        queue.reorder(to: [song(3), song(1), song(2)], using: &generator)

        #expect(queue.entries.map(\.id) == [songs[2], songs[0], songs[1]].map(\.id))
        #expect(queue.order == queue.entries.map(\.id))
        #expect(queue.current?.trackID == 2)
    }

    @Test("a song that is in the list twice stays two entries")
    mutating func twice() {
        let songs = [song(1), song(2), song(1)]
        var queue = queue(songs, playing: 2)

        queue.reorder(to: [song(1), song(1), song(2)], using: &generator)

        #expect(queue.entries.map(\.trackID) == [1, 1, 2])
        #expect(Set(queue.entries.map(\.id)) == Set(songs.map(\.id)))
        #expect(queue.currentID == songs[2].id)
    }

    @Test("when one copy is taken away, the playing one is kept")
    mutating func oneCopyLess() {
        let songs = [song(1), song(2), song(1)]
        var queue = queue(songs, playing: 2)

        queue.reorder(to: [song(2), song(1)], using: &generator)

        #expect(queue.entries.map(\.id) == [songs[1].id, songs[2].id])
        #expect(queue.current?.id == songs[2].id)
    }
}
