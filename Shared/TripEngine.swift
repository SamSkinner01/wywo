import Core
import FamilyControls
import Foundation
import ManagedSettings

/// Applies and removes a trip's block. Each regular trip has its own named store, and trips started
/// by hand share one, so when trips overlap, everything either one blocks stays blocked until its own trip ends.
enum Shielding {
    /// Apple lets a store shield at most 50 apps, and at most 50 websites. Typed websites have their own limit of
    /// 50, `Websites.maximum`.
    static let maximumTokens = 50

    /// A regular trip's own store, or the one that trips started by hand share.
    static func store(for tripID: UUID, kind: TripKey.Kind) -> ManagedSettingsStore {
        ManagedSettingsStore(named: ManagedSettingsStore.Name(TripKey.storeName(for: tripID, kind: kind)))
    }

    /// Blocks what a trip closes, in its store. Apps and websites from Apple's picker get our blocked screen, and
    /// each chosen category shields both its apps and its websites. Typed websites go to Apple's web filter, which
    /// shows Safari's own blocked page and turns off private browsing while it's set.
    static func apply(_ trip: TripConfig) {
        let store = store(for: trip.id, kind: trip.kind)
        let selection = trip.selection
        let categories = selection.categoryTokens
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = categories.isEmpty ? nil : .specific(categories)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
        store.shield.webDomainCategories = categories.isEmpty ? nil : .specific(categories)
        let domains = Websites.cleaned(trip.websites)
        store.webContent.blockedByFilter = domains.isEmpty ? nil : .specific(Set(domains.map { WebDomain(domain: $0) }))
    }

    /// Empties the trip's store. For a trip started by hand, that's the store they all share.
    static func clear(tripID: UUID, kind: TripKey.Kind) {
        store(for: tripID, kind: kind).clearAllSettings()
    }

    /// Empties the store that trips started by hand share.
    static func clearHandStartedTrips() {
        ManagedSettingsStore(named: ManagedSettingsStore.Name(TripKey.manualStoreName)).clearAllSettings()
    }
}

/// Starts and ends trips. Used by the monitor extension on schedule, and by the app
/// when the user starts a trip, ends one early, or opens the app after something was missed.
/// Every step is safe to repeat.
struct TripEngine {
    /// The shared files it reads and writes.
    let files: SharedFiles
    /// Which process is running it, recorded in every event it appends.
    let writer: EventWriter
    /// Called after a trip finishes on time, with the local day it belongs to.
    /// The monitor schedules the morning notice here, because the app may not be running.
    var finished: ((DayKey) -> Void)?

    /// Every trip's settings.
    var configs: TripConfigStore { TripConfigStore(files: files) }
    /// Every trip's latest run.
    var runs: RunStateStore { RunStateStore(files: files) }

    /// A trip's interval has started, or may have. Blocks and logs the start if it's due and hasn't already ended.
    ///
    /// Returns true only if it began a new run. If the trip's previous run was still open, that run is logged as
    /// finished at its planned end first. If this run is already open, the block is applied again and nothing is logged.
    @discardableResult
    func intervalStarted(tripID: UUID, now: Date, calendar: Calendar) -> Bool {
        guard let config = configs.trip(tripID) else {
            Log.trips.error("Start for unknown trip \(tripID, privacy: .public)")
            return false
        }
        guard config.isActive else { return false }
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
            Shielding.apply(config)
            return false
        case .begin(let previous):
            if let previous {
                append(.finished, tripID: tripID, occurrenceID: previous.occurrenceID, at: previous.plannedEnd, timeZone: calendar.timeZone)
                finished?(Days.day(endingAt: previous.plannedEnd, timeZoneID: calendar.timeZone.identifier, calendar: calendar))
            }
            Shielding.apply(config)
            let state = TripRunState(occurrenceID: occurrenceID, phase: .open, startedAt: now, plannedEnd: plannedEnd)
            save(state, tripID: tripID)
            append(.started, tripID: tripID, occurrenceID: occurrenceID, at: now, timeZone: calendar.timeZone, plannedEnd: plannedEnd)
            SharedFilesChanged.post()
            return true
        }
    }

    /// A trip's interval has ended. Always lifts the block; logs the end if the trip was still open.
    func intervalEnded(tripID: UUID, kind: TripKey.Kind, now: Date, timeZone: TimeZone) {
        Shielding.clear(tripID: tripID, kind: kind)
        let current = runs.state(for: tripID)
        guard case .finish(let occurrenceID, let at) = TripRunMachine.onEnd(current: current, now: now),
              var state = current else { return }
        append(.finished, tripID: tripID, occurrenceID: occurrenceID, at: at, timeZone: timeZone)
        state.phase = .closed
        save(state, tripID: tripID)
        finished?(Days.day(endingAt: at, timeZoneID: timeZone.identifier, calendar: Calendar(identifier: .gregorian)))
        SharedFilesChanged.post()
    }

    /// The user got back in before the end. Returns false if the trip wasn't running.
    @discardableResult
    func endEarly(tripID: UUID, kind: TripKey.Kind, method: EndMethod, now: Date, timeZone: TimeZone) -> Bool {
        guard var state = runs.state(for: tripID), state.phase == .open else { return false }
        Shielding.clear(tripID: tripID, kind: kind)
        append(.endedEarly, tripID: tripID, occurrenceID: state.occurrenceID, at: now, timeZone: timeZone, method: method)
        state.phase = .closed
        save(state, tripID: tripID)
        return true
    }

    /// Picks a regular trip up again after an emergency exit: blocks again, and logs a new run that ends at
    /// `resume.end`. The monitor ends it with the trip's interval, as usual.
    ///
    /// Returns false if the trip is off, isn't regular, or its latest run isn't the ended one being picked up.
    @discardableResult
    func resume(_ resume: Resuming.Resume, now: Date, timeZone: TimeZone) -> Bool {
        guard let config = configs.trip(resume.tripID), config.kind == .regular, config.isActive,
              let current = runs.state(for: resume.tripID), current.phase == .closed,
              current.occurrenceID == resume.resumes, now < resume.end else { return false }
        Shielding.apply(config)
        save(TripRunState(occurrenceID: resume.occurrenceID, phase: .open, startedAt: now, plannedEnd: resume.end), tripID: resume.tripID)
        append(.started, tripID: resume.tripID, occurrenceID: resume.occurrenceID, at: now, timeZone: timeZone, plannedEnd: resume.end)
        SharedFilesChanged.post()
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
