import Foundation

extension DayKey {
    /// Days are civil dates, so arithmetic on them uses a fixed calendar in UTC and never meets a
    /// daylight saving change.
    private static let civil: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }()

    private var noonUTC: Date? {
        Self.civil.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    /// Reads "2026-12-23". Returns nil for anything else, including days that don't exist.
    public init?(string: String) {
        let parts = string.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        let key = DayKey(year: year, month: month, day: day)
        guard key.isValid else { return nil }
        self = key
    }

    /// False for a day like February 30, which might arrive from a damaged file.
    public var isValid: Bool {
        guard (1...9999).contains(year), let noon = noonUTC else { return false }
        return DayKey(noon, calendar: Self.civil) == self
    }

    /// The day `days` later, or earlier if `days` is negative.
    public func adding(days: Int) -> DayKey {
        guard let noon = noonUTC, let moved = Self.civil.date(byAdding: .day, value: days, to: noon) else { return self }
        return DayKey(moved, calendar: Self.civil)
    }

    /// Whole days from this day to `other`. Negative if `other` is earlier.
    public func days(to other: DayKey) -> Int {
        guard let from = noonUTC, let to = other.noonUTC else { return 0 }
        return Self.civil.dateComponents([.day], from: from, to: to).day ?? 0
    }

    /// The day of the week it falls on.
    public var weekday: Weekday {
        let number = noonUTC.map { Self.civil.component(.weekday, from: $0) } ?? 1
        return Weekday(number) ?? Weekday(1)!
    }

    /// The first day of the calendar week holding this day, for weeks that start on `firstWeekday`
    /// (1 is Sunday, 2 is Monday, as in `Calendar.firstWeekday`).
    public func weekStart(firstWeekday: Int) -> DayKey {
        adding(days: -((weekday.number - firstWeekday + 7) % 7))
    }

    /// The first day of this day's month.
    public var monthStart: DayKey { DayKey(year: year, month: month, day: 1) }

    /// Start of this day in `calendar`'s time zone.
    public func start(in calendar: Calendar) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day))
    }
}

/// A day earned by finishing a trip. The first trip to finish that local day earns it.
public struct EarnedDay: Hashable, Sendable {
    /// The day earned.
    public let day: DayKey
    /// The run that earned it.
    public let occurrenceID: String
    /// The trip that run belongs to.
    public let tripID: UUID
    /// When that run finished.
    public let finishedAt: Date
    /// How long that run lasted.
    public let length: TimeInterval
}

/// Which local day a trip counts for, and which days are earned.
public enum Days {
    /// `calendar` moved to another time zone. An unknown identifier keeps the calendar's own zone.
    public static func calendar(_ calendar: Calendar, inZone timeZoneID: String) -> Calendar {
        var moved = calendar
        if let zone = TimeZone(identifier: timeZoneID) { moved.timeZone = zone }
        return moved
    }

    /// The day a trip belongs to: the local day it ended, in the time zone where it ended.
    ///
    /// So a trip that crosses midnight counts for the day it ends, and changing time zones later
    /// never moves or removes the day.
    ///
    /// - Parameters:
    ///   - date: when the trip ended.
    ///   - timeZoneID: the time zone saved with the end, as in ``TripEvent/timeZoneID``.
    ///   - calendar: the calendar to count days in. Its own time zone is used only if `timeZoneID` is unknown.
    public static func day(endingAt date: Date, timeZoneID: String, calendar: Calendar) -> DayKey {
        DayKey(date, calendar: Self.calendar(calendar, inZone: timeZoneID))
    }

    /// The local day a record's trip ended on, or nil while it's still running.
    ///
    /// The day is in the time zone saved with the end, not `calendar`'s.
    public static func day(of record: TripRecord, calendar: Calendar) -> DayKey? {
        switch record.outcome {
        case .inProgress: nil
        case .finished(let at, let zone), .endedEarly(let at, let zone, _): day(endingAt: at, timeZoneID: zone, calendar: calendar)
        }
    }

    /// The local day a trip is heading for: the day of its planned end, in the zone where it ended,
    /// or the calendar's zone while it runs. A trip that crosses midnight is heading for the next day.
    public static func day(headingFor record: TripRecord, calendar: Calendar) -> DayKey {
        switch record.outcome {
        case .inProgress: DayKey(record.plannedEnd, calendar: calendar)
        case .finished(_, let zone), .endedEarly(_, let zone, _): day(endingAt: record.plannedEnd, timeZoneID: zone, calendar: calendar)
        }
    }

    /// One entry per earned day, oldest first. Trips ended early earn nothing.
    ///
    /// Each trip's day is in the time zone where it ended, not `calendar`'s.
    public static func earned(_ records: [TripRecord], calendar: Calendar) -> [EarnedDay] {
        var best: [DayKey: EarnedDay] = [:]
        for record in records {
            guard case .finished(let at, let zone) = record.outcome else { continue }
            let day = day(endingAt: at, timeZoneID: zone, calendar: calendar)
            if let current = best[day], (current.finishedAt, current.occurrenceID) <= (at, record.occurrenceID) { continue }
            best[day] = EarnedDay(
                day: day,
                occurrenceID: record.occurrenceID,
                tripID: record.tripID,
                finishedAt: at,
                length: record.length ?? 0
            )
        }
        return best.values.sorted { $0.day < $1.day }
    }
}

/// The number of earned days in a row.
public struct Streak: Hashable, Sendable {
    /// Earned days in a row. Rest days don't add to it.
    public let count: Int
    /// Missed days inside the streak that a rest day covered, oldest first.
    public let restDays: [DayKey]

    /// A streak with these parts.
    public init(count: Int, restDays: [DayKey]) {
        self.count = count
        self.restDays = restDays
    }

    /// The streak as of `today`.
    ///
    /// Today doesn't break it before it's over. With `restDays` on, one missed day per calendar week is
    /// covered and adds nothing to the count; a second missed day in the same week ends the streak.
    public static func current(earned: Set<DayKey>, today: DayKey, restDays: Bool, firstWeekday: Int) -> Streak {
        guard let first = earned.min() else { return Streak(count: 0, restDays: []) }
        var day = earned.contains(today) ? today : today.adding(days: -1)
        var count = 0
        var rests: [DayKey] = []
        var pending: [DayKey] = []
        var weeksRested: Set<DayKey> = []
        while day >= first {
            if earned.contains(day) {
                count += 1
                rests.append(contentsOf: pending)
                pending = []
            } else if restDays, weeksRested.insert(day.weekStart(firstWeekday: firstWeekday)).inserted {
                // Only kept if an earned day comes before it; a rest can't start a streak.
                pending.append(day)
            } else {
                break
            }
            day = day.adding(days: -1)
        }
        return Streak(count: count, restDays: rests.sorted())
    }
}
