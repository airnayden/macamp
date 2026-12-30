import Foundation
@testable import MacAMP
import Testing

@Suite("Phone remote: who may come in, and under which address")
struct RemoteReachTests {
    private static func place(_ interface: String, _ address: String, _ bits: Int) -> NetworkPlace {
        NetworkPlace(interface: interface, address: HostAddress(address) ?? HostAddress(bytes: []), networkBits: bits)
    }

    private let wifi = Self.place("en0", "192.168.1.20", 24)
    private let wifi6 = Self.place("en0", "2a01:4f8:1:2::20", 64)
    private let tailscale = Self.place("utun4", "100.90.1.2", 32)
    private let office = Self.place("utun6", "10.8.0.5", 24)

    private func allows(_ remote: String, at local: String?, tailscale isAllowed: Bool = false) throws -> Bool {
        let remote = try #require(HostAddress(remote))
        return RemoteReach.allows(
            remote, at: local.flatMap(HostAddress.init), places: [wifi, wifi6, tailscale, office], tailscale: isAllowed
        )
    }

    @Test("a phone on the same Wi-Fi may, somebody on the internet may not")
    func home() throws {
        #expect(try allows("192.168.1.44", at: "192.168.1.20"))
        #expect(try allows("127.0.0.1", at: "127.0.0.1"))
        #expect(try allows("fe80::1%en0", at: "fe80::2"))
        #expect(try !allows("8.8.8.8", at: "192.168.1.20"))
        #expect(try !allows("8.8.8.8", at: nil))
    }

    @Test("with IPv6 only a neighbour may, told by the front half of the address")
    func neighbours() throws {
        #expect(try allows("2a01:4f8:1:2::99", at: "2a01:4f8:1:2::20"))
        #expect(try !allows("2a01:4f8:1:3::99", at: "2a01:4f8:1:2::20"))
        #expect(try !allows("2606:4700::1111", at: "2a01:4f8:1:2::20"))
    }

    @Test("Tailscale only when it was asked for, and no other tunnel ever")
    func tunnels() throws {
        #expect(try !allows("100.101.5.6", at: "100.90.1.2"))
        #expect(try allows("100.101.5.6", at: "100.90.1.2", tailscale: true))
        #expect(try !allows("fd7a:115c:a1e0::5", at: "fd7a:115c:a1e0::1"))
        #expect(try allows("fd7a:115c:a1e0::5", at: "fd7a:115c:a1e0::1", tailscale: true))
        #expect(try !allows("10.8.0.9", at: "10.8.0.5"))
        #expect(try !allows("10.8.0.9", at: "10.8.0.5", tailscale: true))
        // This Mac itself, by that address.
        #expect(try allows("10.8.0.5", at: "10.8.0.5"))
    }

    @Test("an IPv4 address written as IPv6 is the IPv4 address", arguments: [
        ("::ffff:192.168.1.44", "192.168.1.44"), ("[fe80::1%en0]", "fe80::1"), ("127.0.0.1", "127.0.0.1"),
    ])
    func written(_ text: String, _ plain: String) {
        #expect(HostAddress(text)?.description == plain)
    }

    @Test("what is no address is none", arguments: ["", "living-room-mac", "1.2.3", "256.1.1.1", "macamp.example.com"])
    func noAddress(_ text: String) {
        #expect(HostAddress(text) == nil)
    }

    @Test("a browser may ask by an address or by the Mac's own name, and by no other")
    func names() {
        func isOwn(_ host: String, tailscale: Bool = false) -> Bool {
            RemoteReach.isOwnName(host, macName: "living-room-mac", tailscale: tailscale)
        }
        for host in [
            "192.168.1.20:46115",
            "[fe80::1]:46115",
            "localhost",
            "Living-Room-Mac.local:46115",
            "living-room-mac",
        ] {
            #expect(isOwn(host), "\(host)")
        }
        // A name on the internet that points at this Mac is how a page there would try.
        for host in ["evil.example.com:46115", "living-room-mac.local.evil.com", "", "192.168.1.20.nip.io"] {
            #expect(!isOwn(host), "\(host)")
        }
        #expect(!isOwn("mac.tail1234.ts.net"))
        #expect(isOwn("mac.tail1234.ts.net", tailscale: true))
        #expect(!RemoteReach.isOwnName("anything.local", macName: nil, tailscale: false))
    }

    @Test("the address of the Wi-Fi is the one shown, not one of a cable box or a tunnel")
    func shown() throws {
        let cable = try NetworkPlace(interface: "en7", address: #require(HostAddress("192.168.9.9")), networkBits: 24)
        let lonely = try NetworkPlace(interface: "en0", address: #require(HostAddress("169.254.3.4")), networkBits: 16)
        let home = RemoteAddresses(name: "living-room-mac.local", places: [office, cable, tailscale, wifi6, wifi])
        #expect(home.number == "192.168.1.20")
        #expect(home.tailscale == "100.90.1.2")
        #expect(home.isOnNetwork)
        #expect(home.typed(for: .home, port: 46115) == "living-room-mac.local:46115")
        #expect(home.typedByNumber(for: .home, port: 46115) == "192.168.1.20:46115")
        #expect(home.scanned(for: .home, port: 46115, token: "abc") == "http://192.168.1.20:46115/#t=abc")
        #expect(home.typed(for: .away, port: 46115) == "100.90.1.2:46115")
        #expect(home.typedByNumber(for: .away, port: 46115) == nil)
        #expect(home.scanned(for: .away, port: 46115, token: "abc") == "http://100.90.1.2:46115/#t=abc")

        let alone = RemoteAddresses(name: "living-room-mac.local", places: [lonely, office])
        #expect(!alone.isOnNetwork)
        #expect(alone.typed(for: .away, port: 46115) == nil)
    }
}
