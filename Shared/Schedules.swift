import Core
import DeviceActivity
import Foundation

/// Registers trips with DeviceActivity: one activity per trip, never one per weekday.
/// A regular trip repeats daily, and the monitor checks the weekday when it starts.
enum Schedules {
    /// Apple allows at most 20 monitored activities, app and extensions together.
    static let maximumActivities = 20

    /// The trip's activity name, which carries its ID and kind. See `TripKey`.
    static func activityName(for trip: TripConfig) -> DeviceActivityName {
        DeviceActivityName(TripKey.activityName(for: trip.id, kind: trip.kind))
    }

    /// What the system watches: a regular trip's start and end times, repeating daily, or the exact start and end
    /// of a trip started by hand.
    static func schedule(for trip: TripConfig, calendar: Calendar) -> DeviceActivitySchedule {
        switch trip.timing {
        case .regular(let regular):
            return DeviceActivitySchedule(
                intervalStart: DateComponents(hour: regular.start.hour, minute: regular.start.minute),
                intervalEnd: DateComponents(hour: regular.end.hour, minute: regular.end.minute),
                repeats: true
            )
        case .manual(let start, let end):
            let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
            return DeviceActivitySchedule(
                intervalStart: calendar.dateComponents(parts, from: start),
                intervalEnd: calendar.dateComponents(parts, from: end),
                repeats: false
            )
        }
    }

    /// Starts monitoring, unless the same schedule is already registered.
    /// Registering again during an interval can make the system call the monitor's start again.
    static func register(_ trip: TripConfig, calendar: Calendar) throws {
        let center = DeviceActivityCenter()
        let name = activityName(for: trip)
        let schedule = schedule(for: trip, calendar: calendar)
        if center.schedule(for: name) == schedule { return }
        try center.startMonitoring(name, during: schedule)
        Log.trips.info("Registered \(name.rawValue, privacy: .public)")
    }

    /// Stops monitoring a trip.
    static func unregister(_ trip: TripConfig) {
        DeviceActivityCenter().stopMonitoring([activityName(for: trip)])
    }

    /// Our activities that are registered but have no trip.
    static func orphans(keeping trips: [TripConfig]) -> [DeviceActivityName] {
        let wanted = Set(trips.map { activityName(for: $0) })
        return DeviceActivityCenter().activities.filter { name in
            TripKey.parse(activityName: name.rawValue) != nil && !wanted.contains(name)
        }
    }
}
