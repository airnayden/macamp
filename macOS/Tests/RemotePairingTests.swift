import Foundation
@testable import MacAMP
import Testing

@Suite("Phone remote: the code, and the phones")
struct RemotePairingTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    private func wrong(_ code: String) -> String {
        String(format: "%06d", ((Int(code) ?? 0) + 1) % 1_000_000)
    }

    @Test("the right code is good for one phone")
    func once() {
        var pairing = RemotePairing()
        let offer = pairing.open(at: start)
        #expect(offer.code.count == 6 && offer.code.allSatisfy(\.isNumber))
        #expect(pairing.redeem(code: offer.code, at: start) == .accepted)
        #expect(pairing.redeem(code: offer.code, at: start) == .closed)
        #expect(pairing.redeem(token: offer.token, at: start) == .closed)
    }

    @Test("there is no code before anybody asked for one, after five minutes, and after the window closed")
    func closed() {
        var pairing = RemotePairing()
        #expect(pairing.redeem(code: "000000", at: start) == .closed)
        let offer = pairing.open(at: start)
        #expect(pairing.current(at: start + 299) == offer)
        #expect(pairing.current(at: start + 300) == nil)
        #expect(pairing.redeem(code: offer.code, at: start + 300) == .closed)
        let next = pairing.open(at: start)
        pairing.close()
        #expect(pairing.redeem(code: next.code, at: start) == .closed)
        #expect(pairing.redeem(token: next.token, at: start) == .closed)
    }

    @Test("after five wrong codes not even the right one helps, until a new one is made")
    func blocked() {
        var pairing = RemotePairing()
        let offer = pairing.open(at: start)
        for left in [4, 3, 2, 1] {
            #expect(pairing.redeem(code: wrong(offer.code), at: start) == .wrong(triesLeft: left))
        }
        #expect(pairing.redeem(code: wrong(offer.code), at: start) == .blocked(seconds: 300))
        #expect(pairing.redeem(code: offer.code, at: start + 10) == .blocked(seconds: 290))
        #expect(pairing.blockedSeconds(at: start + 299.5) == 1)
        #expect(pairing.blockedSeconds(at: start + 300) == nil)
        #expect(pairing.redeem(code: offer.code, at: start + 301) == .closed)

        let next = pairing.open(at: start + 20)
        #expect(pairing.blockedSeconds(at: start + 20) == nil)
        #expect(pairing.redeem(code: next.code, at: start + 21) == .accepted)
    }

    @Test("closing the window doesn't end a block")
    func blockOutlastsTheWindow() {
        var pairing = RemotePairing()
        let offer = pairing.open(at: start)
        for _ in 0 ..< RemotePairing.triesAllowed {
            _ = pairing.redeem(code: wrong(offer.code), at: start)
        }
        pairing.close()
        #expect(pairing.blockedSeconds(at: start + 1) == 299)
    }

    @Test("the picture's token works once, and a wrong one costs no try")
    func token() {
        var pairing = RemotePairing()
        let offer = pairing.open(at: start)
        #expect(offer.token.count >= 21)
        for _ in 0 ..< 10 {
            #expect(pairing.redeem(token: "an-old-one", at: start) == .closed)
        }
        #expect(pairing.redeem(token: offer.token, at: start) == .accepted)
    }

    @Test("keys are long, never the same, and safe in a cookie and an address")
    func keys() {
        let keys = (0 ..< 200).map { _ in RemoteKey.random() }
        #expect(Set(keys).count == keys.count)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        #expect(keys.allSatisfy { $0.count == 43 && $0.unicodeScalars.allSatisfy(allowed.contains) })
        #expect(RemoteKey.hash("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    @Test("a phone is called what its browser says it is")
    func browsers() {
        func browser(_ agent: String, touch: Bool = false) -> RemoteBrowser {
            RemoteBrowser(userAgent: agent, hasTouch: touch)
        }
        let safari = "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0"
        let iPhone =
            browser("Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) \(safari) Mobile/15E148 Safari/604.1")
        #expect(iPhone.kind == .iPhone && iPhone.name == "Safari")
        let desktop = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) \(safari) Safari/605.1.15"
        #expect(browser(desktop, touch: true).kind == .iPad)
        #expect(browser(desktop).kind == .mac)
        let pixel =
            browser("Mozilla/5.0 (Linux; Android 16; K) AppleWebKit/537.36 Chrome/143.0.0.0 Mobile Safari/537.36")
        #expect(pixel.kind == .android && pixel.name == "Chrome")
        let galaxy = browser("Mozilla/5.0 (Linux; Android 16; K) SamsungBrowser/29.0 Chrome/136.0 Mobile Safari/537.36")
        #expect(galaxy.name == "Samsung Internet")
        let edge = browser("Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/143.0.0.0 Safari/537.36 Edg/143.0.0.0")
        #expect(edge.kind == .windows && edge.name == "Edge")
        #expect(browser("Mozilla/5.0 (X11; Linux x86_64; rv:145.0) Gecko/20100101 Firefox/145.0").name == "Firefox")
        let unknown = browser("")
        #expect(unknown.kind == .other && unknown.name == nil)
    }
}
