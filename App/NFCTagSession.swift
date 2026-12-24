import Core
@preconcurrency import CoreNFC
import Foundation

/// Reads or writes our unlock token on an NFC tag, using the system's scanning sheet.
///
/// Uses `NFCTagReaderSession`, the session Apple documents for the `TAG` entitlement value.
/// The tag carries one NFC Forum external record of type `UnlockSecret.nfcRecordType`,
/// whose payload is the token. The app keeps only the token's hash.
final class NFCTagSession: NSObject, NFCTagReaderSessionDelegate, @unchecked Sendable {
    /// Why a scan or a write didn't succeed.
    enum Failure: Error {
        /// This phone can't read NFC tags.
        case unavailable
        /// The user closed the scanning sheet.
        case cancelled
        /// The tag can't be used, or it isn't one that ends this trip.
        case wrongTag
        /// The tag is locked and can't be written.
        case readOnly
        /// The tag can't hold the token.
        case tooSmall
        /// Connecting to the tag, or writing it, failed.
        case failed
    }

    private enum Mode {
        case check(@Sendable (Data) -> UnlockSecret.Verdict)
        case write(Data)
    }

    /// True if this phone can read NFC tags.
    static var isAvailable: Bool { NFCTagReaderSession.readingAvailable }

    /// Scans one tag and passes its token to `check`. Succeeds only if `check` accepts it.
    static func scan(check: @escaping @Sendable (Data) -> UnlockSecret.Verdict) async throws {
        try await NFCTagSession(mode: .check(check), prompt: String(localized: "Hold your phone to your tag.")).run()
    }

    /// Writes `token` to one tag, replacing what was on it.
    static func write(token: Data) async throws {
        try await NFCTagSession(mode: .write(token), prompt: String(localized: "Hold your phone to a blank tag to pair it.")).run()
    }

    private let mode: Mode
    private let prompt: String
    private let lock = NSLock()
    // Guarded by `lock`. The session holds its delegate weakly, so `run()` keeps `self` alive until it finishes.
    private var continuation: CheckedContinuation<Void, any Error>?
    private var session: NFCTagReaderSession?

    private init(mode: Mode, prompt: String) {
        self.mode = mode
        self.prompt = prompt
    }

    private func run() async throws {
        guard Self.isAvailable else { throw Failure.unavailable }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            // NTAG and other NFC Forum tags poll as ISO 14443; ISO 15693 covers ICODE tags.
            guard let session = NFCTagReaderSession(pollingOption: [.iso14443, .iso15693], delegate: self, queue: nil) else {
                continuation.resume(throwing: Failure.unavailable)
                return
            }
            session.alertMessage = prompt
            lock.withLock {
                self.continuation = continuation
                self.session = session
            }
            session.begin()
        }
    }

    private func finish(_ result: Result<Void, any Error>) {
        let continuation = lock.withLock {
            let pending = self.continuation
            self.continuation = nil
            self.session = nil
            return pending
        }
        continuation?.resume(with: result)
    }

    private func fail(_ session: NFCTagReaderSession, _ failure: Failure, message: String) {
        session.invalidate(errorMessage: message)
        finish(.failure(failure))
    }

    private func succeed(_ session: NFCTagReaderSession, message: String) {
        session.alertMessage = message
        session.invalidate()
        finish(.success(()))
    }

    // MARK: NFCTagReaderSessionDelegate

    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: any Error) {
        // Also called after we invalidate on success; `finish` ignores calls after the first.
        if let error = error as? NFCReaderError, error.code == .readerSessionInvalidationErrorUserCanceled {
            finish(.failure(Failure.cancelled))
        } else {
            finish(.failure(error))
        }
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard tags.count == 1, let tag = tags.first else {
            session.alertMessage = String(localized: "More than one tag found. Hold just one near your phone.")
            session.restartPolling()
            return
        }
        guard let ndefTag = Self.ndef(tag) else {
            fail(session, .wrongTag, message: String(localized: "This tag can't be used."))
            return
        }
        let found = FoundTag(session: session, tag: ndefTag)
        session.connect(to: tag) { error in
            guard error == nil else {
                self.fail(found.session, .failed, message: String(localized: "Couldn't read the tag. Try again."))
                return
            }
            self.handle(found)
        }
    }

    private func handle(_ found: FoundTag) {
        found.tag.queryNDEFStatus { status, capacity, error in
            guard error == nil, status != .notSupported else {
                self.fail(found.session, .wrongTag, message: String(localized: "This tag can't be used."))
                return
            }
            switch self.mode {
            case .check(let check):
                found.tag.readNDEF { message, _ in
                    switch message.flatMap(Self.token(in:)).map(check) ?? .notPaired {
                    case .accepted:
                        self.succeed(found.session, message: String(localized: "Welcome back."))
                    case .notForThisTrip:
                        self.fail(found.session, .wrongTag, message: String(localized: "That tag doesn't end this trip."))
                    case .notPaired:
                        self.fail(found.session, .wrongTag, message: String(localized: "That's not your paired tag."))
                    }
                }
            case .write(let token):
                let message = Self.message(carrying: token)
                guard status == .readWrite else {
                    self.fail(found.session, .readOnly, message: String(localized: "This tag is locked and can't be written."))
                    return
                }
                guard capacity >= message.length else {
                    self.fail(found.session, .tooSmall, message: String(localized: "This tag is too small."))
                    return
                }
                found.tag.writeNDEF(message) { error in
                    if error == nil {
                        self.succeed(found.session, message: String(localized: "Tag paired."))
                    } else {
                        self.fail(found.session, .failed, message: String(localized: "Couldn't write the tag. Try again."))
                    }
                }
            }
        }
    }

    /// Core NFC calls every delegate method and tag completion handler on the session's one serial queue,
    /// so the session and tag are never used from two threads at once.
    private struct FoundTag: @unchecked Sendable {
        let session: NFCTagReaderSession
        let tag: any NFCNDEFTag
    }

    private static func ndef(_ tag: NFCTag) -> (any NFCNDEFTag)? {
        switch tag {
        case .miFare(let tag): tag
        case .iso7816(let tag): tag
        case .iso15693(let tag): tag
        case .feliCa(let tag): tag
        @unknown default: nil
        }
    }

    // MARK: Record format

    private static let recordType = Data(UnlockSecret.nfcRecordType.utf8)

    private static func message(carrying token: Data) -> NFCNDEFMessage {
        NFCNDEFMessage(records: [
            NFCNDEFPayload(format: .nfcExternal, type: recordType, identifier: Data(), payload: token),
        ])
    }

    private static func token(in message: NFCNDEFMessage) -> Data? {
        message.records.first { $0.typeNameFormat == .nfcExternal && $0.type == recordType }?.payload
    }
}

