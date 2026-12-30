import Foundation
@testable import MacAMP
import Testing

@Suite("Phone remote: who gets what", .serialized)
@MainActor
struct RemoteRouterTests {
    private let fixture: RemoteFixture
    private let door = FakeDoor()
    private let router: RemoteRouter

    init() async throws {
        fixture = try await RemoteFixture()
        router = RemoteRouter(deck: fixture.deck, news: RemoteNews(deck: fixture.deck), door: door)
    }

    private func ask(
        _ target: String, _ method: String = "GET", headers: [String: String] = [:], body: String = "",
        key: String? = nil
    ) async -> RemoteResponse {
        var all = ["Host": "192.168.1.20:46115"]
        if let key { all["Cookie"] = "other=1; macamp_remote=\(key)" }
        if method == "POST" { all["Content-Type"] = "application/json" }
        all.merge(headers) { _, new in new }
        return await router.respond(to: HTTPRequestHead(
            method: method,
            target: target,
            headers: all,
            body: Data(body.utf8)
        ))
    }

    private func press(_ body: String, headers: [String: String] = [:], key: String? = FakeDoor.key) async -> Int {
        await ask("/api/v1/do", "POST", headers: headers, body: body, key: key).status
    }

    // MARK: - The key

    @Test("without a key a stranger learns nothing about the music and can press nothing", arguments: [
        "state", "queue", "playlists", "playlist?id=1", "search?q=a", "cover?song=1", "wave?key=x", "events",
    ])
    func stranger(_ what: String) async {
        for key in [nil, "", "a-wrong-one"] {
            let answer = await ask("/api/v1/\(what)", key: key)
            #expect(answer.status == 401)
            #expect(answer.data.isEmpty)
        }
        #expect(await press(#"{"do":"next"}"#, key: nil) == 401)
        #expect(door.uses == 0)
    }

    @Test("with its key a phone gets the state and may press keys")
    func known() async {
        let state = await ask("/api/v1/state", key: FakeDoor.key)
        #expect(state.status == 200)
        #expect(state.json["isPlaying"] as? Bool == false)
        #expect(await press(#"{"do":"volume","to":30}"#) == 200)
        #expect(fixture.environment.player.volume == 0.3)
        #expect(await press(#"{"do":"format"}"#) == 400)
        #expect(await press(#"{"do":"add","song":99,"playlist":99}"#) == 409)
        #expect(door.uses > 0)
    }

    @Test("a phone that may not control doesn't")
    func permission() async {
        door.known = FakeDoor.phone(permissions: [])
        #expect(await press(#"{"do":"volume","to":30}"#) == 403)
        #expect(await ask("/api/v1/state", key: FakeDoor.key).status == 200)
    }

    @Test("a phone that was removed is a stranger at once")
    func removed() async {
        #expect(await ask("/api/v1/state", key: FakeDoor.key).status == 200)
        door.known = nil
        #expect(await ask("/api/v1/state", key: FakeDoor.key).status == 401)
    }

    // MARK: - Other people's pages

    @Test("a page of somebody else's can press nothing, even in the browser of a known phone")
    func otherPages() async {
        let press = #"{"do":"next"}"#
        #expect(await self.press(press, headers: ["Origin": "http://evil.example.com"]) == 403)
        #expect(await self.press(press, headers: ["Origin": "null"]) == 403)
        #expect(await self.press(press, headers: ["Origin": "http://192.168.1.20:8080"]) == 403)
        // What a plain form can send.
        for type in ["text/plain", "application/x-www-form-urlencoded", "multipart/form-data", ""] {
            #expect(await self.press(press, headers: ["Content-Type": type]) == 403)
        }
        #expect(await self.press(press, headers: ["Origin": "http://192.168.1.20:46115"]) == 200)
    }

    @Test("a name on the internet that points here gets no answer at all")
    func otherNames() async {
        for path in ["/", "/api/v1/hello", "/api/v1/state"] {
            #expect(await ask(path, headers: ["Host": "evil.example.com:46115"], key: FakeDoor.key).status == 421)
        }
        #expect(await ask("/api/v1/hello", headers: ["Host": "mac.tail1.ts.net:46115"]).status == 421)
        door.allowsTailscale = true
        #expect(await ask("/api/v1/hello", headers: ["Host": "mac.tail1.ts.net:46115"]).status == 200)
    }

    // MARK: - The page

    @Test("the page comes to everybody, with nothing in it that isn't its own")
    func page() async throws {
        let page = await ask("/")
        #expect(page.status == 200)
        #expect(page.data.words.contains("/remote.js"))
        let policy = try #require(page.headers["Content-Security-Policy"])
        #expect(policy.contains("default-src 'none'") && policy.contains("frame-ancestors 'none'"))
        #expect(!policy.contains("unsafe"))
        #expect(page.headers["X-Content-Type-Options"] == "nosniff")
        let again = await ask("/", headers: ["If-None-Match": page.headers["ETag"] ?? ""])
        #expect(again.status == 304 && again.data.isEmpty)
        #expect(await ask("/manifest.webmanifest").json["name"] as? String == "MacAMP")
    }

    @Test("no other file of this Mac can be asked for", arguments: [
        "/../Info.plist", "/%2e%2e/Info.plist", "/Remote/index.html", "/etc/passwd", "//etc/passwd", "/remote.js/",
        "/Assets.car",
    ])
    func otherFiles(_ path: String) async {
        #expect(await ask(path, key: FakeDoor.key).status == 404)
    }

