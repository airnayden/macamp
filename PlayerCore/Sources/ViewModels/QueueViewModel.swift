// QueueViewModel — the play-queue editor over a ``PlaybackCoordinating``.
//
// Every edit (add / insert / remove / move / shuffle / repeat) forwards to the
// coordinator — the single source of truth for the ordered queue, stable shuffle
// order and history — then `refresh()` re-reads the snapshot into `@Observable`
// properties. It deliberately does NOT use the coordinator's single
// `stateDidChange` callback (``PlayerViewModel`` owns that slot), so the two view
// models never fight over the one callback. The app calls `refresh()` after any
// transport change it drives elsewhere.
//
// This file imports only Foundation + Observation + Services; it MUST NOT import
// AppKit or UIKit (PlayerCore portability invariant).
import Foundation
import Observation
import Services

/// Presents + edits the play queue, history, shuffle and repeat policy.
@MainActor
@Observable
public final class QueueViewModel {
    /// The user-ordered (context) queue.
    public private(set) var entries: [TrackRef] = []
    /// The user's manually-enqueued tracks (what the Queue panel shows).
    public private(set) var manualEntries: [TrackRef] = []
    /// Tracks already played earlier in the current cycle.
    public private(set) var history: [TrackRef] = []
    /// The current (or last-selected) track.
    public private(set) var current: TrackRef?
    /// Whether shuffle is engaged.
    public private(set) var shuffle = false
    /// The repeat policy.
    public private(set) var repeatMode: RepeatMode = .off

    @ObservationIgnored private let coordinator: any PlaybackCoordinating

    /// Creates a queue view model bound to `coordinator`.
    public init(coordinator: any PlaybackCoordinating) {
        self.coordinator = coordinator
        refresh()
    }

    /// Re-reads the queue snapshot from the coordinator (the source of truth).
    public func refresh() {
        entries = coordinator.queue
        manualEntries = coordinator.manualQueue
        history = coordinator.history
        current = coordinator.current
        shuffle = coordinator.shuffle
        repeatMode = coordinator.repeatMode
    }
}

// MARK: - What comes next

public extension QueueViewModel {
    /// The songs the player will go on to by itself, in the order it will play them, after
    /// everything in ``manualEntries``. Follows shuffle and repeat, and leaves out songs
    /// whose files are missing.
    ///
    /// Read when asked rather than on every ``refresh()``: the queue may hold the whole
    /// library, and only one screen shows this.
    func upcoming(limit: Int) -> [TrackRef] {
        let state = coordinator.snapshot()
        guard limit > 0, !state.order.isEmpty, state.repeatMode != .one else { return [] }
        let start = state.currentID.flatMap { state.order.firstIndex(of: $0) } ?? -1
        var following = Array(state.order[(start + 1)...])
        if state.repeatMode == .all { following += state.order[..<max(0, start)] }
        return Array(Self.songs(following, of: state).lazy.filter(\.isPlayable).prefix(limit))
    }

    /// The whole list that is playing, first song first, in the order it is played.
    func playOrder() -> [TrackRef] {
        let state = coordinator.snapshot()
        return Self.songs(state.order, of: state)
    }

    private static func songs(_ order: [UUID], of state: CoordinatorSnapshot) -> [TrackRef] {
        let songs = Dictionary(state.entries.map { ($0.id, $0) }) { first, _ in first }
        return order.compactMap { songs[$0] }
    }

    /// Goes straight to a song of the list that is playing.
    func play(_ track: TrackRef) {
        guard let index = coordinator.queue.firstIndex(where: { $0.id == track.id }) else { return }
        play(at: index)
    }
}

// MARK: - Manual queue editing

public extension QueueViewModel {
    func enqueueManual(_ track: TrackRef) {
        coordinator.enqueueManual(track)
        refresh()
    }

    func enqueueManual(contentsOf tracks: [TrackRef]) {
        coordinator.enqueueManual(contentsOf: tracks)
        refresh()
    }

    func playNextManual(contentsOf tracks: [TrackRef]) {
        coordinator.playNextManual(contentsOf: tracks)
        refresh()
    }

    func removeManual(at index: Int) {
        coordinator.removeManual(at: index)
        refresh()
    }

    func moveManual(from source: Int, to destination: Int) {
        coordinator.moveManual(from: source, to: destination)
        refresh()
    }

    func playManual(at index: Int) {
        coordinator.playManual(at: index)
        refresh()
    }

    func clearManual() {
        coordinator.clearManualQueue()
        refresh()
    }
}

// MARK: - Editing

public extension QueueViewModel {
    func setQueue(_ tracks: [TrackRef], startingAt index: Int? = nil) {
        coordinator.setQueue(tracks, startingAt: index)
        refresh()
    }

    func append(_ track: TrackRef) {
        coordinator.append(track)
        refresh()
    }

    func append(contentsOf tracks: [TrackRef]) {
        coordinator.append(contentsOf: tracks)
        refresh()
    }

    func insert(_ track: TrackRef, at index: Int) {
        coordinator.insert(track, at: index)
        refresh()
    }

    func remove(at index: Int) {
        coordinator.remove(at: index)
        refresh()
    }

    func move(from source: Int, to destination: Int) {
        coordinator.move(from: source, to: destination)
        refresh()
    }

    func removeAll() {
        coordinator.removeAll()
        refresh()
    }

    /// Removes every track after the current one, leaving the current track
    /// playing. With nothing playing, clears the whole queue (and stops).
    func clearUpcoming() {
        let entries = coordinator.queue
        guard let current = coordinator.current,
              let currentIndex = entries.firstIndex(where: { $0.id == current.id })
        else {
            coordinator.removeAll()
            refresh()
            return
        }
        var index = entries.count - 1
        while index > currentIndex {
            coordinator.remove(at: index)
            index -= 1
        }
        refresh()
    }

    func play(at index: Int) {
        coordinator.play(at: index)
        refresh()
    }

    func setShuffle(_ enabled: Bool) {
        coordinator.shuffle = enabled
        refresh()
    }

    func setRepeatMode(_ mode: RepeatMode) {
        coordinator.repeatMode = mode
        refresh()
    }
}
