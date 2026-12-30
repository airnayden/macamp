// RemotePhone — a phone that may use the remote, and the key it does so with.
import CryptoKit
import Foundation

struct RemotePhone: Codable, Identifiable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case iPhone, iPad, android, mac, windows, linux, other
    }

    /// What it may do. Each phone has its own set, so that one that may also listen or fetch
    /// files can be told apart from one that may only press keys.
    enum Permission: String, Codable {
        case control
    }

    let id: UUID
    let kind: Kind
    /// `Safari`, or `nil` for one MacAMP doesn't know.
    let browser: String?
    /// Tells two of the same kind apart: 1, 2, …
    let number: Int
    /// Never the key itself, so nobody can use the remote with what is written down here.
    let keyHash: String
    let added: Date
    var lastUse: Date
    var permissions: Set<Permission>
    /// The playlists on its keys, in their order. Empty until somebody chose some.
    var keyPlaylists: [Int64]
}

enum RemoteKey {
    /// Random and safe in an address and in a cookie.
    static func random(bytes count: Int = 32) -> String {
        var generator = SystemRandomNumberGenerator()
        let bytes = (0 ..< count).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// The keys are 256 random bits, so there is nothing to guess and one round is enough.
    static func hash(_ key: String) -> String {
        SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// What a browser says it is.
struct RemoteBrowser: Equatable {
    let kind: RemotePhone.Kind
    let name: String?

    /// - Parameter hasTouch: an iPad says it is a Mac, and gives itself away by this.
    init(userAgent: String, hasTouch: Bool) {
        func says(_ word: String) -> Bool {
            userAgent.localizedCaseInsensitiveContains(word)
        }
        kind = if says("iPhone") || says("iPod") {
            .iPhone
        } else if says("iPad") || (says("Macintosh") && hasTouch) {
            .iPad
        } else if says("Android") {
            .android
        } else if says("Macintosh") {
            .mac
        } else if says("Windows") {
            .windows
        } else if says("Linux") || says("CrOS") {
            .linux
        } else {
            .other
        }
        // Nearly all of them also say Safari, and most of them Chrome.
        let known = [
            ("EdgiOS", "Edge"), ("Edg", "Edge"), ("SamsungBrowser", "Samsung Internet"), ("OPR/", "Opera"),
            ("OPiOS", "Opera"), ("FxiOS", "Firefox"), ("Firefox", "Firefox"), ("CriOS", "Chrome"),
            ("Chrome", "Chrome"), ("Safari", "Safari"),
        ]
        name = known.first { says($0.0) }?.1
    }
}
