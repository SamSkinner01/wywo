import Foundation

/// A wall-clock time of day, such as 22:30.
public struct ClockTime: Hashable, Comparable, Sendable, Codable {
    /// The hour, 0 through 23.
    public let hour: Int
    /// The minute, 0 through 59.
    public let minute: Int

    /// Returns nil unless `hour` is 0...23 and `minute` is 0...59.
    public init?(hour: Int, minute: Int) {
        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        self.hour = hour
        self.minute = minute
    }

    /// Minutes since midnight on the clock face, 0 through 1439.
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
    /// The day's number, 1 for Sunday through 7 for Saturday.
    public let number: Int

    /// Returns nil unless `number` is 1...7.
    public init?(_ number: Int) {
        guard (1...7).contains(number) else { return nil }
        self.number = number
    }

    /// All seven days.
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
    /// The year, such as 2026.
    public let year: Int
    /// The month, 1 for January.
    public let month: Int
    /// The day of the month, from 1.
    public let day: Int

    /// A key for this date. It isn't checked: see ``DayKey/isValid``.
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

    /// The day as "2026-12-23", the form ``DayKey/init(string:)`` reads.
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
    /// When it starts.
    public let start: Date
    /// When it ends, always after ``Occurrence/start``.
    public let end: Date
}

/// When a regular trip runs: chosen weekdays, from `start` to `end` local time.
/// If `end` is at or before `start` on the clock, the trip crosses midnight and ends the next day.
public struct RegularSchedule: Hashable, Sendable, Codable {
    /// The weekdays it starts on.
    public var days: Set<Weekday>
    /// When it starts, local time.
    public var start: ClockTime
    /// When it ends, local time. At or before ``RegularSchedule/start``, it ends the next day.
    public var end: ClockTime

    /// Shortest trip allowed by the spec.
    public static let minimumMinutes = 20

    /// A schedule with these parts. It isn't checked: see ``RegularSchedule/problems``.
    public init(days: Set<Weekday>, start: ClockTime, end: ClockTime) {
        self.days = days
        self.start = start
        self.end = end
    }

    /// True if it ends the next day: ``RegularSchedule/end`` is at or before ``RegularSchedule/start`` on the clock.
    public var crossesMidnight: Bool { end <= start }

    /// Length on the clock face. Daylight saving changes can make a real occurrence an hour longer or shorter.
    public var nominalMinutes: Int {
        let difference = end.minutesSinceMidnight - start.minutesSinceMidnight
        return difference > 0 ? difference : difference + 24 * 60
    }

    /// Something wrong with a schedule.
    public enum Problem: Hashable, Sendable {
        /// No weekday is chosen.
        case noDays
        /// It starts and ends at the same time.
        case startEqualsEnd
        /// Shorter than ``RegularSchedule/minimumMinutes`` on the clock face.
        case tooShort
    }

    /// Everything wrong with the schedule. Empty if it's fine.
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
