import Core
@preconcurrency import CoreNFC
import Foundation

/// Reads or writes our unlock token on an NFC tag, using the system's scanning sheet.
///
/// Uses `NFCTagReaderSession`, the session Apple documents for the `TAG` entitlement value.
/// The tag carries one NFC Forum external record of type `UnlockSecret.nfcRecordType`,
/// whose payload is the token. The app keeps only the token's hash.
final class NFCTagSession: NSObject, NFCTagReaderSessionDelegate, @unchecked Sendable {
    enum Failure: Error {
        case unavailable
        case cancelled
        case wrongTag
        case readOnly
        case tooSmall
        case failed
    }

    private enum Mode {
        case check(@Sendable (Data) -> Bool)
        case write(Data)
    }

    static var isAvailable: Bool { NFCTagReaderSession.readingAvailable }

    /// Scans one tag and passes its token to `check`. Succeeds only if `check` accepts it.
    static func scan(check: @escaping @Sendable (Data) -> Bool) async throws {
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
                    if let token = message.flatMap(Self.token(in:)), check(token) {
                        self.succeed(found.session, message: String(localized: "Welcome back."))
                    } else {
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

/// Hashes of paired tags' and QR codes' tokens. The tokens themselves are never stored.
struct UnlockKeys {
    let files: SharedFiles

    private struct Stored: Codable {
        var tagHashes: [String]
        /// Added after milestone 0.
        var codeHashes: [String]?
    }

    private var stored: Stored {
        files.read(Stored.self, from: files.unlockFile) ?? Stored(tagHashes: [], codeHashes: [])
    }

    var tagHashes: Set<String> { Self.valid(stored.tagHashes) }
    var codeHashes: Set<String> { Self.valid(stored.codeHashes ?? []) }

    func add(tagHash: String) throws {
        try save(tags: tagHashes.union([tagHash]), codes: codeHashes)
    }

    func add(codeHash: String) throws {
        try save(tags: tagHashes, codes: codeHashes.union([codeHash]))
    }

    func removeTags() throws {
        try save(tags: [], codes: codeHashes)
    }

    func removeCodes() throws {
        try save(tags: tagHashes, codes: [])
    }

    private func save(tags: Set<String>, codes: Set<String>) throws {
        try files.write(Stored(tagHashes: tags.sorted(), codeHashes: codes.sorted()), to: files.unlockFile)
    }

    private static func valid(_ hashes: [String]) -> Set<String> {
        Set(hashes.filter { $0.count == 64 && $0.allSatisfy(\.isHexDigit) })
    }
}
