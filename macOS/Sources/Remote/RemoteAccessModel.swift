// RemoteAccessModel — the phone remote as the settings show it: on or off, where it is found,
// which phones may use it, and the code for a new one.
import Foundation
import Network
import Observation

@MainActor
@Observable
final class RemoteAccessModel {
    private(set) var status: RemoteServerStatus = .stopped
    private(set) var addresses = RemoteAddresses(name: nil, places: [])
    /// The newest last.
    private(set) var phones: [RemotePhone]
    /// The ones with the page open at this moment.
    private(set) var connected: Set<UUID> = []
    /// The code a new phone may use now.
    private(set) var offer: RemotePairing.Offer?
    /// Somebody typed too many wrong codes. A new code ends it.
    private(set) var isBlocked = false
    /// The phone that used the code up.
    private(set) var newcomer: RemotePhone?

    @ObservationIgnored let settings: AppSettings
    @ObservationIgnored private let environment: () -> AppEnvironment?
    @ObservationIgnored private let server: any RemoteServing
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var pairing = RemotePairing()
    @ObservationIgnored private var news: RemoteNews?
    @ObservationIgnored private var router: RemoteRouter?
    @ObservationIgnored private var paths: NWPathMonitor?
    @ObservationIgnored private let wakefulness = RemoteWakefulness()
    @ObservationIgnored private var isWanted = false
    @ObservationIgnored private var changing: Task<Void, Never>?
    @ObservationIgnored private var retrying: Task<Void, Never>?

    /// How long to wait before trying again to open a door that didn't open.
    static let retrySeconds = 5.0
    /// As many playlists as the first page has keys for.
    static let mostKeys = 6
    private static let store = "com.example.macamp.settings.remote.phones"

    init(
        settings: AppSettings,
        environment: @escaping () -> AppEnvironment?,
        server: any RemoteServing = RemoteServer(),
        now: @escaping () -> Date = { Date() }
    ) {
        self.settings = settings
        self.environment = environment
        self.server = server
        self.now = now
        phones = Self.load(from: settings.defaults)
    }

    /// Opens or closes the door as the settings say, and goes on doing so.
    func connect() {
        apply()
        withObservationTracking {
            _ = settings.remoteEnabled
            _ = settings.remoteKeepsAwake
            _ = settings.remoteUsesTailscale
            _ = environment()?.player.isPlaying
        } onChange: { [weak self] in
            Task { @MainActor in self?.connect() }
        }
    }

    /// Waits until the door is where the settings want it. Only tests need to.
    func settle() async {
        await changing?.value
    }

    var isRunning: Bool {
        if case .running = status { true } else { false }
    }
}

// MARK: - The server

private extension RemoteAccessModel {
    func apply() {
        let isWanted = settings.remoteEnabled
        let tailscale = settings.remoteUsesTailscale
        if isWanted != self.isWanted {
            self.isWanted = isWanted
            retrying?.cancel()
            retrying = nil
            if isWanted { watchPaths() } else { stopWatchingPaths() }
            if !isWanted {
                news?.dismiss(nil)
                stopAdding()
            }
        }
        inOrder { model in
            await model.server.setTailscale(tailscale)
            await model.reconcile()
        }
        stayAwake()
    }

    /// One change after the other: somebody who flips the switch twice must not end up with a
    /// door open that nobody knows of.
    func inOrder(_ step: @escaping @MainActor (RemoteAccessModel) async -> Void) {
        let before = changing
        changing = Task { [weak self] in
            await before?.value
            guard let self else { return }
            await step(self)
        }
    }

    func reconcile() async {
        guard isWanted, let router = readyRouter() else {
            if status != .stopped {
                await server.stop()
                status = .stopped
            }
            return stayAwake()
        }
        guard !isRunning else { return }
        await server.onFailure { [weak self] status in
            await self?.note(status)
        }
        let status = await server.start(port: settings.remotePort) { [weak router] request in
            await router?.respond(to: request) ?? RemoteResponse(status: 404)
        }
        note(status)
    }

