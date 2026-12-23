import Foundation

/// The trip log on disk: one small JSON file per event in a shared directory.
///
/// Several processes write (the app and the monitor extension), so nothing is ever edited in place.
/// Each event gets its own file, written atomically, which makes appends safe without locks.
public struct EventLog: Sendable {
    public let directory: URL
    private let writingOptions: Data.WritingOptions

    /// - Parameter writingOptions: extra options such as a file protection class. `.atomic` is always added.
    public init(directory: URL, writingOptions: Data.WritingOptions = []) {
        self.directory = directory
        self.writingOptions = writingOptions.union(.atomic)
    }

    public func append(_ event: TripEvent) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try Self.encoder.encode(event)
        try data.write(to: directory.appending(path: "\(event.id.uuidString).json"), options: writingOptions)
    }

    public struct ReadResult: Sendable {
        public let events: [TripEvent]
        /// Files that couldn't be read or failed validation. They are left alone.
        public let skipped: Int
    }

    /// Reads every event. Files that are unreadable, malformed or oversized are skipped, never trusted.
    public func readAll() -> ReadResult {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        var events: [TripEvent] = []
        var skipped = 0
        for file in files where file.pathExtension == "json" {
            let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size <= Self.maximumFileSize,
                  let data = try? Data(contentsOf: file),
                  let event = try? Self.decoder.decode(TripEvent.self, from: data),
                  event.isWellFormed,
                  file.deletingPathExtension().lastPathComponent == event.id.uuidString
            else {
                skipped += 1
                continue
            }
            events.append(event)
        }
        return ReadResult(events: events, skipped: skipped)
    }

    static let maximumFileSize = 4 * 1024

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    static let decoder = JSONDecoder()
}
