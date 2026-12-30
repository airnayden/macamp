// RemoteServer — the door the phones come in by.
//
// Unlike the MCP server this one can be reached from the network, so it looks at who is
// there before it reads a word: `RemoteReach` says which addresses may talk to it, and
// everybody else is hung up on. What a caller may then do is decided by the key it shows,
// see `RemoteRouter`.
//
// There is one port and no quiet move to another: a phone keeps the address it was given.
import Foundation
import Network

enum RemoteServerStatus: Equatable {
    case stopped
    case running(port: Int)
    /// Another app has the port, or a second MacAMP.
    case portTaken(port: Int)
    case failed(reason: String)
}

/// Answers one request. The sender of an event stream reads until it ends.
typealias RemoteResponder = @Sendable (HTTPRequestHead) async -> RemoteResponse

struct RemoteResponse {
    enum Body {
        case data(Data)
        /// Goes on until the phone leaves or the stream ends, and the connection with it.
        case events(AsyncStream<Data>)
    }

    var status = 200
    var headers: [String: String] = [:]
    var body: Body = .data(Data())
}

protocol RemoteServing: Actor {
    func start(port: Int, respond: @escaping RemoteResponder) async -> RemoteServerStatus
    func stop() async
    /// Runs when a server that was up goes down by itself.
    func onFailure(_ handler: @escaping @Sendable (RemoteServerStatus) async -> Void)
    func setTailscale(_ isAllowed: Bool)
}

actor RemoteServer: RemoteServing {
    static let defaultPort = 46115

    /// Enough for a family with a page open in every room, and few enough that somebody who
    /// only opens connections can't keep this Mac busy.
    static let mostConnections = 64
    static let mostConnectionsPerPhone = 16
    /// A connection nobody has asked anything on for this long is closed.
    static let idleSeconds = 60.0

    private struct Caller {
        let connection: NWConnection
        let address: HostAddress?
        var lastUse = ContinuousClock.now
        /// Waits for news rather than for a question, so it is never idle.
        var isListening = false
        var isBeingAnswered = false

        var isIdle: Bool {
            !isListening && !isBeingAnswered
        }
    }

    private let queue = DispatchQueue(label: "com.example.macamp.remote.listener", qos: .userInitiated)
    private var listener: NWListener?
    private var callers: [ObjectIdentifier: Caller] = [:]
    private var cleaning: Task<Void, Never>?
    private var failed: (@Sendable (RemoteServerStatus) async -> Void)?
    private var allowsTailscale = false

    deinit {
        // A listener that is only let go of keeps its port.
        listener?.cancel()
        cleaning?.cancel()
    }

    func onFailure(_ handler: @escaping @Sendable (RemoteServerStatus) async -> Void) {
        failed = handler
    }

    func setTailscale(_ isAllowed: Bool) {
        allowsTailscale = isAllowed
        guard !isAllowed else { return }
        for caller in callers.values where caller.address?.isTailscale == true {
            caller.connection.cancel()
        }
    }

    func start(port: Int, respond: @escaping RemoteResponder) async -> RemoteServerStatus {
        await stop()
        guard let raw = UInt16(exactly: port), raw > 0, let endpoint = NWEndpoint.Port(rawValue: raw) else {
            return .failed(reason: "port \(port) is not a usable TCP port")
        }
        let listener: NWListener
        do {
            listener = try NWListener(using: Self.parameters, on: endpoint)
        } catch {
            return Self.status(for: error, port: port)
        }
        listener.newConnectionHandler = { [weak self] connection in
            Task { await self?.accept(connection, respond: respond) }
        }
        switch await listener.startAndWait(queue: queue) {
        case .ready:
            self.listener = listener
            listener.stateUpdateHandler = { [weak self] state in
                guard case let .failed(error) = state else { return }
                Task { await self?.noteFailure(error, port: port) }
            }
            startCleaning()
            return .running(port: port)
        case let .failed(error):
            listener.cancel()
            return Self.status(for: error, port: port)
        default:
            listener.cancel()
            return .failed(reason: "the listener did not come up")
        }
    }

    func stop() async {
        let closing = listener
        listener = nil
        closing?.newConnectionHandler = nil
        cleaning?.cancel()
        cleaning = nil
        for caller in callers.values {
            caller.connection.cancel()
        }
        callers.removeAll()
        // Somebody may switch it on again at once, and would find the port taken.
        await closing?.cancelAndWait()
    }

    func connectionCount() -> Int {
        callers.count
    }
}

// MARK: - The listener

