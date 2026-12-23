import Foundation
import Testing
@testable import Core

@Suite("Event log on disk")
struct EventLogTests {
    let directory: URL
    let log: EventLog

    init() throws {
        directory = FileManager.default.temporaryDirectory.appending(path: "EventLogTests-\(UUID().uuidString)")
        log = EventLog(directory: directory)
    }

    let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func appendThenRead() throws {
        let trip = UUID()
        let started = TripEvent.make(.started, trip: trip, at: start)
        let finished = TripEvent.make(.finished, trip: trip, at: start.addingTimeInterval(3600), writer: .monitor)
        try log.append(started)
        try log.append(finished)
        let result = log.readAll()
        #expect(result.skipped == 0)
        #expect(Set(result.events) == [started, finished])
    }

    @Test func missingDirectoryReadsAsEmpty() {
        let result = EventLog(directory: directory.appending(path: "nope")).readAll()
        #expect(result.events.isEmpty)
        #expect(result.skipped == 0)
    }

    @Test func badFilesAreSkippedNotTrusted() throws {
        let good = TripEvent.make(.started, trip: UUID(), at: start)
        try log.append(good)
        try Data("not json".utf8).write(to: directory.appending(path: "\(UUID().uuidString).json"))
        try Data(repeating: 0x20, count: 10_000).write(to: directory.appending(path: "\(UUID().uuidString).json"))
        // A valid event under someone else's file name.
        let renamed = TripEvent.make(.finished, trip: UUID(), at: start)
        try EventLog.encoder.encode(renamed).write(to: directory.appending(path: "\(UUID().uuidString).json"))
        // Unknown kind.
        let unknownKind = String(decoding: try EventLog.encoder.encode(good), as: UTF8.self)
            .replacingOccurrences(of: "\"started\"", with: "\"teleported\"")
        try Data(unknownKind.utf8).write(to: directory.appending(path: "\(UUID().uuidString).json"))

        let result = log.readAll()
        #expect(result.events == [good])
        #expect(result.skipped == 4)
    }

    @Test func concurrentAppendsAreAllKept() async throws {
        let log = self.log
        let start = self.start
        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<200 {
                group.addTask {
                    try log.append(.make(.started, trip: UUID(), at: start.addingTimeInterval(Double(index))))
                }
            }
            try await group.waitForAll()
        }
        let result = log.readAll()
        #expect(result.events.count == 200)
        #expect(result.skipped == 0)
    }
}
