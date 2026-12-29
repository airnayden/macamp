import Services
import Testing
@testable import ViewModels

@MainActor
struct QueueViewModelTests {
    private func makeRefs(_ count: Int) -> [TrackRef] {
        (0 ..< count).map { index in
            TrackRef(filePath: "/music/\(index).flac", title: "T\(index)", availability: .present)
        }
    }

    @Test func setQueuePopulatesEntries() {
        let coordinator = PlaybackCoordinator.fake()
        let model = QueueViewModel(coordinator: coordinator)
        let refs = makeRefs(3)
        model.setQueue(refs)
        #expect(model.entries.count == 3)
        #expect(model.entries.map(\.id) == refs.map(\.id))
    }

    @Test func appendInsertRemoveMove() {
        let coordinator = PlaybackCoordinator.fake()
        let model = QueueViewModel(coordinator: coordinator)
        let refs = makeRefs(3)
        model.setQueue(refs)

        let extra = TrackRef(filePath: "/music/extra.flac", title: "Extra")
        model.append(extra)
        #expect(model.entries.count == 4)
        #expect(model.entries.last?.id == extra.id)

        let inserted = TrackRef(filePath: "/music/ins.flac", title: "Ins")
        model.insert(inserted, at: 0)
        #expect(model.entries.first?.id == inserted.id)

        model.remove(at: 0)
        #expect(model.entries.first?.id == refs[0].id)

        let firstID = refs[0].id
        model.move(from: 0, to: 2)
        #expect(model.entries[2].id == firstID)
    }

    @Test func shuffleRepeatAndClear() {
        let coordinator = PlaybackCoordinator.fake()
        let model = QueueViewModel(coordinator: coordinator)
        model.setQueue(makeRefs(4))
        model.setShuffle(true)
        #expect(model.shuffle)
        model.setRepeatMode(.all)
        #expect(model.repeatMode == .all)
        model.removeAll()
        #expect(model.entries.isEmpty)
    }

    @Test func upcomingFollowsTheListAndSkipsMissingFiles() {
        let model = QueueViewModel(coordinator: PlaybackCoordinator.fake())
        var refs = makeRefs(6)
        refs[3] = TrackRef(filePath: "/music/gone.flac", title: "Gone", availability: .missing)
        model.setQueue(refs, startingAt: 1)
        #expect(model.upcoming(limit: 10).map(\.id) == [refs[2], refs[4], refs[5]].map(\.id))
        #expect(model.upcoming(limit: 1).map(\.id) == [refs[2].id])
        #expect(model.upcoming(limit: 0).isEmpty)
    }

    @Test func upcomingKnowsRepeat() {
        let model = QueueViewModel(coordinator: PlaybackCoordinator.fake())
        let refs = makeRefs(3)
        model.setQueue(refs, startingAt: 1)
        model.setRepeatMode(.all)
        #expect(model.upcoming(limit: 10).map(\.id) == [refs[2].id, refs[0].id])
        model.setRepeatMode(.one)
        #expect(model.upcoming(limit: 10).isEmpty)
    }

    @Test func upcomingIsWhatThePlayerReallyPlaysWhenShuffled() {
        let coordinator = PlaybackCoordinator.fake()
        let model = QueueViewModel(coordinator: coordinator)
        model.setQueue(makeRefs(12), startingAt: 4)
        model.setShuffle(true)
        let promised = model.upcoming(limit: 5).map(\.id)
        #expect(promised.count == 5)
        let played = (0 ..< 5).compactMap { _ in
            coordinator.next()
            return coordinator.current?.id
        }
        #expect(played == promised)
    }

    @Test func playOrderIsTheListUntilItIsShuffled() {
        let model = QueueViewModel(coordinator: PlaybackCoordinator.fake())
        let refs = makeRefs(12)
        model.setQueue(refs, startingAt: 4)
        #expect(model.playOrder().map(\.id) == refs.map(\.id))
        model.setShuffle(true)
        let shuffled = model.playOrder().map(\.id)
        #expect(Set(shuffled) == Set(refs.map(\.id)))
        #expect(shuffled.first == refs[4].id)
        #expect(Array(shuffled.dropFirst().prefix(5)) == model.upcoming(limit: 5).map(\.id))
    }

    @Test func playingAnUpcomingSongGoesToIt() {
        let coordinator = PlaybackCoordinator.fake()
        let model = QueueViewModel(coordinator: coordinator)
        let refs = makeRefs(4)
        model.setQueue(refs, startingAt: 0)
        model.play(refs[2])
        #expect(model.current?.id == refs[2].id)
        model.play(TrackRef(filePath: "/music/elsewhere.flac"))
        #expect(model.current?.id == refs[2].id)
    }
}
