import Foundation

/// Which ended trip gets a return screen. Only one does at a time.
public enum Returns {
    /// The return due, and the ended runs passed over, which the app marks as seen.
    public struct Pick: Hashable, Sendable {
        /// The run whose return screen is shown. Nil if every ended run has been seen.
        public let due: TripRecord?
        /// Every other ended run not seen yet, by occurrence ID, in the order they ended.
        public let passedOver: [String]

        /// A pick with these parts.
        public init(due: TripRecord?, passedOver: [String]) {
            self.due = due
            self.passedOver = passedOver
        }
    }

    /// Picks the return to show from the ended runs not seen yet.
    ///
    /// It's the latest to end, unless the run that earned that run's day hasn't been seen either. That run comes
    /// back instead, so a later trip on the same day never hides the day's letter, place and stamp. A run still
    /// going is never due: the app shows the "out" screen until it ends (see ``CoverOrder``).
    ///
    /// - Parameters:
    ///   - records: every run, from ``TripLog/records(from:)``.
    ///   - seen: occurrence IDs of the runs whose return was already shown or passed over.
    ///   - earned: the earned days, from ``Days/earned(_:calendar:)``.
    ///   - calendar: the calendar the days were counted in.
    public static func pick(_ records: [TripRecord], seen: Set<String>, earned: [EarnedDay], calendar: Calendar) -> Pick {
        let unseen = records
            .filter { $0.endedAt != nil && !seen.contains($0.occurrenceID) }
            .sorted { ($0.endedAt ?? .distantPast, $0.occurrenceID) < ($1.endedAt ?? .distantPast, $1.occurrenceID) }
        guard let latest = unseen.last else { return Pick(due: nil, passedOver: []) }
        var due = latest
        if let day = Days.day(of: latest, calendar: calendar),
           let earner = earned.first(where: { $0.day == day }),
           let first = unseen.first(where: { $0.occurrenceID == earner.occurrenceID }) {
            due = first
        }
        return Pick(due: due, passedOver: unseen.map(\.occurrenceID).filter { $0 != due.occurrenceID })
    }
}

/// What the app shows over the passport when several things are due at once.
public enum CoverOrder {
    /// A full-screen view shown over the passport, in the order they come.
    public enum Cover: Int, Hashable, Sendable, CaseIterable, Comparable {
        /// Getting back in early, which the user just asked for.
        case gettingBackIn
        /// The "out" screen, while any trip runs.
        case out
        /// An ended trip's return: its letter, then the stamp.
        case returnTrip
        /// A day the traveler stamped because nobody did.
        case travelerStamp

        public static func < (lhs: Cover, rhs: Cover) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// The one to show: getting back in, then the "out" screen while a trip runs, then a return, then a traveler's
    /// stamp. So an earlier trip that wasn't stamped, or whose return wasn't seen, never covers a trip that's running.
    public static func first(of due: Set<Cover>) -> Cover? { due.min() }
}
