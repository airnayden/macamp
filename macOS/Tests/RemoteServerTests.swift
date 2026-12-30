import Foundation
@testable import MacAMP
import Network
import Testing

/// The real thing, from a socket to the library and back.
@Suite("Phone remote: over the network", .serialized)
@MainActor
struct RemoteServerTests {
    private static let port = 46217

    private func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 5
        return URLSession(configuration: configuration)
    }

    private func url(_ path: String) throws -> URL {
        try #require(URL(string: "http://127.0.0.1:\(Self.port)\(path)"))
    }

    private func started(_ fixture: RemoteFixture) async -> RemoteAccessModel {
        fixture.settings.defaults.set(Self.port, forKey: "com.example.macamp.settings.remote.port")
        let settings = AppSettings(defaults: fixture.settings.defaults)
        settings.remoteEnabled = true
        let model = RemoteAccessModel(
            settings: settings,
            environment: { [environment = fixture.environment] in environment }
        )
        model.connect()
        #expect(await RemoteFixture.wait { model.isRunning })
        return model
    }

    private func stop(_ model: RemoteAccessModel) async {
        model.settings.remoteEnabled = false
        #expect(await RemoteFixture.wait { !model.isRunning })
    }

    @Test("a phone opens the page, types the code, presses a key and hears what changed")
    func wholeWay() async throws {
        let fixture = try await RemoteFixture()
        let model = await started(fixture)
        let phone = session()

        let (page, _) = try await phone.data(from: url("/"))
        #expect(page.words.contains("<div id=\"app\">"))
        #expect(try await (phone.data(from: url("/api/v1/state")).1 as? HTTPURLResponse)?.statusCode == 401)

        model.offerCode()
        func post(_ path: String, _ body: [String: Any]) async throws -> Int {
            var request = try URLRequest(url: url(path))
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            return try await (phone.data(for: request).1 as? HTTPURLResponse)?.statusCode ?? 0
        }
        #expect(try await post("/api/v1/pair", ["code": #require(model.offer?.code)]) == 200)
        #expect(model.phones.count == 1)

        let (events, answer) = try await phone.bytes(from: url("/api/v1/events"))
        #expect((answer as? HTTPURLResponse)?.statusCode == 200)
        #expect(await RemoteFixture.wait { model.connected.count == 1 })
        #expect(try await post("/api/v1/do", ["do": "volume", "to": 23]) == 200)
        #expect(fixture.environment.player.volume == 0.23)
        for try await line in events.lines where line.contains(#""volume":23"#) {
            break
        }

        // Taking its key away ends the line it listens on.
        try model.remove(#require(model.phones.first))
        #expect(await RemoteFixture.wait { model.connected.isEmpty })
        #expect(try await post("/api/v1/do", ["do": "volume", "to": 80]) == 401)
        #expect(fixture.environment.player.volume == 0.23)
        await stop(model)
    }

    @Test("switched off, nobody answers")
    func off() async throws {
        let fixture = try await RemoteFixture()
        let model = await started(fixture)
        _ = try await session().data(from: url("/api/v1/hello"))
        await stop(model)
        await #expect(throws: (any Error).self) { try await session().data(from: url("/api/v1/hello")) }

        // The connection of a moment ago must not keep the port from being opened again.
        model.settings.remoteEnabled = true
        #expect(await RemoteFixture.wait { model.isRunning })
        _ = try await session().data(from: url("/api/v1/hello"))
        await stop(model)
    }

    @Test("a second one on the same port says that it is taken")
    func portTaken() async {
        let one = RemoteServer(), two = RemoteServer()
        let answer: RemoteResponder = { _ in RemoteResponse() }
        #expect(await one.start(port: Self.port, respond: answer) == .running(port: Self.port))
        #expect(await two.start(port: Self.port, respond: answer) == .portTaken(port: Self.port))
        await one.stop()
        #expect(await two.start(port: Self.port, respond: answer) == .running(port: Self.port))
        await two.stop()
        guard case .failed = await one.start(port: 70000, respond: answer) else {
            Issue.record("70000 is no port")
            return
        }
    }

    @Test("the port is free the moment the door is closed, time after time")
    func offAndOn() async {
        let server = RemoteServer()
        for _ in 0 ..< 20 {
            #expect(await server.start(port: Self.port) { _ in RemoteResponse() } == .running(port: Self.port))
            await server.stop()
        }
    }

    @Test("many idle connections make room for a new one")
    func crowd() async throws {
        let server = RemoteServer()
        try #require(await server.start(port: Self.port) { _ in
            RemoteResponse(body: .data(Data("yes".utf8)))
        } == .running(port: Self.port))
        let queue = DispatchQueue(label: "remote-crowd")
        var open: [NWConnection] = []
        let question = Data("GET / HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n".utf8)
        for number in 0 ..< RemoteServer.mostConnectionsPerPhone + 6 {
            let connection = try NWConnection(
                host: "127.0.0.1",
                port: #require(NWEndpoint.Port(rawValue: UInt16(Self.port))),
                using: .tcp
            )
            #expect(await connection.startAndWait(queue: queue))
            try? await connection.sendAll(question)
            let answer = try? await connection.receiveSome().data
            #expect(answer.map { $0.words.contains("200") } == true, "connection \(number)")
            open.append(connection)
        }
        #expect(await server.connectionCount() <= RemoteServer.mostConnectionsPerPhone)
        open.forEach { $0.cancel() }
        await server.stop()
    }

    @Test("what isn't HTTP is hung up on")
    func nonsense() async throws {
        let server = RemoteServer()
        #expect(await server.start(port: Self.port) { _ in RemoteResponse() } == .running(port: Self.port))
        let connection = try NWConnection(
            host: "127.0.0.1",
            port: #require(NWEndpoint.Port(rawValue: UInt16(Self.port))),
            using: .tcp
        )
        #expect(await connection.startAndWait(queue: DispatchQueue(label: "remote-nonsense")))
        try? await connection.sendAll(Data("\u{16}\u{3}\u{1} hello\r\n\r\n".utf8))
        let answer = try? await connection.receiveSome().data
        #expect(answer.map { $0.words.contains("400") } == true)
        #expect(await RemoteFixture.wait { await server.connectionCount() == 0 })
        await server.stop()
    }
}