    func note(_ status: RemoteServerStatus) {
        self.status = status
        stayAwake()
        guard isWanted, !isRunning else { return }
        // The other app may let go of the port, the network may come back.
        retrying?.cancel()
        retrying = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.retrySeconds))
            guard !Task.isCancelled else { return }
            self?.inOrder { await $0.reconcile() }
        }
    }

    func readyRouter() -> RemoteRouter? {
        if let router { return router }
        guard let environment = environment() else { return nil }
        let deck = RemoteDeck(environment: environment, settings: settings)
        let news = RemoteNews(deck: deck)
        news.onListenersChanged = { [weak self] in self?.noteListeners() }
        self.news = news
        let made = RemoteRouter(deck: deck, news: news, door: self)
        router = made
        return made
    }

    func noteListeners() {
        let open = news?.phones ?? []
        guard open != connected else { return }
        for id in connected.subtracting(open) {
            // It was in use up to now, not only when it was opened.
            touch(id, atLeastEvery: 0)
        }
        connected = open
        stayAwake()
    }

    func stayAwake() {
        let isUsed = environment()?.player.isPlaying == true || !connected.isEmpty
        wakefulness.update(
            isServing: isRunning,
            keepsMacAwake: isRunning && settings.remoteKeepsAwake && isUsed
        )
    }

    func watchPaths() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor in self?.addresses = .current() }
        }
        monitor.start(queue: .global(qos: .utility))
        paths = monitor
        addresses = .current()
    }

    func stopWatchingPaths() {
        paths?.cancel()
        paths = nil
    }
}

// MARK: - A new phone

extension RemoteAccessModel {
    /// Makes a code; the one before no longer works.
    func offerCode() {
        newcomer = nil
        addresses = .current()
        offer = pairing.open(at: now())
        isBlocked = false
    }

    func stopAdding() {
        pairing.close()
        offer = nil
        isBlocked = false
        newcomer = nil
    }

    func remove(_ phone: RemotePhone) {
        phones.removeAll { $0.id == phone.id }
        save()
        news?.dismiss(phone.id)
    }

    private func admit(_ browser: RemoteBrowser) -> String {
        let key = RemoteKey.random()
        let same = Set(phones.filter { $0.kind == browser.kind && $0.browser == browser.name }.map(\.number))
        let phone = RemotePhone(
            id: UUID(),
            kind: browser.kind,
            browser: browser.name,
            number: (1...).first { !same.contains($0) } ?? 1,
            keyHash: RemoteKey.hash(key),
            added: now(),
            lastUse: now(),
            permissions: [.control],
            keyPlaylists: []
        )
        phones.append(phone)
        save()
        newcomer = phone
        return key
    }

    private func touch(_ id: UUID, atLeastEvery seconds: TimeInterval) {
        guard let place = phones.firstIndex(where: { $0.id == id }),
              now().timeIntervalSince(phones[place].lastUse) >= seconds
        else { return }
        phones[place].lastUse = now()
        save()
    }

    private func save() {
        settings.defaults.set(try? JSONEncoder().encode(phones), forKey: Self.store)
    }

    private static func load(from defaults: UserDefaults) -> [RemotePhone] {
        defaults.data(forKey: store).flatMap { try? JSONDecoder().decode([RemotePhone].self, from: $0) } ?? []
    }
}

extension RemoteAccessModel: RemoteDoorkeeping {
    var macName: String {
        Host.current().localizedName ?? "Mac"
    }

    var hostName: String? {
        addresses.name.map { String($0.dropLast(".local".count)) }
    }

    var port: Int {
        settings.remotePort
    }

    var allowsTailscale: Bool {
        settings.remoteUsesTailscale
    }

    var isAddingPhone: Bool {
        pairing.current(at: now()) != nil
    }

    var blockedSeconds: Int? {
        pairing.blockedSeconds(at: now())
    }

    func phone(withKey key: String) -> RemotePhone? {
        let hash = RemoteKey.hash(key)
        return phones.first { $0.keyHash == hash }
    }

    func noteUse(of phone: UUID) {
        touch(phone, atLeastEvery: 60)
    }

    func pair(_ request: RemotePairRequest, browser: RemoteBrowser, known: RemotePhone?) -> RemotePairResult {
        let outcome = if let token = request.token {
            pairing.redeem(token: token, at: now())
        } else {
            pairing.redeem(code: request.code ?? "", at: now())
        }
        offer = pairing.current(at: now())
        isBlocked = pairing.blockedSeconds(at: now()) != nil
        guard outcome == .accepted else { return .refused(outcome) }
        guard let known else { return .welcome(key: admit(browser)) }
        newcomer = known
        return .welcome(key: nil)
    }

    func setKey(_ playlist: Int64, on isOn: Bool, for phone: UUID) {
        guard let place = phones.firstIndex(where: { $0.id == phone }) else { return }
        phones[place].keyPlaylists.removeAll { $0 == playlist }
        if isOn { phones[place].keyPlaylists.append(playlist) }
        // A seventh takes the place of the one chosen first.
        phones[place].keyPlaylists = phones[place].keyPlaylists.suffix(Self.mostKeys)
        save()
    }
}
