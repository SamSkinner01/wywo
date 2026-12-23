import Core
import FamilyControls
import Foundation
import ManagedSettings

/// Applies and removes a trip's block. Each trip has its own named store, so when trips overlap,
/// everything either one blocks stays blocked until its own trip ends.
enum Shielding {
    static func store(for tripID: UUID) -> ManagedSettingsStore {
        ManagedSettingsStore(named: ManagedSettingsStore.Name(TripKey.name(for: tripID)))
    }

    static func apply(_ selection: FamilyActivitySelection, tripID: UUID) {
        let store = store(for: tripID)
        let categories = selection.categoryTokens
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = categories.isEmpty ? nil : .specific(categories)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
        store.shield.webDomainCategories = categories.isEmpty ? nil : .specific(categories)
    }

    static func clear(tripID: UUID) {
        store(for: tripID).clearAllSettings()
    }
}

/// Starts and ends trips. Used by the monitor extension on schedule, and by the app
/// when the user starts a trip, ends one early, or opens the app after something was missed.
/// Every step is safe to repeat.
struct TripEngine {
    let files: SharedFiles
    let writer: EventWriter

    var configs: TripConfigStore { TripConfigStore(files: files) }
    var runs: RunStateStore { RunStateStore(files: files) }

    /// A trip's interval has started, or may have. Blocks and logs the start if it's due and hasn't already ended.
    @discardableResult
    func intervalStarted(tripID: UUID, now: Date, calendar: Calendar) -> Bool {
        guard let config = configs.trip(tripID) else {
            Log.trips.error("Start for unknown trip \(tripID, privacy: .public)")
            return false
        }
        let occurrenceID: String
        let plannedEnd: Date
        switch config.timing {
        case .manual(_, let end):
            guard now < end else { return false }
            occurrenceID = OccurrenceID.manual(tripID: tripID)
            plannedEnd = end
        case .regular(let schedule):
            guard let occurrence = schedule.occurrence(inProgressAt: now, calendar: calendar) else {
                Log.trips.info("Trip \(tripID, privacy: .public) not scheduled now")
                return false
            }
            occurrenceID = OccurrenceID.regular(tripID: tripID, startDay: occurrence.startDay)
            plannedEnd = occurrence.end
        }

        switch TripRunMachine.onStart(current: runs.state(for: tripID), occurrenceID: occurrenceID) {
        case .ignore:
            return false
        case .reapply:
            Shielding.apply(config.selection, tripID: tripID)
            return false
        case .begin(let previous):
            if let previous {
                append(.finished, tripID: tripID, occurrenceID: previous.occurrenceID, at: previous.plannedEnd, timeZone: calendar.timeZone)
            }
            Shielding.apply(config.selection, tripID: tripID)
            let state = TripRunState(occurrenceID: occurrenceID, phase: .open, startedAt: now, plannedEnd: plannedEnd)
            save(state, tripID: tripID)
            append(.started, tripID: tripID, occurrenceID: occurrenceID, at: now, timeZone: calendar.timeZone, plannedEnd: plannedEnd)
            SharedFilesChanged.post()
            return true
        }
    }

    /// A trip's interval has ended. Always lifts the block; logs the end if the trip was still open.
    func intervalEnded(tripID: UUID, now: Date, timeZone: TimeZone) {
        Shielding.clear(tripID: tripID)
        let current = runs.state(for: tripID)
        guard case .finish(let occurrenceID, let at) = TripRunMachine.onEnd(current: current, now: now),
              var state = current else { return }
        append(.finished, tripID: tripID, occurrenceID: occurrenceID, at: at, timeZone: timeZone)
        state.phase = .closed
        save(state, tripID: tripID)
        SharedFilesChanged.post()
    }

    /// The user got back in before the end. Returns false if the trip wasn't running.
    @discardableResult
    func endEarly(tripID: UUID, method: EndMethod, now: Date, timeZone: TimeZone) -> Bool {
        guard var state = runs.state(for: tripID), state.phase == .open else { return false }
        Shielding.clear(tripID: tripID)
        append(.endedEarly, tripID: tripID, occurrenceID: state.occurrenceID, at: now, timeZone: timeZone, method: method)
        state.phase = .closed
        save(state, tripID: tripID)
        return true
    }

    private func save(_ state: TripRunState, tripID: UUID) {
        do {
            try runs.save(state, for: tripID)
        } catch {
            Log.files.error("Couldn't save run state: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func append(
        _ kind: TripEvent.Kind,
        tripID: UUID,
        occurrenceID: String,
        at: Date,
        timeZone: TimeZone,
        plannedEnd: Date? = nil,
        method: EndMethod? = nil
    ) {
        let event = TripEvent(
            kind: kind,
            tripID: tripID,
            occurrenceID: occurrenceID,
            at: at,
            timeZoneID: timeZone.identifier,
            plannedEnd: plannedEnd,
            method: method,
            writer: writer
        )
        do {
            try files.eventLog.append(event)
        } catch {
            Log.files.error("Couldn't append event: \(error.localizedDescription, privacy: .public)")
        }
    }
}
