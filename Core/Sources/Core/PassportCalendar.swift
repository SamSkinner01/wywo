/// Which months and days the passport shows. Nothing before the first trip and nothing after today, so a month
/// grows a day at a time and the first one starts on the day of the first trip.
public enum PassportCalendar {
    /// The first day of every month from the first trip's through today's, oldest first.
    public static func months(firstTrip: DayKey, today: DayKey) -> [DayKey] {
        var months: [DayKey] = []
        var month = min(firstTrip, today).monthStart
        while month <= today.monthStart {
            months.append(month)
            month = month.adding(days: 32).monthStart
        }
        return months
    }

    /// The days of `month` from the first trip's day through today, in order. Empty for a month outside them.
    public static func days(in month: DayKey, firstTrip: DayKey, today: DayKey) -> [DayKey] {
        var days: [DayKey] = []
        var day = max(month.monthStart, min(firstTrip, today))
        while day.month == month.month, day.year == month.year, day <= today {
            days.append(day)
            day = day.adding(days: 1)
        }
        return days
    }

    /// The shown days of `month` laid out as calendar weeks, 7 to a row, starting on `firstWeekday`
    /// (1 is Sunday, 2 is Monday, as in `Calendar.firstWeekday`). Nil where a week has a day that isn't shown.
    public static func weeks(in month: DayKey, firstTrip: DayKey, today: DayKey, firstWeekday: Int) -> [[DayKey?]] {
        let shown = days(in: month, firstTrip: firstTrip, today: today)
        guard let first = shown.first, let last = shown.last else { return [] }
        let isShown = Set(shown)
        var weeks: [[DayKey?]] = []
        var start = first.weekStart(firstWeekday: firstWeekday)
        while start <= last {
            weeks.append((0..<7).map { offset in
                let day = start.adding(days: offset)
                return isShown.contains(day) ? day : nil
            })
            start = start.adding(days: 7)
        }
        return weeks
    }
}
