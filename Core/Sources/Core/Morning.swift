import Foundation

/// The notice that tells the user their traveler stamped yesterday. Scheduled when a trip finishes,
/// for 8:00 AM the next day, and cancelled if the user stamps.
public enum MorningNotice {
    /// The hour the notice fires, in local time.
    public static let hour = 8

    /// One notice per earned day, so scheduling twice replaces instead of doubling.
    public static func identifier(for day: DayKey) -> String {
        "morning.\(day)"
    }

    /// 8:00 AM on the day after `day`, in `calendar`'s time zone. If that's inside a trip,
    /// the end of that trip instead (and so on, if trips run back to back).
    ///
    /// - Parameters:
    ///   - day: the earned day.
    ///   - calendar: the calendar whose time zone 8:00 AM is in.
    ///   - busy: when trips might be running, such as from
    ///     ``MorningNotice/busyIntervals(_:forEarned:calendar:)``.
    public static func fireDate(forEarned day: DayKey, calendar: Calendar, busy: [DateInterval]) -> Date? {
        guard let nextStart = day.adding(days: 1).start(in: calendar),
              var fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: nextStart, matchingPolicy: .nextTime, repeatedTimePolicy: .first, direction: .forward)
        else { return nil }
        // Each step moves later, so this ends; the cap only guards against bad input.
        for _ in 0..<busy.count {
            guard let covering = busy.filter({ $0.start <= fire && fire < $0.end }).max(by: { $0.end < $1.end }) else { break }
            fire = covering.end
        }
        return fire
    }

    /// Runs of the regular schedules that could hold the notice for `day`: every occurrence that starts
    /// on the day itself or the one after, on a chosen weekday.
    public static func busyIntervals(_ schedules: [RegularSchedule], forEarned day: DayKey, calendar: Calendar) -> [DateInterval] {
        var intervals: [DateInterval] = []
        for offset in 0...1 {
            guard let start = day.adding(days: offset).start(in: calendar) else { continue }
            for schedule in schedules {
                guard let occurrence = schedule.occurrence(startingOnDayOf: start, calendar: calendar),
                      let weekday = Weekday(calendar.component(.weekday, from: occurrence.start)),
                      schedule.days.contains(weekday) else { continue }
                intervals.append(DateInterval(start: occurrence.start, end: occurrence.end))
            }
        }
        return intervals
    }
}
