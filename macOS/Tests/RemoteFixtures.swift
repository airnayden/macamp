import Foundation
@testable import MacAMP
import Persistence
import Services
import ViewModels

/// A small library with a player that makes no sound, and somebody at the door who knows one
/// phone.
@MainActor
final class RemoteFixture {
    let environment = AppEnvironment.preview()
    let settings: AppSettings
    let suite = "remote-tests-\(UUID().uuidString)"
    let deck: RemoteDeck
    /// `Alpha`, `Beta`, `Gamma`, `Delta`, in this order.
    private(set) var songs: [Int64] = []
    /// `First`, with Alpha, Beta and Gamma.
    private(set) var first: Int64 = 0
    /// `Second`, empty.
    private(set) var second: Int64 = 0

    init() async throws {
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        settings = AppSettings(defaults: defaults)
        deck = RemoteDeck(environment: environment, settings: settings)
        let tracks = TrackRepository(environment.database)
        for name in ["Alpha", "Beta", "Gamma", "Delta"] {
            let made = try tracks.insert(TrackRecord(
                filePath: "/Fixtures/\(name).fake", title: name, artistName: "The \(name)s", duration: 60
            ))
            songs.append(made.id ?? 0)
        }
        let lists = PlaylistRepository(environment.database)
        first = try await lists.create(named: "First", profileId: ProfileRecord.guestID).id ?? 0
        second = try await lists.create(named: "Second", profileId: ProfileRecord.guestID).id ?? 0
        for song in songs.prefix(3) {
            try await lists.addTrack(trackId: song, toPlaylist: first)
        }
    }

    deinit {
        UserDefaults().removePersistentDomain(forName: suite)
    }

    var playing: String? {
        environment.player.currentTrack?.shownTitle
    }

    func titles(in list: Int64) async throws -> [String?] {
        try await PlaylistRepository(environment.database).songs(inPlaylist: list).map(\.title)
    }

    /// Waits for something that happens by itself, two seconds at most.
    static func wait(for isDone: @MainActor () async -> Bool) async -> Bool {
        for _ in 0 ..< 200 {
            if await isDone() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return await isDone()
    }
}

@MainActor
final class FakeDoor: RemoteDoorkeeping {
    static let key = "the-key"

    var macName = "Living room Mac"
    var hostName: String? = "living-room-mac"
    var port = 46115
    var allowsTailscale = false
    var isAddingPhone = false
    var blockedSeconds: Int?
    var known: RemotePhone? = FakeDoor.phone()
    var result = RemotePairResult.refused(.closed)
    private(set) var asked: [(request: RemotePairRequest, browser: RemoteBrowser)] = []
    private(set) var keys: [Int64: Bool] = [:]
    private(set) var uses = 0

    static func phone(permissions: Set<RemotePhone.Permission> = [.control]) -> RemotePhone {
        RemotePhone(
            id: UUID(), kind: .iPhone, browser: "Safari", number: 1, keyHash: RemoteKey.hash(key),
            added: .now, lastUse: .now, permissions: permissions, keyPlaylists: []
        )
    }

    func phone(withKey key: String) -> RemotePhone? {
        known.flatMap { $0.keyHash == RemoteKey.hash(key) ? $0 : nil }
    }

    func noteUse(of _: UUID) {
        uses += 1
    }

    func pair(_ request: RemotePairRequest, browser: RemoteBrowser, known _: RemotePhone?) -> RemotePairResult {
        asked.append((request, browser))
        return result
    }

    func setKey(_ playlist: Int64, on isOn: Bool, for _: UUID) {
        keys[playlist] = isOn
    }
}

extension RemoteResponse {
    var data: Data {
        if case let .data(data) = body { data } else { Data() }
    }

    var json: [String: Any] {
        (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
    }

    var list: [[String: Any]] {
        (try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]) ?? []
    }
}

extension Data {
    var words: String {
        String(bytes: self, encoding: .utf8) ?? ""
    }
}
