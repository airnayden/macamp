// RemoteRouter — looks at who asks and for what, and has it done.
//
// The page itself is open to everybody on the network: it holds nothing but its looks.
// Everything about the music needs a key, which a phone gets for a code (`RemotePairing`) and
// keeps in a cookie its scripts can't read. A page of somebody else's that sends requests here
// from the same phone is refused by the cookie's `SameSite`, by the `Origin` and by the
// content type, and one that found a way around our name by `RemoteReach.isOwnName`.
import Foundation

/// What the router needs to know of the phones; the model of the settings page knows it.
@MainActor
protocol RemoteDoorkeeping: AnyObject {
    var macName: String { get }
    /// `living-room-mac`, without `.local`.
    var hostName: String? { get }
    var port: Int { get }
    var allowsTailscale: Bool { get }
    /// Whether somebody has "Add a phone" open, so a code would be taken.
    var isAddingPhone: Bool { get }
    var blockedSeconds: Int? { get }
    /// The phone a key belongs to.
    func phone(withKey key: String) -> RemotePhone?
    func noteUse(of phone: UUID)
    /// - Returns: the new phone's key when the code was right.
    func pair(_ request: RemotePairRequest, browser: RemoteBrowser, known: RemotePhone?) -> RemotePairResult
    func setKey(_ playlist: Int64, on isOn: Bool, for phone: UUID)
}

struct RemotePairRequest: Decodable {
    /// Six digits, or the long one out of the picture.
    var code: String?
    var token: String?
    var hasTouch: Bool?
}

enum RemotePairResult: Equatable {
    /// `key` is `nil` for a phone that had one already.
    case welcome(key: String?)
    case refused(RemotePairing.Outcome)
}

@MainActor
final class RemoteRouter {
    static let cookie = "macamp_remote"
    static let api = "/api/v1/"

    private let deck: RemoteDeck
    private let news: RemoteNews
    private unowned let door: any RemoteDoorkeeping

    init(deck: RemoteDeck, news: RemoteNews, door: any RemoteDoorkeeping) {
        self.deck = deck
        self.news = news
        self.door = door
    }

    func respond(to request: HTTPRequestHead) async -> RemoteResponse {
        guard let host = request.header("Host"),
              RemoteReach.isOwnName(host, macName: door.hostName, tailscale: door.allowsTailscale)
        else { return .plain(421) }
        let path = request.path
        guard path.hasPrefix(Self.api) else { return await page(path, request) }
        let route = String(path.dropFirst(Self.api.count))
        switch request.method {
        case "GET": return await answer(route, request)
        case "POST":
            guard isOwnPage(request, host: host) else { return .plain(403) }
            return await take(route, request)
        default: return .plain(405)
        }
    }
}

// MARK: - The page

private extension RemoteRouter {
    func page(_ path: String, _ request: HTTPRequestHead) async -> RemoteResponse {
        guard request.method == "GET" else { return .plain(405) }
        if path == "/manifest.webmanifest" {
            return RemoteResponse(
                headers: ["Content-Type": "application/manifest+json", "Cache-Control": "no-cache"],
                body: .data(Data(RemotePage.manifest.utf8))
            )
        }
        guard let file = RemotePage.file(at: path) else { return .plain(404) }
        guard let data = await RemotePage.read(file) else { return .plain(404) }
        var headers = pageHeaders
        let mark = RemotePage.mark(of: data)
        headers["ETag"] = mark
        guard request.header("If-None-Match") != mark else { return RemoteResponse(status: 304, headers: headers) }
        headers["Content-Type"] = file.type
        return RemoteResponse(headers: headers, body: .data(data))
    }

    /// The page can load nothing but what comes from this Mac, and nobody can put it in a
    /// frame of theirs.
    var pageHeaders: [String: String] {
        let named = door.hostName.map { " http://\($0).local:\(door.port)" } ?? ""
        return [
            "Cache-Control": "no-cache",
            "Content-Security-Policy": "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; "
                + "font-src 'self'; manifest-src 'self'; connect-src 'self'\(named); "
                + "base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
            "X-Content-Type-Options": "nosniff",
            "X-Frame-Options": "DENY",
            "Referrer-Policy": "no-referrer",
        ]
    }

