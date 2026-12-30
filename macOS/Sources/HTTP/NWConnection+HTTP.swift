// NWConnection+HTTP — Network's callbacks as `async` calls, for the MCP server and the phone
// remote.
import Foundation
import Network
import os

extension NWConnection {
    /// One read is at most this many bytes. The parser reassembles, so the value
    /// trades syscalls against peak buffer, nothing else.
    private static let readChunkBytes = 64 * 1024

    func receiveSome() async throws -> (data: Data?, isComplete: Bool) {
        try await withCheckedThrowingContinuation { continuation in
            receive(minimumIncompleteLength: 1, maximumLength: Self.readChunkBytes) { data, _, isComplete, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: (data, isComplete))
                }
            }
        }
    }

    func sendAll(_ payload: Data) async throws {
        guard !payload.isEmpty else { return }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            send(content: payload, completion: .contentProcessed { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            })
        }
    }

    /// Starts it and waits until it can be read from; `false` when it never comes to that.
    func startAndWait(queue: DispatchQueue) async -> Bool {
        await withCheckedContinuation { continuation in
            let first = FirstCallOnly()
            stateUpdateHandler = { state in
                switch state {
                case .ready: first.run { continuation.resume(returning: true) }
                case .failed, .cancelled: first.run { continuation.resume(returning: false) }
                default: break
                }
            }
            start(queue: queue)
        }
    }
}

extension NWListener {
    /// Starts it and waits for the first state that says whether it works.
    func startAndWait(queue: DispatchQueue) async -> State {
        await withCheckedContinuation { continuation in
            let first = FirstCallOnly()
            stateUpdateHandler = { state in
                switch state {
                case .ready, .failed, .cancelled: first.run { continuation.resume(returning: state) }
                default: break
                }
            }
            start(queue: queue)
        }
    }

    /// Closes it and waits until its port is free again, a second at most.
    func cancelAndWait() async {
        guard state != .cancelled else { return }
        await withCheckedContinuation { continuation in
            let first = FirstCallOnly()
            stateUpdateHandler = { state in
                if case .cancelled = state { first.run { continuation.resume() } }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 1) { first.run { continuation.resume() } }
            cancel()
        }
    }
}

/// `stateUpdateHandler` fires repeatedly, and a continuation may be resumed only once.
private struct FirstCallOnly {
    private let isDone = OSAllocatedUnfairLock(initialState: false)

    func run(_ action: () -> Void) {
        let isFirst = isDone.withLock { done in
            defer { done = true }
            return !done
        }
        if isFirst { action() }
    }
}
