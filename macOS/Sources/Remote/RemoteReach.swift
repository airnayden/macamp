// RemoteReach — from where the phone remote may be used, and under which addresses.
import Foundation
import SystemConfiguration

enum RemoteReach {
    /// Whether somebody at `remote` may talk to this Mac at all. A code is still needed.
    ///
    /// The page is not encrypted, so it stays where it was meant for: on the network the Mac
    /// itself is on. A network that is tunnelled to the Mac from elsewhere does not count,
    /// except Tailscale's, which encrypts it, and that only when it was asked for.
    ///
    /// - Parameters:
    ///   - local: the address of this Mac that was called; `nil` when that is not known.
    ///   - places: every address of this Mac.
    static func allows(
        _ remote: HostAddress,
        at local: HostAddress?,
        places: [NetworkPlace],
        tailscale: Bool
    ) -> Bool {
        if remote.isLoopback { return true }
        // This Mac calling itself by its own address.
        if places.contains(where: { $0.address == remote }) { return true }
        if remote.isTailscale || local?.isTailscale == true { return tailscale }
        if let local, places.contains(where: { $0.address == local && $0.isTunnel }) { return false }
        if remote.isPrivate { return true }
        // With IPv6 the phone in the next room has an address of the internet, too. What gives
        // it away as a neighbour is that the front half of it is the Mac's own.
        return places.contains { place in
            !place.isTunnel && place.networkBits > 0 && place.address.shares(place.networkBits, bitsWith: remote)
        }
    }

    /// Whether a browser may ask for this Mac by that name. A page on the internet can point
    /// a name of its own at an address in the home; by an address, or by the Mac's own name,
    /// it can't.
    ///
    /// - Parameter host: the `Host` a browser sent, with or without a port.
    static func isOwnName(_ host: String, macName: String?, tailscale: Bool) -> Bool {
        let name = withoutPort(host).lowercased()
        if name == "localhost" || HostAddress(name) != nil { return true }
        if tailscale, name.hasSuffix(".ts.net") { return true }
        guard let own = macName?.lowercased(), !own.isEmpty else { return false }
        return name == own || name == "\(own).local"
    }

    static func withoutPort(_ host: String) -> String {
        if host.hasPrefix("[") { return host.split(separator: "]").first.map { "\($0)]" } ?? host }
        return host.split(separator: ":", maxSplits: 1).first.map(String.init) ?? host
    }
}

/// Where a phone finds this Mac.
struct RemoteAddresses: Equatable {
    /// `living-room-mac.local`. Stays the same when the router hands out new addresses, but
    /// older Android phones can't find it.
    var name: String?
    /// `192.168.1.20`. Every phone finds this one, for as long as it lasts.
    var number: String?
    /// The Mac's address in Tailscale's network, while it is connected to that.
    var tailscale: String?

    var isOnNetwork: Bool {
        number != nil
    }

    /// Where a phone will be used, since a phone gets one address and stays with it.
    enum Place: Hashable {
        case home, away
    }

    /// What somebody types into a browser: `living-room-mac.local:46115`.
    func typed(for place: Place, port: Int) -> String? {
        (place == .away ? tailscale : name ?? number).map { "\($0):\(port)" }
    }

    /// The same by its number, for a phone that can't find the name.
    func typedByNumber(for place: Place, port: Int) -> String? {
        guard place == .home, name != nil else { return nil }
        return number.map { "\($0):\(port)" }
    }

    /// What is in the picture for the camera. The part behind `#` stays on the phone and is
    /// sent by the page itself, so it isn't in anybody's list of visited addresses.
    func scanned(for place: Place, port: Int, token: String) -> String? {
        (place == .away ? tailscale : number ?? name).map { "http://\($0):\(port)/#t=\(token)" }
    }

    static func current(places: [NetworkPlace] = NetworkPlace.current()) -> RemoteAddresses {
        let own = SCDynamicStoreCopyLocalHostName(nil) as String?
        return RemoteAddresses(name: own.map { "\($0.lowercased()).local" }, places: places)
    }

    init(name: String?, places: [NetworkPlace]) {
        self.name = name
        let four = places.filter(\.address.isIPv4)
        // `en0` before `en7`: on a laptop that is the Wi-Fi.
        number = four
            .filter { !$0.isTunnel && $0.interface.hasPrefix("en") && !$0.address.isSelfAssigned }
            .min { $0.interface.localizedStandardCompare($1.interface) == .orderedAscending }?
            .address.description
        tailscale = four.first { $0.isTunnel && $0.address.isTailscale }?.address.description
    }
}

private extension HostAddress {
    /// 169.254.x.x: what a Mac gives itself when no router answers.
    var isSelfAssigned: Bool {
        isIPv4 && bytes[0] == 169 && bytes[1] == 254
    }
}