    func isOwnPage(_ request: HTTPRequestHead, host: String) -> Bool {
        guard request.header("Content-Type")?.lowercased().hasPrefix("application/json") == true else { return false }
        guard let origin = request.header("Origin") else { return true }
        return origin.lowercased() == "http://\(host.lowercased())"
    }
}

// MARK: - Questions

private extension RemoteRouter {
    func answer(_ route: String, _ request: HTTPRequestHead) async -> RemoteResponse {
        let language = RemoteLanguage(accepted: request.header("Accept-Language"))
        switch route {
        case "hello": return hello(request)
        case "words": return .json(RemoteWords.all(in: language, mac: door.macName))
        default: break
        }
        guard let phone = phone(of: request) else { return .plain(401) }
        door.noteUse(of: phone.id)
        switch route {
        case "events":
            return RemoteResponse(
                headers: ["Content-Type": "text/event-stream", "Cache-Control": "no-store"],
                body: .events(news.listen(phone.id))
            )
        case "state": return .json(deck.state)
        case "queue": return .json(deck.queue(in: language))
        case "cover", "wave": return await media(route, request.query)
        default: return await library(route, request.query, for: phone, in: language)
        }
    }

    func library(
        _ route: String, _ query: [String: String], for phone: RemotePhone, in language: RemoteLanguage
    ) async -> RemoteResponse {
        switch route {
        case "playlists":
            return await .json(deck.allPlaylists(
                keys: phone.keyPlaylists, song: query["song"].flatMap(Int64.init), in: language
            ))
        case "playlist":
            guard let id = query["id"].flatMap(Int64.init) else { return .plain(400) }
            return await .json(deck.songs(
                ofPlaylist: id, from: query["from"].flatMap(Int.init) ?? 0, in: language
            ))
        case "search": return await search(query["q"] ?? "", in: language)
        default: return .plain(404)
        }
    }

    /// The pictures, and the wave of the song that plays. `key` is that song's place in the
    /// queue, so a phone never shows the cover of one with the title of another.
    func media(_ route: String, _ query: [String: String]) async -> RemoteResponse {
        let key = query["key"].flatMap(UUID.init(uuidString:))
        if route == "wave" {
            guard let key else { return .plain(400) }
            return await .json(deck.wave(playing: key, count: 72))
        }
        if let key { return await .picture(deck.cover(playing: key)) }
        guard let song = query["song"].flatMap(Int64.init) else { return .plain(400) }
        return await .picture(deck.cover(ofSong: song))
    }

    func search(_ text: String, in language: RemoteLanguage) async -> RemoteResponse {
        let text = String(text.prefix(200))
        let found = await deck.search(text)
        let isLooking = !text.trimmingCharacters(in: .whitespaces).isEmpty
        return .json(RemoteFound(
            heading: isLooking
                ? SongListStrings.count(found.count, in: language.locale)
                : language.text(FavouritesStrings.title),
            songs: found.map(RemoteSong.init)
        ))
    }

    /// The only thing about this Mac a stranger is told: that MacAMP is here, and whether a
    /// code would help. The page also asks it whether it can be reached by the Mac's name.
    func hello(_ request: HTTPRequestHead) -> RemoteResponse {
        struct Hello: Encodable {
            let app = "MacAMP"
            let isPaired: Bool
            let takesCode: Bool
            let blockedSeconds: Int?
            /// The address that stays the same, when this one may not.
            let lastingAddress: String?
        }
        let known = phone(of: request)
        var response = RemoteResponse.json(Hello(
            isPaired: known != nil,
            takesCode: door.isAddingPhone,
            blockedSeconds: door.blockedSeconds,
            lastingAddress: door.hostName.map { "http://\($0).local:\(door.port)" }
        ))
        if let origin = request.header("Origin"), let host = URL(string: origin)?.host(),
           HostAddress(host) != nil, origin.hasSuffix(":\(door.port)")
        {
            response.headers["Access-Control-Allow-Origin"] = origin
        }
        if known != nil, let key = request.cookies[Self.cookie] {
            response.headers["Set-Cookie"] = Self.keep(key)
        }
        return response
    }

