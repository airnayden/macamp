// RemoteNews — tells every page that is open what has changed, as it changes.
//
// Each page holds one connection on which it only listens (Server-Sent Events). It gets the
// whole state every time: that is small, and a phone that missed something is right again
// with the next one.
import Foundation
import Observation

@MainActor
final class RemoteNews {
    private struct Listener {
        let phone: UUID
        let send: AsyncStream<Data>.Continuation
    }

    private let deck: RemoteDeck
    private var listeners: [UUID: Listener] = [:]
    private var last: (state: RemoteState, at: ContinuousClock.Instant)?
    private var isDue = false
    private var isObserving = false
    private var watching: Task<Void, Never>?
    /// Written once, in `init`; only `deinit` reads it.
    private nonisolated(unsafe) var hearts: (any NSObjectProtocol)?

    /// Runs when a page opens or closes.
    var onListenersChanged: (() -> Void)?

    /// Without a word for longer than this a page takes the Mac for gone.
    static let beatSeconds = 8.0

    init(deck: RemoteDeck) {
        self.deck = deck
        let coordinator = deck.environment.coordinator
        // One callback for everybody, so whoever had it before is called on.
        let previous = coordinator.stateDidChange
        coordinator.stateDidChange = { [weak self] state in
            previous?(state)
            self?.deck.noteQueueChange()
            self?.publishSoon()
        }
        hearts = NotificationCenter.default.addObserver(
            forName: .favouritesDidChange, object: deck.environment, queue: .main
        ) { [weak self] note in
            let change = FavouriteChange(note)
            MainActor.assumeIsolated {
                guard let self, let change else { return }
                self.deck.note(change)
                self.publishSoon()
            }
        }
    }

    deinit {
        if let hearts { NotificationCenter.default.removeObserver(hearts) }
    }

    /// The phones with a page open.
    var phones: Set<UUID> {
        Set(listeners.values.map(\.phone))
    }

    /// Everything from now on, starting with how things stand.
    func listen(_ phone: UUID) -> AsyncStream<Data> {
        let id = UUID()
        // Only the newest matters to a phone that can't keep up.
        let (stream, send) = AsyncStream.makeStream(of: Data.self, bufferingPolicy: .bufferingNewest(4))
        send.onTermination = { [weak self] _ in
            Task { @MainActor in self?.forget(id) }
        }
        listeners[id] = Listener(phone: phone, send: send)
        send.yield(Data("retry: 1500\n\n".utf8))
        observe()
        watch()
        deck.readFacts { [weak self] in self?.publishSoon() }
        let state = deck.state
        send.yield(Self.event("state", state))
        onListenersChanged?()
        return stream
    }

    /// Closes the pages of a phone; `nil` closes them all.
    func dismiss(_ phone: UUID?) {
        for listener in listeners.values where phone == nil || listener.phone == phone {
            listener.send.finish()
        }
    }

    /// Tells what changed, once, however much of it changed together.
    func publishSoon() {
        guard !isDue, !listeners.isEmpty else { return }
        isDue = true
        Task {
            try? await Task.sleep(for: .milliseconds(20))
            isDue = false
            deck.readFacts { [weak self] in self?.publishSoon() }
            publish(deck.state)
        }
    }
}

private extension RemoteNews {
    func forget(_ id: UUID) {
        guard listeners.removeValue(forKey: id) != nil else { return }
        if listeners.isEmpty {
            watching?.cancel()
            watching = nil
            last = nil
        }
        onListenersChanged?()
    }

    func publish(_ state: RemoteState) {
        let now = ContinuousClock.now
        if let last, !state.isNews(comparedTo: last.state, after: (now - last.at) / .seconds(1)) { return }
        last = (state, now)
        let event = Self.event("state", state)
        for listener in listeners.values {
            listener.send.yield(event)
        }
    }

    /// Reading the state is what says which of the app's values it depends on.
    func observe() {
        guard !isObserving else { return }
        isObserving = true
        withObservationTracking { _ = deck.state } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.isObserving = false
                guard !self.listeners.isEmpty else { return }
                self.publishSoon()
                self.observe()
            }
        }
    }

    /// Finds what nobody announces, such as another place in the song, and keeps the pages
    /// sure that the Mac is there.
    func watch() {
        guard watching == nil else { return }
        watching = Task { [weak self] in
            var quiet = 0.0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self, !Task.isCancelled else { return }
                publish(deck.state)
                quiet += 0.5
                guard quiet >= Self.beatSeconds else { continue }
                quiet = 0
                for listener in listeners.values {
                    listener.send.yield(Data("event: beat\ndata: 1\n\n".utf8))
                }
            }
        }
    }

    static func event(_ name: String, _ value: some Encodable) -> Data {
        let json = (try? RemoteJSON.encoder.encode(value)) ?? Data("{}".utf8)
        return Data("event: \(name)\ndata: ".utf8) + json + Data("\n\n".utf8)
    }
}

enum RemoteJSON {
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        return encoder
    }()

    static let decoder = JSONDecoder()
}