    @Test("only asking and telling are known")
    func methods() async {
        #expect(await ask("/", "POST").status == 405)
        #expect(await ask("/api/v1/state", "DELETE", key: FakeDoor.key).status == 405)
        #expect(await ask("/api/v1/nothing", key: FakeDoor.key).status == 404)
        #expect(await ask("/api/v1/state", "POST", key: FakeDoor.key).status == 404)
    }

    // MARK: - A new phone

    @Test("a stranger is told that MacAMP is here and whether a code would help, no more")
    func hello() async {
        door.isAddingPhone = true
        let hello = await ask("/api/v1/hello")
        #expect(Set(hello.json.keys) == ["app", "isPaired", "takesCode", "lastingAddress"])
        #expect(hello.json["isPaired"] as? Bool == false)
        #expect(hello.json["takesCode"] as? Bool == true)
        #expect(hello.headers["Set-Cookie"] == nil)
        door.blockedSeconds = 120
        #expect(await ask("/api/v1/hello").json["blockedSeconds"] as? Int == 120)
        let known = await ask("/api/v1/hello", key: FakeDoor.key)
        #expect(known.json["isPaired"] as? Bool == true)
        #expect(known.headers["Set-Cookie"]?.contains("macamp_remote=the-key") == true)
    }

    @Test("the right code gets a key that no script can read and no other page can use")
    func welcome() async throws {
        door.result = .welcome(key: "new-key")
        let answer = await ask(
            "/api/v1/pair", "POST", headers: ["User-Agent": "Mozilla/5.0 (iPhone) Safari"], body: #"{"code":"123456"}"#
        )
        #expect(answer.status == 200)
        let cookie = try #require(answer.headers["Set-Cookie"])
        #expect(cookie.hasPrefix("macamp_remote=new-key;"))
        #expect(cookie.contains("HttpOnly") && cookie.contains("SameSite=Strict"))
        #expect(!answer.data.words.contains("new-key"))
        #expect(door.asked.first?.request.code == "123456")
        #expect(door.asked.first?.browser.kind == .iPhone)
    }

    @Test("a wrong code is answered in the phone's language")
    func refused() async {
        func pair(_ language: String = "en") async -> RemoteResponse {
            await ask("/api/v1/pair", "POST", headers: ["Accept-Language": language], body: #"{"code":"1"}"#)
        }
        door.result = .refused(.wrong(triesLeft: 1))
        let one = await pair()
        #expect(one.status == 403)
        #expect(one.json["says"] as? String == "That isn’t the code. 1 try left.")
        door.result = .refused(.wrong(triesLeft: 3))
        #expect(await pair().json["says"] as? String == "That isn’t the code. 3 tries left.")
        #expect(await pair("de-AT,de;q=0.9")
            .json["says"] as? String == "Das ist nicht der Code. Verbleibende Versuche: 3.")
        door.result = .refused(.blocked(seconds: 200))
        #expect(await pair().status == 429)
        door.result = .refused(.closed)
        #expect(await pair().status == 410)
        #expect(await ask("/api/v1/pair", "POST", body: "nonsense").status == 400)
    }

    @Test("the page may ask from the address in the picture whether the Mac's name works, too")
    func lastingAddress() async {
        let hello = await ask("/api/v1/hello", headers: ["Origin": "http://192.168.1.20:46115"])
        #expect(hello.json["lastingAddress"] as? String == "http://living-room-mac.local:46115")
        #expect(hello.headers["Access-Control-Allow-Origin"] == "http://192.168.1.20:46115")
        let other = await ask("/api/v1/hello", headers: ["Origin": "http://evil.example.com:46115"])
        #expect(other.headers["Access-Control-Allow-Origin"] == nil)
    }

    // MARK: - The library

    @Test("playlists come with their songs, and long ones in pieces")
    func playlists() async {
        let lists = await ask("/api/v1/playlists?song=\(fixture.songs[0])", key: FakeDoor.key).list
        #expect(lists.map { $0["name"] as? String } == ["First", "Second"])
        #expect(lists.map { $0["hasSong"] as? Bool } == [true, false])
        #expect(lists.first?["length"] as? String == "3 songs, 3m")
        #expect((lists.first?["colours"] as? [String])?.allSatisfy { $0.hasPrefix("#") && $0.count == 7 } == true)

        let one = await ask("/api/v1/playlist?id=\(fixture.first)&from=1", key: FakeDoor.key).json
        #expect((one["songs"] as? [[String: Any]])?.map { $0["title"] as? String } == ["Beta", "Gamma"])
        #expect(one["next"] == nil)
        #expect(await ask("/api/v1/playlist?id=999", key: FakeDoor.key).status == 404)
        #expect(await ask("/api/v1/playlist", key: FakeDoor.key).status == 400)
    }

    @Test("a search says what it found")
    func search() async {
        let found = await ask("/api/v1/search?q=gam", key: FakeDoor.key).json
        #expect(found["heading"] as? String == "1 song")
        #expect((found["songs"] as? [[String: Any]])?.first?["title"] as? String == "Gamma")
        let nothing = await ask("/api/v1/search?q=%20", key: FakeDoor.key).json
        #expect(nothing["heading"] as? String == "Favourites")
    }

    @Test("which playlists have a key is the phone's own business")
    func quickKeys() async {
        #expect(await press(#"{"do":"key","playlist":7,"on":true}"#) == 200)
        #expect(door.keys == [7: true])
    }
}
