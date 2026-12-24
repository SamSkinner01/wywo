/// Which months and days the passport shows. Nothing before the first trip, so the first month starts on its day.
/// This month shows all its days, the ones still to come as well.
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

    /// The days of `month` from the first trip's day to the month's end, in order. Empty for a month before the
    /// first trip's or after today's.
    public static func days(in month: DayKey, firstTrip: DayKey, today: DayKey) -> [DayKey] {
        guard month.monthStart <= today.monthStart else { return [] }
        var days: [DayKey] = []
        var day = max(month.monthStart, min(firstTrip, today))
        while day.month == month.month, day.year == month.year {
            days.append(day)
            day = day.adding(days: 1)
        }
        return days
    }
}
