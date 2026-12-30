import Foundation
@testable import MacAMP
import Testing

private actor FakeServer: RemoteServing {
    private(set) var starts: [Int] = []
    private(set) var stops = 0
    private(set) var isTailscaleAllowed = false
    private(set) var isUp = false
    private var results: [RemoteServerStatus]
    private var failed: (@Sendable (RemoteServerStatus) async -> Void)?

    init(_ results: [RemoteServerStatus] = []) {
        self.results = results
    }

    func start(port: Int, respond _: @escaping RemoteResponder) async -> RemoteServerStatus {
        starts.append(port)
        let result = results.isEmpty ? .running(port: port) : results.removeFirst()
        if case .running = result { isUp = true }
        return result
    }

    func stop() async {
        stops += 1
        isUp = false
    }

    func onFailure(_ handler: @escaping @Sendable (RemoteServerStatus) async -> Void) {
        failed = handler
    }

    func setTailscale(_ isAllowed: Bool) {
        isTailscaleAllowed = isAllowed
    }

    func breakDown() async {
        isUp = false
        await failed?(.failed(reason: "test"))
    }
}

@Suite("Phone remote: on, off, and its phones", .serialized)
@MainActor
struct RemoteAccessModelTests {
    private let fixture: RemoteFixture
    private let server = FakeServer()

    init() async throws {
        fixture = try await RemoteFixture()
    }

    private var settings: AppSettings {
        fixture.settings
    }

    private func model(_ server: FakeServer? = nil, now: @escaping () -> Date = { Date() }) -> RemoteAccessModel {
        RemoteAccessModel(
            settings: settings, environment: { [environment = fixture.environment] in environment },
            server: server ?? self.server, now: now
        )
    }

    private func pair(_ model: RemoteAccessModel, _ agent: String = "iPhone Safari") throws -> String {
        model.offerCode()
        let code = try #require(model.offer?.code)
        let result = model.pair(
            RemotePairRequest(code: code), browser: RemoteBrowser(userAgent: agent, hasTouch: true), known: nil
        )
        guard case let .welcome(key?) = result else {
            Issue.record("refused: \(result)")
            return ""
        }
        return key
    }

    @Test("it is off until somebody switches it on, and then no door is open")
    func offByDefault() async {
        #expect(!settings.remoteEnabled)
        #expect(!settings.remoteUsesTailscale)
        #expect(settings.remotePort == 46115)
        let model = model()
        model.connect()
        await model.settle()
        #expect(model.status == .stopped)
        #expect(await server.starts.isEmpty)
    }

    @Test("the switch opens and closes the door, however fast it is flipped")
    func onAndOff() async {
        let model = model()
        model.connect()
        settings.remoteEnabled = true
        #expect(await RemoteFixture.wait { model.isRunning })
        #expect(await server.starts == [46115])
        settings.remoteUsesTailscale = true
        #expect(await RemoteFixture.wait { await server.isTailscaleAllowed })
        #expect(await server.starts.count == 1)
        for isOn in [false, true, false, true, false] {
            settings.remoteEnabled = isOn
            await Task.yield()
        }
        #expect(await RemoteFixture.wait { !model.isRunning })
        try? await Task.sleep(for: .milliseconds(50))
        await model.settle()
        #expect(model.status == .stopped)
        #expect(await !server.isUp)
    }

    @Test("a port in use is said, and tried again by itself")
    func portTaken() async {
        let server = FakeServer([.portTaken(port: 46115)])
        settings.remoteEnabled = true
        let model = model(server)
        model.connect()
        #expect(await RemoteFixture.wait { model.status == .portTaken(port: 46115) })
        for _ in 0 ..< 8 where !model.isRunning {
            try? await Task.sleep(for: .seconds(1))
        }
        #expect(model.isRunning)
    }

