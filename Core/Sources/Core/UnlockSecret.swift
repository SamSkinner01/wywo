import CryptoKit
import Foundation

/// The random token on a paired NFC tag or QR code, or the one a QR code the user already had stands for.
/// Only its hash is stored.
public enum UnlockSecret {
    /// Bytes in a token.
    public static let tokenLength = 32

    /// The NFC Forum external record type our tags carry.
    public static let nfcRecordType = "wywo:unlock"

    /// A new token of ``UnlockSecret/tokenLength`` random bytes from `generator`.
    public static func makeToken<G: RandomNumberGenerator>(using generator: inout G) -> Data {
        Data((0..<tokenLength).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
    }

    /// A new token from the system's random number generator.
    public static func makeToken() -> Data {
        var generator = SystemRandomNumberGenerator()
        return makeToken(using: &generator)
    }

    /// Lowercase hex SHA-256 of the token.
    public static func hash(_ token: Data) -> String {
        SHA256.hash(data: token).map { String(format: "%02x", $0) }.joined()
    }

    /// The text every paired QR code starts with.
    ///
    /// What a paired QR code says: our prefix and the token in URL-safe base64, without padding.
    public static let qrPrefix = "wywo-unlock:"

    /// The text for a paired QR code that holds `token`.
    public static func qrPayload(_ token: Data) -> String {
        let base64 = token.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return qrPrefix + base64
    }

    /// The token in a scanned QR code, or nil if it isn't one of ours.
    public static func token(fromQRPayload payload: String) -> Data? {
        guard payload.hasPrefix(qrPrefix), payload.count <= qrPrefix.count + 64 else { return nil }
        var base64 = String(payload.dropFirst(qrPrefix.count))
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        guard base64.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "+" || $0 == "/" }) else { return nil }
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let token = Data(base64Encoded: base64), token.count == tokenLength else { return nil }
        return token
    }

    /// The token a scanned QR code stands for. Nil for an empty code.
    ///
    /// A code this app made carries its token (see ``token(fromQRPayload:)``). Any other code, one the user already
    /// had, stands for the SHA-256 of its text, so a code on a poster or a box can be paired too. The same text always
    /// gives the same token, so any copy of that code works. Only the token's hash is stored, never the text.
    public static func token(fromScanned payload: String) -> Data? {
        if let token = token(fromQRPayload: payload) { return token }
        guard !payload.isEmpty else { return nil }
        return Data(SHA256.hash(data: Data((existingCodePrefix + payload).utf8)))
    }

    /// Put before an existing code's text before hashing it, so its token is never simply the hash of the text.
    private static let existingCodePrefix = "wywo-existing-code:"

    /// True if the token is the right length and its hash is one of `storedHashes`.
    public static func matches(_ token: Data, storedHashes: Set<String>) -> Bool {
        guard token.count == tokenLength else { return false }
        return storedHashes.contains(hash(token))
    }

    /// The paired tags or codes that end a trip: the ones it chose, or any if it chose none.
    /// A trip whose chosen ones were all forgotten takes any again, so it's never left with only emergency exits.
    public static func accepted(paired: Set<String>, chosen: Set<String>?) -> Set<String> {
        let stillPaired = chosen.map { $0.intersection(paired) } ?? []
        return stillPaired.isEmpty ? paired : stillPaired
    }

    /// What a tag or code means for a trip.
    public enum Verdict: Equatable, Sendable {
        /// It may end this trip.
        case accepted
        /// Paired, but this trip chose others.
        case notForThisTrip
        /// Not one of the paired tags or codes.
        case notPaired
    }

    /// Whether `token` may end a trip, given every paired hash and the ones the trip chose.
    ///
    /// Which ones count is decided by ``UnlockSecret/accepted(paired:chosen:)``.
    public static func verdict(for token: Data, paired: Set<String>, chosen: Set<String>?) -> Verdict {
        if matches(token, storedHashes: accepted(paired: paired, chosen: chosen)) { return .accepted }
        return matches(token, storedHashes: paired) ? .notForThisTrip : .notPaired
    }
}
