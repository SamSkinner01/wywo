import Foundation

/// Picking a regular trip up again after it ended early, until its scheduled end.
///
/// Any way back in can be followed by picking the trip up: the trip's own rule or an emergency exit. The ended run
/// stays ended early, and an emergency exit still counts toward ``EmergencyExits/perMonth``. Picking it up starts a
/// new run with its own ID (``OccurrenceID/resumed(_:number:)``) that ends when the original was due to. If that run
/// finishes, it earns the day like any finished trip. The traveler stays the same.
public enum Resuming {
    /// A run that can be picked up again, and the new run to start.
    public struct Resume: Hashable, Sendable {
        /// The trip.
        public let tripID: UUID
        /// The ended run it continues.
        public let resumes: String
        /// The new run's ID.
        public let occurrenceID: String
        /// When the new run ends: the trip's scheduled end.
        public let end: Date
    }

    /// The least time that must be left to pick a run up: the shortest trip, so every stamp still takes at least that long.
    public static let minimumLeft = TimeInterval(RegularSchedule.minimumMinutes * 60)

    /// What can be picked up again at `now` for a regular trip, if anything.
    ///
    /// That's the trip's latest run, if it ended early in any way, its scheduled time is still under way, and at
    /// least ``minimumLeft`` is left. A run picked up and ended early again can be picked up again.
    public static func resumable(
        _ records: [TripRecord],
        tripID: UUID,
        schedule: RegularSchedule,
        now: Date,
        calendar: Calendar
    ) -> Resume? {
        guard let latest = records.filter({ $0.tripID == tripID }).max(by: { ($0.start, $0.occurrenceID) < ($1.start, $1.occurrenceID) }),
              case .endedEarly = latest.outcome,
              let occurrence = schedule.occurrence(inProgressAt: now, calendar: calendar, earlyTolerance: 0),
              OccurrenceID.base(of: latest.occurrenceID) == OccurrenceID.regular(tripID: tripID, startDay: occurrence.startDay),
              occurrence.end.timeIntervalSince(now) >= minimumLeft
        else { return nil }
        let number = OccurrenceID.resumeNumber(of: latest.occurrenceID) + 1
        return Resume(
            tripID: tripID,
            resumes: latest.occurrenceID,
            occurrenceID: OccurrenceID.resumed(latest.occurrenceID, number: number),
            end: occurrence.end
        )
    }
}
