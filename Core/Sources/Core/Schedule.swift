import Foundation

/// A wall-clock time of day, such as 22:30.
public struct ClockTime: Hashable, Comparable, Sendable, Codable {
    public let hour: Int
    public let minute: Int

    /// Returns nil unless `hour` is 0...23 and `minute` is 0...59.
    public init?(hour: Int, minute: Int) {
        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        self.hour = hour
        self.minute = minute
    }

    public var minutesSinceMidnight: Int { hour * 60 + minute }

    public static func < (lhs: ClockTime, rhs: ClockTime) -> Bool {
        lhs.minutesSinceMidnight < rhs.minutesSinceMidnight
    }

    private enum CodingKeys: String, CodingKey { case hour, minute }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let hour = try container.decode(Int.self, forKey: .hour)
        let minute = try container.decode(Int.self, forKey: .minute)
        guard let value = ClockTime(hour: hour, minute: minute) else {
            throw DecodingError.dataCorruptedError(forKey: .hour, in: container, debugDescription: "Clock time out of range")
        }
        self = value
    }
}

/// A day of the week, numbered like `Calendar.Component.weekday`: 1 is Sunday, 7 is Saturday.
public struct Weekday: Hashable, Comparable, Sendable, Codable {
    public let number: Int

    public init?(_ number: Int) {
        guard (1...7).contains(number) else { return nil }
        self.number = number
    }

    public static let all: Set<Weekday> = Set((1...7).compactMap(Weekday.init))

    public static func < (lhs: Weekday, rhs: Weekday) -> Bool { lhs.number < rhs.number }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let value = Weekday(try container.decode(Int.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Weekday out of range")
        }
        self = value
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(number)
    }
}

/// A calendar day in a particular time zone, such as 2026-12-23.
public struct DayKey: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day containing `date`, in the calendar's time zone.
    public init(_ date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

/// One concrete run of a regular trip.
public struct Occurrence: Hashable, Sendable {
    /// The local day the occurrence starts on. A trip that crosses midnight starts on the earlier day.
    public let startDay: DayKey
    public let start: Date
    public let end: Date
}

/// When a regular trip runs: chosen weekdays, from `start` to `end` local time.
/// If `end` is at or before `start` on the clock, the trip crosses midnight and ends the next day.
public struct RegularSchedule: Hashable, Sendable, Codable {
    public var days: Set<Weekday>
    public var start: ClockTime
    public var end: ClockTime

    /// Shortest trip allowed by the spec.
    public static let minimumMinutes = 20

    public init(days: Set<Weekday>, start: ClockTime, end: ClockTime) {
        self.days = days
        self.start = start
        self.end = end
    }

    public var crossesMidnight: Bool { end <= start }

    /// Length on the clock face. Daylight saving changes can make a real occurrence an hour longer or shorter.
    public var nominalMinutes: Int {
        let difference = end.minutesSinceMidnight - start.minutesSinceMidnight
        return difference > 0 ? difference : difference + 24 * 60
    }

    public enum Problem: Hashable, Sendable {
        case noDays
        case startEqualsEnd
        case tooShort
    }

    public var problems: [Problem] {
        var found: [Problem] = []
        if days.isEmpty { found.append(.noDays) }
        if start == end {
            found.append(.startEqualsEnd)
        } else if nominalMinutes < Self.minimumMinutes {
            found.append(.tooShort)
        }
        return found
    }

    /// The occurrence that starts on the day containing `day`, whether or not that weekday is chosen.
    public func occurrence(startingOnDayOf day: Date, calendar: Calendar) -> Occurrence? {
        let startOfDay = calendar.startOfDay(for: day)
        guard let startDate = Self.date(at: start, onDayStarting: startOfDay, calendar: calendar) else { return nil }
        let endDayStart: Date
        if crossesMidnight {
            guard let next = calendar.date(byAdding: .day, value: 1, to: startOfDay) else { return nil }
            endDayStart = calendar.startOfDay(for: next)
        } else {
            endDayStart = startOfDay
        }
        guard let endDate = Self.date(at: end, onDayStarting: endDayStart, calendar: calendar),
              endDate > startDate else { return nil }
        return Occurrence(startDay: DayKey(startOfDay, calendar: calendar), start: startDate, end: endDate)
    }

    /// The occurrence under way at `instant` on a chosen weekday, or nil.
    ///
    /// `earlyTolerance` accepts an instant slightly before the scheduled start, because the system may call
    /// the monitor a little early. A trip that crossed midnight is found from the previous day.
    public func occurrence(inProgressAt instant: Date, calendar: Calendar, earlyTolerance: TimeInterval = 120) -> Occurrence? {
        let today = calendar.startOfDay(for: instant)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return nil }
        for day in [today, yesterday] {
            guard let candidate = occurrence(startingOnDayOf: day, calendar: calendar) else { continue }
            let weekday = calendar.component(.weekday, from: candidate.start)
            guard let chosen = Weekday(weekday), days.contains(chosen) else { continue }
            if candidate.start.addingTimeInterval(-earlyTolerance) <= instant, instant < candidate.end {
                return candidate
            }
        }
        return nil
    }

    private static func date(at time: ClockTime, onDayStarting dayStart: Date, calendar: Calendar) -> Date? {
        // `.nextTime` moves a time that doesn't exist (inside a spring-forward gap) to the next valid time.
        calendar.date(
            bySettingHour: time.hour,
            minute: time.minute,
            second: 0,
            of: dayStart,
            matchingPolicy: .nextTime,
            repeatedTimePolicy: .first,
            direction: .forward
        )
    }
}
