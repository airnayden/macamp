// RemotePairing — the code a new phone needs, and how often it may be guessed.
//
// There is a code only while "Add a phone" is open on the Mac, for five minutes and for one
// phone. A code of six digits holds because it can be tried five times, not a million.
import Foundation

struct RemotePairing {
    struct Offer: Equatable {
        /// Six digits, to type.
        let code: String
        /// The same permission for the camera; nobody types this one, so it is long.
        let token: String
        let ends: Date
    }

    enum Outcome: Equatable {
        case accepted
        case wrong(triesLeft: Int)
        case blocked(seconds: Int)
        /// "Add a phone" is not open, or its five minutes are over.
        case closed
    }

    static let codeLasts: TimeInterval = 5 * 60
    static let blockLasts: TimeInterval = 5 * 60
    static let triesAllowed = 5

    private(set) var offer: Offer?
    private var wrongCodes = 0
    private var blockedUntil: Date?

    /// Makes a new code. Whoever sits at the Mac asked for it, so earlier guesses are
    /// forgiven.
    @discardableResult
    mutating func open(at now: Date) -> Offer {
        let offer = Offer(
            code: String(format: "%06d", Int.random(in: 0 ..< 1_000_000)),
            token: RemoteKey.random(bytes: 16),
            ends: now.addingTimeInterval(Self.codeLasts)
        )
        self.offer = offer
        wrongCodes = 0
        blockedUntil = nil
        return offer
    }

    /// Ends the offer. A block outlasts it, up to the next code.
    mutating func close() {
        offer = nil
    }

    mutating func redeem(code: String, at now: Date) -> Outcome {
        if let seconds = blockedSeconds(at: now) { return .blocked(seconds: seconds) }
        guard let offer = current(at: now) else { return .closed }
        guard code == offer.code else {
            wrongCodes += 1
            guard wrongCodes >= Self.triesAllowed else { return .wrong(triesLeft: Self.triesAllowed - wrongCodes) }
            blockedUntil = now.addingTimeInterval(Self.blockLasts)
            self.offer = nil
            return .blocked(seconds: Int(Self.blockLasts))
        }
        self.offer = nil
        return .accepted
    }

    /// Out of the picture. Nobody guesses 128 bits, so a wrong one is an old one.
    mutating func redeem(token: String, at now: Date) -> Outcome {
        guard let offer = current(at: now), token == offer.token else { return .closed }
        self.offer = nil
        return .accepted
    }

    func current(at now: Date) -> Offer? {
        offer.flatMap { now < $0.ends ? $0 : nil }
    }

    /// `nil` while codes may be tried.
    func blockedSeconds(at now: Date) -> Int? {
        guard let blockedUntil, now < blockedUntil else { return nil }
        return Int(blockedUntil.timeIntervalSince(now).rounded(.up))
    }
}
