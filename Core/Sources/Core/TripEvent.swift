import Foundation

/// How a trip may be ended before its time. Chosen per trip.
public enum UnlockRule: String, Hashable, Sendable, Codable, CaseIterable {
    case justTap
    case waitFiveMinutes
    case nfcTag
    case qrCode

    /// Each trip has one rule. An emergency exit is always allowed (its monthly limit is checked separately).
    public func allows(_ method: EndMethod) -> Bool {
        switch (self, method) {
        case (_, .emergency), (.justTap, .justTap), (.waitFiveMinutes, .waited), (.nfcTag, .nfcTag), (.qrCode, .qrCode):
            true
        default:
            false
        }
    }
}

/// How a trip was actually ended early.
public enum EndMethod: String, Hashable, Sendable, Codable {
    case justTap
    case waited
    case nfcTag
    case qrCode
    case emergency
}

/// Which process wrote an event. Kept for diagnosing missed starts and ends.
public enum EventWriter: String, Hashable, Sendable, Codable {
    case app
    case monitor
}

/// One entry in the append-only trip log. Totals and streaks are derived from these, never stored alone.
public struct TripEvent: Hashable, Sendable, Codable, Identifiable {
    public enum Kind: String, Hashable, Sendable, Codable {
        case started
        case endedEarly
        case finished
    }

    public let id: UUID
    public let kind: Kind
    public let tripID: UUID
    /// Identifies one run of a trip. See `OccurrenceID`.
    public let occurrenceID: String
    public let at: Date
    /// The time zone the phone was in when this was written. A day belongs to the zone where the trip ended.
    public let timeZoneID: String
    /// Set on `started`: when the trip is due to end.
    public let plannedEnd: Date?
    /// Set on `endedEarly`.
    public let method: EndMethod?
    public let writer: EventWriter

    public init(
        id: UUID = UUID(),
        kind: Kind,
        tripID: UUID,
        occurrenceID: String,
        at: Date,
        timeZoneID: String,
        plannedEnd: Date? = nil,
        method: EndMethod? = nil,
        writer: EventWriter
    ) {
        self.id = id
        self.kind = kind
        self.tripID = tripID
        self.occurrenceID = occurrenceID
        self.at = at
        self.timeZoneID = timeZoneID
        self.plannedEnd = plannedEnd
        self.method = method
        self.writer = writer
    }

    /// Basic checks applied to every event read from disk.
    public var isWellFormed: Bool {
        guard !occurrenceID.isEmpty, occurrenceID.count <= OccurrenceID.maximumLength else { return false }
        guard !timeZoneID.isEmpty, timeZoneID.count <= 64 else { return false }
        switch kind {
        case .started: return plannedEnd.map { $0 > at } ?? false
        case .endedEarly: return method != nil
        case .finished: return true
        }
    }
}

/// Builds the identifier for one run of a trip.
public enum OccurrenceID {
    public static let maximumLength = 80

    /// A trip started by hand runs once, so its trip ID is enough.
    public static func manual(tripID: UUID) -> String {
        tripID.uuidString
    }

    /// A regular trip runs once per chosen day, named by the local day it starts on.
    public static func regular(tripID: UUID, startDay: DayKey) -> String {
        "\(tripID.uuidString)@\(startDay)"
    }
}

/// One run of a trip, as derived from the log.
public struct TripRecord: Hashable, Sendable, Identifiable {
    public enum Outcome: Hashable, Sendable {
        case inProgress
        case finished(at: Date, timeZoneID: String)
        case endedEarly(at: Date, timeZoneID: String, method: EndMethod)
    }

    public var id: String { occurrenceID }
    public let occurrenceID: String
    public let tripID: UUID
    public let start: Date
    public let plannedEnd: Date
    public let outcome: Outcome

    public var endedAt: Date? {
        switch outcome {
        case .inProgress: nil
        case .finished(let at, _), .endedEarly(let at, _, _): at
        }
    }

    /// Time away for a trip that has ended. Never negative, even if the clock moved backward.
    public var length: TimeInterval? {
        endedAt.map { max(0, $0.timeIntervalSince(start)) }
    }
}

public enum TripLog {
    /// Folds the log into one record per occurrence.
    ///
    /// The app and the monitor may both write the same fact, so duplicates are expected:
    /// the earliest `started` wins, and the earliest end after it wins.
    /// An end with no start is ignored. Malformed events are dropped.
    public static func records(from events: [TripEvent]) -> [TripRecord] {
        let byOccurrence = Dictionary(grouping: events.filter(\.isWellFormed), by: \.occurrenceID)
        var records: [TripRecord] = []
        for (occurrenceID, group) in byOccurrence {
            let sorted = group.sorted(by: Self.chronological)
            guard let start = sorted.first(where: { $0.kind == .started }),
                  let plannedEnd = start.plannedEnd else { continue }
            // Any end counts, even one stamped before the start (the clock moved backward):
            // a trip that ended stays ended, and its length is clamped at zero.
            let outcome: TripRecord.Outcome
            if let end = sorted.first(where: { $0.kind != .started && $0.tripID == start.tripID }) {
                if end.kind == .endedEarly, let method = end.method {
                    outcome = .endedEarly(at: end.at, timeZoneID: end.timeZoneID, method: method)
                } else {
                    outcome = .finished(at: end.at, timeZoneID: end.timeZoneID)
                }
            } else {
                outcome = .inProgress
            }
            records.append(TripRecord(
                occurrenceID: occurrenceID,
                tripID: start.tripID,
                start: start.at,
                plannedEnd: plannedEnd,
                outcome: outcome
            ))
        }
        return records.sorted { ($0.start, $0.occurrenceID) < ($1.start, $1.occurrenceID) }
    }

    /// Total length of every trip that has ended, early or not.
    public static func timeBack(_ records: [TripRecord]) -> TimeInterval {
        records.compactMap(\.length).reduce(0, +)
    }

    private static func chronological(_ a: TripEvent, _ b: TripEvent) -> Bool {
        if a.at != b.at { return a.at < b.at }
        return a.id.uuidString < b.id.uuidString
    }
}

/// Emergency exits: always offered, limited per calendar month.
public enum EmergencyExits {
    public static let perMonth = 3

    /// Exits left in the month containing `now`, in the calendar's time zone.
    public static func remaining(_ records: [TripRecord], now: Date, calendar: Calendar) -> Int {
        let used = records.filter { record in
            guard case .endedEarly(let at, _, .emergency) = record.outcome else { return false }
            return calendar.isDate(at, equalTo: now, toGranularity: .month)
        }.count
        return max(0, perMonth - used)
    }
}
