import Foundation
@testable import Core

/// A calendar fixed to one time zone, so tests never depend on the machine running them.
func calendar(_ zone: String, firstWeekday: Int = 1) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.firstWeekday = firstWeekday
    return calendar
}

/// A local wall-clock moment in `calendar`'s time zone.
func moment(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, in calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

func clock(_ hour: Int, _ minute: Int = 0) -> ClockTime {
    ClockTime(hour: hour, minute: minute)!
}

func days(_ numbers: Int...) -> Set<Weekday> {
    Set(numbers.compactMap(Weekday.init))
}

/// Deterministic generator for tests (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension TripEvent {
    static func make(
        _ kind: Kind,
        trip: UUID,
        occurrence: String? = nil,
        at: Date,
        zone: String = "America/New_York",
        plannedEnd: Date? = nil,
        method: EndMethod? = nil,
        writer: EventWriter = .app
    ) -> TripEvent {
        TripEvent(
            kind: kind,
            tripID: trip,
            occurrenceID: occurrence ?? OccurrenceID.manual(tripID: trip),
            at: at,
            timeZoneID: zone,
            plannedEnd: plannedEnd ?? (kind == .started ? at.addingTimeInterval(3600) : nil),
            method: method ?? (kind == .endedEarly ? .justTap : nil),
            writer: writer
        )
    }
}
