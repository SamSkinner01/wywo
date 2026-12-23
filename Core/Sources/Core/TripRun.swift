import Foundation

/// The latest run of one trip, kept in a small file so the monitor extension can act
/// without reading the whole log. The log stays the truth; this only makes starts and ends idempotent.
public struct TripRunState: Hashable, Sendable, Codable {
    public enum Phase: String, Hashable, Sendable, Codable {
        case open
        case closed
    }

    public var occurrenceID: String
    public var phase: Phase
    public var startedAt: Date
    public var plannedEnd: Date

    public init(occurrenceID: String, phase: Phase, startedAt: Date, plannedEnd: Date) {
        self.occurrenceID = occurrenceID
        self.phase = phase
        self.startedAt = startedAt
        self.plannedEnd = plannedEnd
    }
}

/// Decisions for the start and end of a trip's interval. Pure, so both the app and the monitor agree.
public enum TripRunMachine {
    public enum StartDecision: Hashable, Sendable {
        /// Apply the block and write a `started` event. If `finishingPrevious` is set,
        /// an earlier run was never closed: write its `finished` event first, at that run's planned end.
        case begin(finishingPrevious: TripRunState?)
        /// Already running: apply the block again, write nothing.
        case reapply
        /// This run already ended (early or on time). Do nothing, so an ended trip never restarts.
        case ignore
    }

    public static func onStart(current: TripRunState?, occurrenceID: String) -> StartDecision {
        guard let current else { return .begin(finishingPrevious: nil) }
        if current.occurrenceID == occurrenceID {
            return current.phase == .open ? .reapply : .ignore
        }
        return .begin(finishingPrevious: current.phase == .open ? current : nil)
    }

    public enum EndDecision: Hashable, Sendable {
        /// Write `finished` for this run at `at`.
        case finish(occurrenceID: String, at: Date)
        /// Nothing is open: the trip ended early, or never started on this day.
        case nothing
    }

    /// The end time is the earlier of now and the planned end, so a late callback never adds time.
    public static func onEnd(current: TripRunState?, now: Date) -> EndDecision {
        guard let current, current.phase == .open else { return .nothing }
        return .finish(occurrenceID: current.occurrenceID, at: min(now, current.plannedEnd))
    }

    /// Runs whose planned end has passed by more than `grace` and are still open: the monitor missed them.
    public static func isOverdue(_ state: TripRunState, now: Date, grace: TimeInterval = 120) -> Bool {
        state.phase == .open && now > state.plannedEnd.addingTimeInterval(grace)
    }
}

/// Names for DeviceActivity activities and ManagedSettings stores.
///
/// Each trip has its own activity, named so the monitor can tell a regular trip from one started by hand.
/// Stores are limited (50 per process), so only regular trips get their own store. Trips started by hand
/// run one at a time and share a single store, instead of leaving a new store behind every time.
public enum TripKey {
    public enum Kind: String, Hashable, Sendable {
        case regular
        case manual
    }

    private static let regularPrefix = "trip."
    private static let manualPrefix = "manual."

    public static let manualStoreName = "manual"

    public static func activityName(for tripID: UUID, kind: Kind) -> String {
        (kind == .regular ? regularPrefix : manualPrefix) + tripID.uuidString
    }

    public static func parse(activityName name: String) -> (tripID: UUID, kind: Kind)? {
        for (prefix, kind) in [(regularPrefix, Kind.regular), (manualPrefix, Kind.manual)] where name.hasPrefix(prefix) {
            return UUID(uuidString: String(name.dropFirst(prefix.count))).map { ($0, kind) }
        }
        return nil
    }

    public static func storeName(for tripID: UUID, kind: Kind) -> String {
        kind == .regular ? regularPrefix + tripID.uuidString : manualStoreName
    }
}