    @Test("a server that breaks down is said to have")
    func breakDown() async {
        settings.remoteEnabled = true
        let model = model()
        model.connect()
        #expect(await RemoteFixture.wait { model.isRunning })
        await server.breakDown()
        #expect(model.status == .failed(reason: "test"))
    }

    @Test("a phone is known by its key after a new start, and only its hash is written down")
    func remembers() throws {
        let model = model()
        let key = try pair(model)
        #expect(key.count == 43)
        #expect(model.newcomer?.shownName == "iPhone, Safari")
        #expect(model.offer == nil)
        let written = settings.defaults.dictionaryRepresentation().values.compactMap { $0 as? Data }
        #expect(!written.contains { $0.words.contains(key) })

        let again = self.model()
        #expect(again.phone(withKey: key)?.id == model.phones.first?.id)
        #expect(again.phone(withKey: "another") == nil)
        try again.remove(#require(again.phones.first))
        #expect(again.phone(withKey: key) == nil)
        #expect(self.model().phones.isEmpty)
    }

    @Test("two phones of a kind are told apart, also after one of them is gone")
    func names() throws {
        let model = model()
        _ = try pair(model)
        _ = try pair(model)
        _ = try pair(model, "Android Chrome")
        #expect(model.phones.map(\.number) == [1, 2, 1])
        #expect(model.phones[1].shownName == "iPhone, Safari (2)")
        model.remove(model.phones[0])
        _ = try pair(model)
        #expect(Set(model.phones.map(\.shownName)).count == 3)
    }

    @Test("a phone that is known already keeps its key and its place in the list")
    func again() throws {
        let model = model()
        let key = try pair(model)
        let known = try #require(model.phone(withKey: key))
        model.offerCode()
        let token = try #require(model.offer?.token)
        let result = model.pair(
            RemotePairRequest(token: token), browser: RemoteBrowser(userAgent: "iPhone", hasTouch: true), known: known
        )
        #expect(result == .welcome(key: nil))
        #expect(model.phones.count == 1)
        #expect(model.newcomer?.id == known.id)
    }

    @Test("a code is good only while the window is open, and wrong ones are shown there")
    func window() throws {
        let model = model()
        #expect(!model.isAddingPhone)
        model.offerCode()
        #expect(model.isAddingPhone)
        let browser = RemoteBrowser(userAgent: "iPhone", hasTouch: true)
        let wrong = model.offer?.code == "111111" ? "222222" : "111111"
        for _ in 0 ..< RemotePairing.triesAllowed {
            _ = model.pair(RemotePairRequest(code: wrong), browser: browser, known: nil)
        }
        #expect(model.isBlocked && model.offer == nil)
        model.offerCode()
        #expect(!model.isBlocked)
        let code = try #require(model.offer?.code)
        model.stopAdding()
        #expect(model.pair(RemotePairRequest(code: code), browser: browser, known: nil) == .refused(.closed))
        #expect(model.phones.isEmpty)
    }

    @Test("a phone has at most six playlists on its keys; the one chosen first makes room")
    func quickKeys() throws {
        let model = model()
        let phone = try #require(try model.phone(withKey: pair(model)))
        for list in Int64(1) ... 7 {
            model.setKey(list, on: true, for: phone.id)
        }
        #expect(model.phones.first?.keyPlaylists == [2, 3, 4, 5, 6, 7])
        model.setKey(4, on: false, for: phone.id)
        model.setKey(2, on: true, for: phone.id)
        #expect(model.phones.first?.keyPlaylists == [3, 5, 6, 7, 2])
    }

    @Test("switching off forgets the code but not the phones")
    func offKeepsPhones() async throws {
        settings.remoteEnabled = true
        let model = model()
        model.connect()
        #expect(await RemoteFixture.wait { model.isRunning })
        _ = try pair(model)
        model.offerCode()
        settings.remoteEnabled = false
        #expect(await RemoteFixture.wait { !model.isRunning })
        #expect(!model.isAddingPhone)
        #expect(model.phones.count == 1)
    }
}