    func phone(of request: HTTPRequestHead) -> RemotePhone? {
        request.cookies[Self.cookie].flatMap(door.phone(withKey:))
    }
}

// MARK: - Requests to do something

private extension RemoteRouter {
    func take(_ route: String, _ request: HTTPRequestHead) async -> RemoteResponse {
        let known = phone(of: request)
        if route == "pair" { return pair(request, known: known) }
        guard let known else { return .plain(401) }
        guard route == "do" else { return .plain(404) }
        guard known.permissions.contains(.control) else { return .plain(403) }
        guard let command = try? RemoteJSON.decoder.decode(RemoteCommand.self, from: request.body) else {
            return .plain(400)
        }
        door.noteUse(of: known.id)
        if case let .key(playlist, isOn) = command {
            door.setKey(playlist, on: isOn, for: known.id)
            return .json([String: String]())
        }
        let isDone = await deck.perform(command)
        news.publishSoon()
        return .json([String: String](), status: isDone ? 200 : 409)
    }

    /// 400 days is as long as a browser keeps a cookie. Each visit begins them anew.
    static func keep(_ key: String) -> String {
        "\(cookie)=\(key); Path=/; Max-Age=34560000; HttpOnly; SameSite=Strict"
    }

    func pair(_ request: HTTPRequestHead, known: RemotePhone?) -> RemoteResponse {
        struct Refusal: Encodable {
            let reason: String
            var says: String?
            var seconds: Int?
        }
        guard let wanted = try? RemoteJSON.decoder.decode(RemotePairRequest.self, from: request.body) else {
            return .plain(400)
        }
        let browser = RemoteBrowser(
            userAgent: request.header("User-Agent") ?? "", hasTouch: wanted.hasTouch ?? false
        )
        switch door.pair(wanted, browser: browser, known: known) {
        case let .welcome(key):
            var response = RemoteResponse.json([String: String]())
            if let key { response.headers["Set-Cookie"] = Self.keep(key) }
            return response
        case let .refused(.wrong(tries)):
            let language = RemoteLanguage(accepted: request.header("Accept-Language"))
            let says = String(AttributedString(
                localized: RemoteStrings.wrongCode(triesLeft: tries).speaking(language.locale)
            ).inflected().characters)
            return .json(Refusal(reason: "wrong", says: says), status: 403)
        case let .refused(.blocked(seconds)):
            return .json(Refusal(reason: "blocked", seconds: seconds), status: 429)
        case .refused:
            return .json(Refusal(reason: "closed"), status: 410)
        }
    }
}

// MARK: - Answers

private extension RemoteResponse {
    static func plain(_ status: Int) -> RemoteResponse {
        RemoteResponse(status: status, headers: ["Cache-Control": "no-store"])
    }

    /// `nil` is something that isn't there.
    static func json(_ value: (some Encodable)?, status: Int = 200) -> RemoteResponse {
        guard let value, let data = try? RemoteJSON.encoder.encode(value) else { return .plain(404) }
        return RemoteResponse(
            status: status,
            headers: ["Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store"],
            body: .data(data)
        )
    }

    static func picture(_ data: Data?) -> RemoteResponse {
        guard let data else { return .plain(404) }
        return RemoteResponse(
            headers: ["Content-Type": "image/jpeg", "Cache-Control": "private, max-age=3600"],
            body: .data(data)
        )
    }
}

extension HTTPRequestHead {
    var query: [String: String] {
        let items = URLComponents(string: target)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }) { first, _ in first }
    }

    var cookies: [String: String] {
        let pairs = (header("Cookie") ?? "").split(separator: ";").compactMap { part -> (String, String)? in
            let sides = part.split(separator: "=", maxSplits: 1)
            guard sides.count == 2 else { return nil }
            return (sides[0].trimmingCharacters(in: .whitespaces), String(sides[1]))
        }
        return Dictionary(pairs) { first, _ in first }
    }
}
