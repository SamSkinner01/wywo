/// Which months the passport shows, and how a month is laid out: every day of it, in calendar weeks.
public enum PassportCalendar {
    /// The first day of every month from `start`'s (the day the user started) through today's, oldest first.
    public static func months(from start: DayKey, today: DayKey) -> [DayKey] {
        var months: [DayKey] = []
        var month = min(start, today).monthStart
        while month <= today.monthStart {
            months.append(month)
            month = month.adding(days: 32).monthStart
        }
        return months
    }

    /// Every day of `month` in calendar weeks, 7 to a row starting on `firstWeekday` (1 is Sunday, 2 is Monday,
    /// as in `Calendar.firstWeekday`). Nil before the month's first day and after its last.
    public static func weeks(in month: DayKey, firstWeekday: Int) -> [[DayKey?]] {
        let first = month.monthStart
        var weeks: [[DayKey?]] = []
        var start = first.weekStart(firstWeekday: firstWeekday)
        while start <= first || start.month == first.month && start.year == first.year {
            weeks.append((0..<7).map { offset in
                let day = start.adding(days: offset)
                return day.month == first.month && day.year == first.year ? day : nil
            })
            start = start.adding(days: 7)
        }
        return weeks
    }
}
