// HostAddress — an IP address, and the networks this Mac is on.
import Foundation
import Network

struct HostAddress: Hashable {
    /// Four for IPv4, sixteen for IPv6. IPv4 written as IPv6 (`::ffff:1.2.3.4`), which is
    /// what a listener on both reports, is taken for the IPv4 it is.
    let bytes: [UInt8]

    init(bytes: [UInt8]) {
        let isMapped = bytes.count == 16 && bytes.prefix(12) == [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xFF, 0xFF]
        self.bytes = isMapped ? Array(bytes.suffix(4)) : bytes
    }

    /// - Parameter text: as in an address line, with or without `[…]` and a `%en0` behind it.
    init?(_ text: String) {
        let bare = text.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
            .split(separator: "%", maxSplits: 1).first.map(String.init) ?? ""
        if let four = IPv4Address(bare), bare.split(separator: ".").count == 4 {
            self.init(bytes: Array(four.rawValue))
        } else if let six = IPv6Address(bare) {
            self.init(bytes: Array(six.rawValue))
        } else {
            return nil
        }
    }

    init?(_ endpoint: NWEndpoint?) {
        guard case let .hostPort(host, _) = endpoint else { return nil }
        switch host {
        case let .ipv4(address): self.init(bytes: Array(address.rawValue))
        case let .ipv6(address): self.init(bytes: Array(address.rawValue))
        default: return nil
        }
    }

    var isIPv4: Bool {
        bytes.count == 4
    }

    var isLoopback: Bool {
        isIPv4 ? bytes[0] == 127 : bytes == [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]
    }

    /// Only ever handed out inside a home or an office, never on the internet.
    var isPrivate: Bool {
        if isIPv4 {
            return bytes[0] == 10
                || (bytes[0] == 172 && (16 ... 31).contains(bytes[1]))
                || (bytes[0] == 192 && bytes[1] == 168)
                || (bytes[0] == 169 && bytes[1] == 254)
        }
        return bytes[0] & 0xFE == 0xFC || (bytes[0] == 0xFE && bytes[1] & 0xC0 == 0x80)
    }

    /// Tailscale gives out 100.64.0.0/10 and fd7a:115c:a1e0::/48.
    var isTailscale: Bool {
        isIPv4
            ? bytes[0] == 100 && (64 ... 127).contains(bytes[1])
            : bytes.starts(with: [0xFD, 0x7A, 0x11, 0x5C, 0xA1, 0xE0])
    }

    /// Whether the first `length` bits are the same.
    func shares(_ length: Int, bitsWith other: HostAddress) -> Bool {
        guard bytes.count == other.bytes.count, (0 ... bytes.count * 8).contains(length) else { return false }
        let whole = length / 8
        guard bytes.prefix(whole) == other.bytes.prefix(whole) else { return false }
        let rest = length % 8
        guard rest > 0 else { return true }
        let mask = UInt8(truncatingIfNeeded: 0xFF << (8 - rest))
        return bytes[whole] & mask == other.bytes[whole] & mask
    }
}

extension HostAddress: CustomStringConvertible {
    var description: String {
        if isIPv4 { return bytes.map(String.init).joined(separator: ".") }
        return IPv6Address(Data(bytes)).map { "\($0)" } ?? ""
    }
}

/// One address of this Mac.
struct NetworkPlace: Hashable {
    /// `en0`, `utun4`.
    let interface: String
    let address: HostAddress
    /// How many of its bits name the network.
    let networkBits: Int

    /// A private connection laid through another one, such as Tailscale's.
    var isTunnel: Bool {
        ["utun", "ipsec", "ppp", "tun", "tap", "gif", "stf"].contains { interface.hasPrefix($0) }
    }

    /// Every address this Mac has at the moment.
    static func current() -> [NetworkPlace] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return [] }
        defer { freeifaddrs(first) }
        return sequence(first: first) { $0?.pointee.ifa_next }.compactMap { entry in
            guard let entry = entry?.pointee, entry.ifa_flags & UInt32(IFF_UP) != 0,
                  let address = bytes(of: entry.ifa_addr)
            else { return nil }
            let mask = bytes(of: entry.ifa_netmask) ?? []
            return NetworkPlace(
                interface: String(cString: entry.ifa_name),
                address: HostAddress(bytes: address),
                networkBits: mask.reduce(0) { $0 + $1.nonzeroBitCount }
            )
        }
    }

    private static func bytes(of address: UnsafeMutablePointer<sockaddr>?) -> [UInt8]? {
        guard let address else { return nil }
        switch Int32(address.pointee.sa_family) {
        case AF_INET:
            return address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                withUnsafeBytes(of: $0.pointee.sin_addr) { Array($0) }
            }
        case AF_INET6:
            return address.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) {
                withUnsafeBytes(of: $0.pointee.sin6_addr) { Array($0) }
            }
        default:
            return nil
        }
    }
}
