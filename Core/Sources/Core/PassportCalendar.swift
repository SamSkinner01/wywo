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
}