private extension RemoteServer {
    static var parameters: NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        // A phone that walks out of the house doesn't say goodbye. After half a minute it is
        // taken for gone.
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 10
        tcp.keepaliveInterval = 5
        tcp.keepaliveCount = 4
        tcp.connectionDropTime = 30
        let parameters = NWParameters(tls: nil, tcp: tcp)
        parameters.allowLocalEndpointReuse = false
        parameters.includePeerToPeer = false
        return parameters
    }

    static func status(for error: some Error, port: Int) -> RemoteServerStatus {
        if case let .posix(code) = error as? NWError, code == .EADDRINUSE || code == .EADDRNOTAVAIL {
            return .portTaken(port: port)
        }
        return .failed(reason: String(describing: error))
    }

    func noteFailure(_ error: NWError, port: Int) async {
        guard listener != nil else { return }
        await stop()
        await failed?(Self.status(for: error, port: port))
    }

    func startCleaning() {
        cleaning = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.idleSeconds / 4))
                await self?.closeIdle()
            }
        }
    }

    func closeIdle() {
        let longAgo = ContinuousClock.now - .seconds(Self.idleSeconds)
        for caller in callers.values where caller.isIdle && caller.lastUse < longAgo {
            caller.connection.cancel()
        }
    }
}

// MARK: - The connections

private extension RemoteServer {
    func accept(_ connection: NWConnection, respond: @escaping RemoteResponder) async {
        let address = HostAddress(connection.endpoint)
        guard hasRoom(for: address) else {
            connection.cancel()
            return
        }
        let id = ObjectIdentifier(connection)
        callers[id] = Caller(connection: connection, address: address)
        defer {
            connection.cancel()
            callers[id] = nil
        }
        guard await connection.startAndWait(queue: queue), isWelcome(connection, from: address) else { return }
        await serve(connection, id: id, respond: respond)
    }

    /// Browsers keep connections they may need again. When there are too many, the one that
    /// was not needed for longest has to go, and the browser opens another if it was wrong.
    func hasRoom(for address: HostAddress?) -> Bool {
        let own = callers.filter { $0.value.address == address }
        let crowd = if own.count >= Self.mostConnectionsPerPhone {
            own
        } else if callers.count >= Self.mostConnections {
            callers
        } else {
            [ObjectIdentifier: Caller]()
        }
        if crowd.isEmpty { return true }
        guard let idle = crowd.filter(\.value.isIdle).min(by: { $0.value.lastUse < $1.value.lastUse }) else {
            return false
        }
        idle.value.connection.cancel()
        callers[idle.key] = nil
        return true
    }

    func isWelcome(_ connection: NWConnection, from address: HostAddress?) -> Bool {
        guard let address else { return false }
        return RemoteReach.allows(
            address,
            at: HostAddress(connection.currentPath?.localEndpoint),
            places: NetworkPlace.current(),
            tailscale: allowsTailscale
        )
    }

    func serve(_ connection: NWConnection, id: ObjectIdentifier, respond: RemoteResponder) async {
        var parser = HTTPRequestParser()
        while let received = try? await connection.receiveSome() {
            callers[id]?.lastUse = .now
            let requests: [HTTPRequestHead]
            do {
                requests = try parser.append(received.data ?? Data())
            } catch {
                let status = (error as? HTTPParseFailure)?.status ?? 400
                try? await connection.sendAll(HTTPResponseWriter.framed(status: status, headers: [:], body: nil))
                return
            }
            callers[id]?.isBeingAnswered = true
            for request in requests {
                let response = await respond(request)
                guard await answer(response, on: connection, id: id) else { return }
            }
            callers[id]?.isBeingAnswered = false
            callers[id]?.lastUse = .now
            if received.isComplete { return }
        }
    }

    /// - Returns: whether the connection can take another question.
    func answer(_ response: RemoteResponse, on connection: NWConnection, id: ObjectIdentifier) async -> Bool {
        switch response.body {
        case let .data(data):
            let framed = HTTPResponseWriter.framed(status: response.status, headers: response.headers, body: data)
            return await (try? connection.sendAll(framed)) != nil
        case let .events(events):
            callers[id]?.isListening = true
            await Self.send(events, headers: response.headers, on: connection)
            return false
        }
    }

    /// Sends news until there is none or the phone is gone.
    static func send(_ events: AsyncStream<Data>, headers: [String: String], on connection: NWConnection) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                guard await (try? connection.sendAll(HTTPResponseWriter.chunkedHead(status: 200, headers: headers)))
                    != nil else { return }
                for await event in events {
                    guard await (try? connection.sendAll(HTTPResponseWriter.chunk(event))) != nil else { return }
                }
                try? await connection.sendAll(HTTPResponseWriter.terminator)
            }
            group.addTask {
                // The phone has nothing more to say here. What comes is its goodbye.
                while let received = try? await connection.receiveSome(), !received.isComplete {}
            }
            await group.next()
            // Ends the other one, which waits inside Network and hears nothing else.
            connection.cancel()
            group.cancelAll()
        }
    }
}
