import Foundation

/// How a trip may be ended before its time. Chosen per trip.
public enum UnlockRule: String, Hashable, Sendable, Codable, CaseIterable {
    /// A tap ends it at once.
    case justTap
    /// Ends after a five-minute countdown in the app.
    case waitFiveMinutes
    /// Ends by holding the phone to a paired NFC tag.
    case nfcTag
    /// Ends by scanning a paired QR code.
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

    /// True for the rules that need a paired tag or QR code to end a trip.
    public var needsPairing: Bool { self == .nfcTag || self == .qrCode }

    /// True if a trip can use this rule now: it needs nothing paired, or at least one of its kind is.
    /// A trip whose rule can't be used here could only be ended by an emergency exit, so it can't start or be saved.
    public func isUsable(pairedTags: Int, pairedCodes: Int) -> Bool {
        switch self {
        case .justTap, .waitFiveMinutes: true
        case .nfcTag: pairedTags > 0
        case .qrCode: pairedCodes > 0
        }
    }
}

/// How a trip was actually ended early.
public enum EndMethod: String, Hashable, Sendable, Codable {
    /// Ended with a tap, under ``UnlockRule/justTap``.
    case justTap
    /// Ended after the five-minute wait.
    case waited
    /// Ended by holding the phone to a paired NFC tag.
    case nfcTag
    /// Ended by scanning a paired QR code.
    case qrCode
    /// Ended with an emergency exit, which every rule allows. See ``EmergencyExits``.
    case emergency
}

/// Which process wrote an event. Kept for diagnosing missed starts and ends.
public enum EventWriter: String, Hashable, Sendable, Codable {
    /// The app.
    case app
    /// The monitor extension.
    case monitor
}

/// One entry in the append-only trip log. Totals and streaks are derived from these, never stored alone.
public struct TripEvent: Hashable, Sendable, Codable, Identifiable {
    /// What happened.
    public enum Kind: String, Hashable, Sendable, Codable {
        /// The trip started. Carries ``TripEvent/plannedEnd``.
        case started
        /// The trip was ended before its planned end. Carries ``TripEvent/method``.
        case endedEarly
        /// The trip ran to its end.
        case finished
    }

    /// The event's own ID, which is also its file name in ``EventLog``.
    public let id: UUID
    /// What happened.
    public let kind: Kind
    /// The trip this run belongs to.
    public let tripID: UUID
    /// Identifies one run of a trip. See ``OccurrenceID``.
    public let occurrenceID: String
    /// When it happened, by the writer's clock.
    public let at: Date
    /// The time zone the phone was in when this was written. A day belongs to the zone where the trip ended.
    public let timeZoneID: String
    /// When the trip is due to end. Set on ``TripEvent/Kind/started`` events.
    public let plannedEnd: Date?
    /// How the trip was ended early. Set on ``TripEvent/Kind/endedEarly`` events.
    public let method: EndMethod?
    /// Which process wrote it.
    public let writer: EventWriter

    /// An event with these parts and, by default, a new ID.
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
    /// The longest identifier an event may carry.
    public static let maximumLength = 80

    /// A trip started by hand runs once, so its trip ID is enough.
    public static func manual(tripID: UUID) -> String {
        tripID.uuidString
    }

    /// A regular trip runs once per chosen day, named by the local day it starts on.
    public static func regular(tripID: UUID, startDay: DayKey) -> String {
        "\(tripID.uuidString)@\(startDay)"
    }

    /// A regular trip's run picked up again after an emergency exit: the original run's ID, then `+` and how many
    /// times that run has been picked up. See ``Resuming``.
    public static func resumed(_ occurrenceID: String, number: Int) -> String {
        "\(base(of: occurrenceID))+\(number)"
    }

    /// The original run that a picked-up run continues, or the ID itself for an original run.
    public static func base(of occurrenceID: String) -> String {
        split(occurrenceID)?.base ?? occurrenceID
    }

    /// How many times a run has been picked up again: 0 for an original run.
    public static func resumeNumber(of occurrenceID: String) -> Int {
        split(occurrenceID)?.number ?? 0
    }

    private static func split(_ occurrenceID: String) -> (base: String, number: Int)? {
        // Trip IDs and days never contain "+", so only a resumed run has one.
        guard let plus = occurrenceID.lastIndex(of: "+"),
              let number = Int(occurrenceID[occurrenceID.index(after: plus)...]), number > 0 else { return nil }
        return (String(occurrenceID[..<plus]), number)
    }
}

/// One run of a trip, as derived from the log.
public struct TripRecord: Hashable, Sendable, Identifiable {
    /// How the run ended, if it has.
    public enum Outcome: Hashable, Sendable {
        /// Started and not ended yet.
        case inProgress
        /// Finished at `at`, in the time zone `timeZoneID`.
        case finished(at: Date, timeZoneID: String)
        /// Ended early by `method`, at `at`, in the time zone `timeZoneID`.
        case endedEarly(at: Date, timeZoneID: String, method: EndMethod)
    }

    /// The same as ``TripRecord/occurrenceID``.
    public var id: String { occurrenceID }
    /// Identifies this run. See ``OccurrenceID``.
    public let occurrenceID: String
    /// The trip this is a run of.
    public let tripID: UUID
    /// When it started: the earliest `started` event.
    public let start: Date
    /// When it was due to end, from that event.
    public let plannedEnd: Date
    /// How it ended, if it has.
    public let outcome: Outcome

    /// When it ended, early or not. Nil while it's still running.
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

/// Derives trip records and totals from the event log.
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
    /// How many exits each calendar month allows.
    public static let perMonth = 3

    /// Exits left in the month containing `now`, in the calendar's time zone.
    public static func remaining(_ records: [TripRecord], now: Date, calendar: Calendar) -> Int {
        let used = records.filter { record in
            guard case .endedEarly(let at, _, .emergency) = record.outcome else { return false }
            return calendar.isDate(at, equalTo: now, toGranularity: .month)
        }.count
        return max(0, perMonth - used)
    }

    /// True if an emergency exit can be used at `now`: one is left this month, or `unlimited` is on.
    ///
    /// `unlimited` is the app's developer mode, in debug builds only. Exits used with it on are logged as usual, so
    /// they count toward the month again once it's off.
    public static func canUse(_ records: [TripRecord], now: Date, calendar: Calendar, unlimited: Bool) -> Bool {
        unlimited || remaining(records, now: now, calendar: calendar) > 0
    }
}