/// A paired tag or QR code: its token's hash and the name the user gave it.
struct PairedKey: Identifiable, Hashable {
    /// An NFC tag or a QR code.
    enum Kind { case tag, code }
    /// A tag or a code.
    let kind: Kind
    /// The lowercase hex SHA-256 of its token. Never the token itself.
    let hash: String
    /// The name the user gave it, or a default such as "Tag 2".
    let name: String
    var id: String { hash }
}

/// Hashes of paired tags' and QR codes' tokens, with their names. The tokens themselves are never stored.
struct UnlockKeys {
    /// The shared files it reads and writes through.
    let files: SharedFiles

    private struct Stored: Codable {
        var tagHashes: [String]
        /// Added after milestone 0.
        var codeHashes: [String]?
        /// Hash to name. Added after milestone 4: keys paired before then have none.
        var names: [String: String]?
    }

    private var stored: Stored {
        files.read(Stored.self, from: files.unlockFile) ?? Stored(tagHashes: [], codeHashes: [])
    }

    /// The hashes of paired tags.
    var tagHashes: Set<String> { Set(tags.map(\.hash)) }
    /// The hashes of paired QR codes.
    var codeHashes: Set<String> { Set(codes.map(\.hash)) }
    /// Paired tags, in the order they were paired. Hashes that aren't 64 hex digits, and repeats, are left out.
    var tags: [PairedKey] { Self.keys(.tag, in: stored) }
    /// Paired QR codes, in the order they were paired. Hashes that aren't 64 hex digits, and repeats, are left out.
    var codes: [PairedKey] { Self.keys(.code, in: stored) }

    /// The hashes of paired tags or of paired codes.
    func hashes(_ kind: PairedKey.Kind) -> Set<String> { kind == .tag ? tagHashes : codeHashes }

    /// Adds a key under the first free default name ("Tag 2") and returns it, to be renamed.
    @discardableResult
    func add(_ kind: PairedKey.Kind, hash: String) throws -> PairedKey {
        var tags = self.tags, codes = self.codes
        let taken = Set((tags + codes).map(\.name))
        let name = (1...).lazy.map { Self.defaultName(kind, number: $0) }.first { !taken.contains($0) }!
        let key = PairedKey(kind: kind, hash: hash, name: name)
        if kind == .tag { tags.append(key) } else { codes.append(key) }
        try save(tags: tags, codes: codes)
        return key
    }

    /// Renames a key. The name is trimmed and cut to ``UnlockKeys/nameLimit``; a blank one is ignored.
    func rename(_ key: PairedKey, to name: String) throws {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.nameLimit))
        guard !trimmed.isEmpty else { return }
        let renamed = { (k: PairedKey) in k.hash == key.hash ? PairedKey(kind: k.kind, hash: k.hash, name: trimmed) : k }
        try save(tags: tags.map(renamed), codes: codes.map(renamed))
    }

    /// Forgets a key, whichever kind it is.
    func forget(_ key: PairedKey) throws {
        try save(tags: tags.filter { $0.hash != key.hash }, codes: codes.filter { $0.hash != key.hash })
    }

    /// The most characters a name keeps.
    static let nameLimit = 30

    /// Writes every name, defaults included, so a key's default name never changes once it's shown.
    private func save(tags: [PairedKey], codes: [PairedKey]) throws {
        let names = Dictionary((tags + codes).map { ($0.hash, $0.name) }, uniquingKeysWith: { first, _ in first })
        try files.write(Stored(tagHashes: tags.map(\.hash), codeHashes: codes.map(\.hash), names: names), to: files.unlockFile)
    }

    /// In the order they were paired. Keys paired before names existed are named by position.
    private static func keys(_ kind: PairedKey.Kind, in stored: Stored) -> [PairedKey] {
        let hashes = (kind == .tag ? stored.tagHashes : stored.codeHashes ?? [])
            .filter { $0.count == 64 && $0.allSatisfy(\.isHexDigit) }
        var seen: Set<String> = []
        return hashes.filter { seen.insert($0).inserted }.enumerated().map { index, hash in
            let name = stored.names?[hash].map { String($0.prefix(nameLimit)) }.flatMap { $0.isEmpty ? nil : $0 }
            return PairedKey(kind: kind, hash: hash, name: name ?? defaultName(kind, number: index + 1))
        }
    }

    private static func defaultName(_ kind: PairedKey.Kind, number: Int) -> String {
        kind == .tag ? String(localized: "Tag \(number)") : String(localized: "Code \(number)")
    }
}
