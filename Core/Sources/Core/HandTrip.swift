import Foundation

/// A trip started by hand from "Go out", which runs until a time the user picks.
public enum HandTrip {
    /// When it ends: the next time the clock shows `backAt` after `now`, in `calendar`'s time zone. Later today if
    /// that's still ahead, otherwise tomorrow. A time skipped by a clock change moves to the next one that exists.
    public static func end(backAt: ClockTime, after now: Date, calendar: Calendar) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: backAt.hour, minute: backAt.minute, second: 0),
                          matchingPolicy: .nextTime)
    }

    /// What "Back at" starts on: an hour from now, rounded up to the next 5 minutes.
    public static func suggestedBackAt(now: Date, calendar: Calendar) -> ClockTime {
        let inAnHour = calendar.dateComponents([.hour, .minute], from: now.addingTimeInterval(3600))
        let minutes = ((inAnHour.hour ?? 0) * 60 + (inAnHour.minute ?? 0) + 4) / 5 * 5 % (24 * 60)
        return ClockTime(hour: minutes / 60, minute: minutes % 60)!
    }
}
