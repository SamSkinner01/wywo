import Core
import DeviceActivity
import FamilyControls
import Foundation
import Observation
import UserNotifications

/// Asks the screen to show the "get back in early" sheet for one trip.
struct EndEarlyRequest: Identifiable, Equatable {
    let id: UUID
}

struct Message: Identifiable, Equatable {
    let id = UUID()
    let text: String
}

@MainActor
@Observable
final class AppModel {
    enum ScreenTimeAccess: Equatable {
        /// Access was granted before; confirming it after launch.
        case checking
        case granted
        /// Never granted.
        case notYet
        /// Granted once and gone now, for example turned off in Settings.
        case lost
    }

    private(set) var access: ScreenTimeAccess
    var hasScreenTimeAccess: Bool { access == .granted }
    private(set) var trips: [TripConfig] = []
    /// Our activities as the system has them registered, with their next interval. For testing.
    private(set) var registered: [RegisteredSchedule] = []
    private(set) var records: [TripRecord] = []
    /// Newest first.
    private(set) var events: [TripEvent] = []
    private(set) var skippedEventFiles = 0
    private(set) var pairedTagCount = 0
    private(set) var notificationStatus: UNAuthorizationStatus = .notDetermined
    var message: Message?
    var endEarlyRequest: EndEarlyRequest?
    /// What "Go out now" blocks. Remembered between launches.
    var manualSelection: FamilyActivitySelection {
        didSet { saveManualSelection() }
    }
    /// How a trip started by hand can be ended early. Remembered between launches.
    var manualUnlockRule: UnlockRule {
        didSet { UserDefaults.standard.set(manualUnlockRule.rawValue, forKey: Self.manualUnlockRuleKey) }
    }
    /// Testing switch: on iOS 26.5 and later, whether the blocked screen's button opens the app directly
    /// (true) or sends a notification (false).
    var shieldButtonOpensApp: Bool {
        didSet {
            guard let files else { return }
            var settings = SharedSettings.load(files)
            settings.shieldButtonOpensApp = shieldButtonOpensApp
            try? settings.save(files)
        }
    }

    private let files: SharedFiles?
    private let engine: TripEngine?

    init() {
        let files = SharedFiles.current()
        self.files = files
        engine = files.map { TripEngine(files: $0, writer: .app) }
        access = UserDefaults.standard.bool(forKey: Self.hadAccessKey) ? .checking : .notYet
        manualSelection = Self.loadManualSelection()
        manualUnlockRule = UserDefaults.standard.string(forKey: Self.manualUnlockRuleKey).flatMap(UnlockRule.init) ?? .justTap
        shieldButtonOpensApp = files.map { SharedSettings.load($0).shieldButtonOpensApp } ?? true
        observeExtensions()
        refresh()
    }

    /// Called whenever the app comes to the front.
    func becameActive() {
        Task {
            await confirmScreenTimeAccess()
            refresh(catchUp: true)
            takeReturnRequest()
        }
    }

    // MARK: Derived

    var openRecords: [TripRecord] { records.filter { $0.outcome == .inProgress } }
    var regularTrips: [TripConfig] { trips.filter { !$0.isManual } }
    var timeBack: TimeInterval { TripLog.timeBack(records) }
    var isManualTripRunning: Bool { openRecords.contains { trip($0.tripID)?.isManual ?? false } }

    func trip(_ id: UUID) -> TripConfig? { trips.first { $0.id == id } }
    func isRunning(_ tripID: UUID) -> Bool { openRecords.contains { $0.tripID == tripID } }
    func emergencyExitsLeft(now: Date) -> Int { EmergencyExits.remaining(records, now: now, calendar: .current) }

    // MARK: Refresh

    /// Reloads everything from the shared files. With `catchUp`, first repairs anything the monitor missed.
    func refresh(catchUp: Bool = false) {
        guard let files, let engine else {
            message = Message(text: String(localized: "This build can't reach its shared storage. Check the App Group setup."))
            return
        }
        if catchUp { self.catchUp(engine: engine, now: .now) }
        trips = engine.configs.load()
        let read = files.eventLog.readAll()
        events = read.events.sorted { $0.at > $1.at }
        skippedEventFiles = read.skipped
        records = TripLog.records(from: read.events)
        pairedTagCount = UnlockKeys(files: files).tagHashes.count
        let center = DeviceActivityCenter()
        registered = center.activities.compactMap { name in
            TripKey.parse(activityName: name.rawValue).map {
                RegisteredSchedule(id: name.rawValue, tripID: $0.tripID, kind: $0.kind, next: center.schedule(for: name)?.nextInterval)
            }
        }
        Task { await refreshNotificationStatus() }
    }

    private func catchUp(engine: TripEngine, now: Date) {
        let calendar = Calendar.current
        var trips = engine.configs.load()
        // Runs whose end the monitor missed: finish them at their planned end.
        for (tripID, state) in engine.runs.all() where TripRunMachine.isOverdue(state, now: now) {
            Log.trips.notice("Catching up a missed end for \(tripID, privacy: .public)")
            let kind = trips.first { $0.id == tripID }?.kind ?? .regular
            engine.intervalEnded(tripID: tripID, kind: kind, now: now, timeZone: .current)
        }
        if hasScreenTimeAccess {
            // Regular trips that should be running now. Ended or already-running runs are left alone.
            for trip in trips where trip.regularSchedule != nil {
                if engine.intervalStarted(tripID: trip.id, now: now, calendar: calendar) {
                    Log.trips.notice("Catching up a missed start for \(trip.id, privacy: .public)")
                }
            }
        }
        // Trips started by hand that are over: forget their settings and free their activity slot.
        let over = trips.filter { $0.isManual && engine.runs.state(for: $0.id)?.phase != .open }
        if !over.isEmpty {
            for trip in over {
                Schedules.unregister(trip)
                engine.runs.remove(for: trip.id)
            }
            trips.removeAll { trip in over.contains { $0.id == trip.id } }
            try? engine.configs.save(trips)
        }
        // Trips started by hand share one store. With none running, it must be empty.
        if !trips.contains(where: { $0.isManual && engine.runs.state(for: $0.id)?.phase == .open }) {
            Shielding.clearHandStartedTrips()
        }
        if hasScreenTimeAccess {
            // Registrations can vanish, for example after Screen Time access was turned off and on again.
            for trip in trips where trip.regularSchedule != nil {
                do {
                    try Schedules.register(trip, calendar: calendar)
                } catch {
                    Log.trips.error("Couldn't register \(trip.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
                }
            }
            let orphans = Schedules.orphans(keeping: trips)
            if !orphans.isEmpty { DeviceActivityCenter().stopMonitoring(orphans) }
        }
    }

    private func observeExtensions() {
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let model = Unmanaged<AppModel>.fromOpaque(observer).takeUnretainedValue()
                Task { @MainActor in model.refresh() }
            },
            SharedFilesChanged.name as CFString,
            nil,
            .deliverImmediately
        )
    }

    // MARK: Screen Time access

    /// Asks for Screen Time access if needed. Called when the app picker is about to open.
    func ensureScreenTimeAccess() async -> Bool {
        if hasScreenTimeAccess { return true }
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        } catch {
            Log.trips.error("Screen Time authorization failed: \(error.localizedDescription, privacy: .public)")
            message = Message(text: String(localized: "Screen Time access wasn't turned on. Trips need it to close apps."))
        }
        updateScreenTimeAccess()
        if hasScreenTimeAccess {
            refresh(catchUp: true)
            // Decided 2026-12-23: ask for notifications at setup, not after the first finished trip,
            // because the blocked screen's button can depend on them. M0 has no setup flow yet,
            // so ask right after Screen Time access is granted.
            await requestNotifications()
        }
        return hasScreenTimeAccess
    }

    /// Apple: the status reads "not determined" after every launch until `requestAuthorization` succeeds,
    /// and asking again doesn't prompt while access is still granted. So if access was ever granted,
    /// ask again at launch: that confirms it silently, or notices that it was turned off.
    private func confirmScreenTimeAccess() async {
        if !Self.isApproved(AuthorizationCenter.shared.authorizationStatus), UserDefaults.standard.bool(forKey: Self.hadAccessKey) {
            do {
                try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            } catch {
                Log.trips.notice("Screen Time access not confirmed: \(error.localizedDescription, privacy: .public)")
            }
        }
        updateScreenTimeAccess()
    }

    private func updateScreenTimeAccess() {
        if Self.isApproved(AuthorizationCenter.shared.authorizationStatus) {
            UserDefaults.standard.set(true, forKey: Self.hadAccessKey)
            access = .granted
        } else {
            access = UserDefaults.standard.bool(forKey: Self.hadAccessKey) ? .lost : .notYet
        }
    }

    private static func isApproved(_ status: AuthorizationStatus) -> Bool {
        if status == .approved { return true }
        if #available(iOS 26.4, *), status == .approvedWithDataAccess { return true }
        return false
    }

    private static let hadAccessKey = "hadScreenTimeAccess"

    // MARK: Trips

    func startManualTrip(minutes: Int) {
        guard let engine else { return }
        guard hasScreenTimeAccess else {
            message = Message(text: String(localized: "Turn on Screen Time access first."))
            return
        }
        guard !isManualTripRunning else {
            message = Message(text: String(localized: "You're already out. Get back in before starting another trip."))
            return
        }
        guard !Self.isEmpty(manualSelection) else {
            message = Message(text: String(localized: "Choose at least one app or website."))
            return
        }
        guard !Self.isOverLimit(manualSelection) else {
            message = Message(text: Self.overLimitText)
            return
        }
        guard minutes >= RegularSchedule.minimumMinutes else { return }
        let now = Date.now
        let trip = TripConfig(
            id: UUID(),
            name: String(localized: "Out now"),
            timing: .manual(start: now, end: now.addingTimeInterval(TimeInterval(minutes * 60))),
            selection: manualSelection,
            unlockRule: manualUnlockRule
        )
        guard addAndRegister(trip, engine: engine) else { return }
        engine.intervalStarted(tripID: trip.id, now: now, calendar: .current)
        refresh()
    }

    /// Saves a new regular trip and registers it. Returns false and sets `message` if it can't.
    func addRegularTrip(name: String, schedule: RegularSchedule, selection: FamilyActivitySelection, unlockRule: UnlockRule) -> Bool {
        guard let engine else { return false }
        guard hasScreenTimeAccess else {
            message = Message(text: String(localized: "Turn on Screen Time access first."))
            return false
        }
        if let problem = schedule.problems.first {
            message = Message(text: Self.describe(problem))
            return false
        }
        guard !Self.isEmpty(selection) else {
            message = Message(text: String(localized: "Choose at least one app or website."))
            return false
        }
        guard !Self.isOverLimit(selection) else {
            message = Message(text: Self.overLimitText)
            return false
        }
        // Keep one activity free for a trip started by hand.
        guard regularTrips.count < Schedules.maximumActivities - 1 else {
            message = Message(text: String(localized: "You have as many regular trips as the phone allows."))
            return false
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trip = TripConfig(
            id: UUID(),
            name: trimmed.isEmpty ? String(localized: "Regular trip") : String(trimmed.prefix(60)),
            timing: .regular(schedule),
            selection: selection,
            unlockRule: unlockRule
        )
        guard addAndRegister(trip, engine: engine) else { return false }
        refresh(catchUp: true)
        return true
    }

    /// Deleting is refused while the trip is running, so it can't be used to get back in.
    func deleteRegularTrip(_ tripID: UUID) {
        guard let engine, let trip = trip(tripID), !isRunning(tripID) else { return }
        Schedules.unregister(trip)
        Shielding.clear(tripID: tripID, kind: trip.kind)
        engine.runs.remove(for: tripID)
        try? engine.configs.save(engine.configs.load().filter { $0.id != tripID })
        refresh()
    }

    private func addAndRegister(_ trip: TripConfig, engine: TripEngine) -> Bool {
        let before = engine.configs.load()
        do {
            // Settings first: registering can call the monitor at once, and it must find them.
            try engine.configs.save(before + [trip])
            try Schedules.register(trip, calendar: .current)
            return true
        } catch {
            try? engine.configs.save(before)
            message = Message(text: Self.describe(error))
            return false
        }
    }

    // MARK: Getting back in early

    func openEndEarly(tripID: UUID?) {
        if let files { try? FileManager.default.removeItem(at: files.returnRequestFile) }
        refresh(catchUp: true)
        if let tripID, isRunning(tripID) {
            endEarlyRequest = EndEarlyRequest(id: tripID)
        } else if let first = openRecords.first {
            endEarlyRequest = EndEarlyRequest(id: first.tripID)
        }
    }

    /// The blocked screen's button leaves a request. If it's fresh, open that trip's sheet.
    private func takeReturnRequest() {
        guard let files, let request = files.read(ReturnRequest.self, from: files.returnRequestFile) else { return }
        try? FileManager.default.removeItem(at: files.returnRequestFile)
        let age = Date.now.timeIntervalSince(request.at)
        guard age >= -60, age < ReturnRequest.freshFor else { return }
        openEndEarly(tripID: request.tripID)
    }

    func endEarly(_ tripID: UUID, method: EndMethod) {
        guard let engine, let trip = trip(tripID), trip.unlockRule.allows(method) else { return }
        if method == .emergency, emergencyExitsLeft(now: .now) == 0 { return }
        engine.endEarly(tripID: tripID, kind: trip.kind, method: method, now: .now, timeZone: .current)
        if trip.isManual {
            Schedules.unregister(trip)
        }
        endEarlyRequest = nil
        refresh(catchUp: true)
    }

    func endEarlyWithTag(_ tripID: UUID) async {
        guard let files else { return }
        let hashes = UnlockKeys(files: files).tagHashes
        guard !hashes.isEmpty else {
            message = Message(text: String(localized: "No tag is paired yet. Use an emergency exit, or pair a tag after this trip."))
            return
        }
        do {
            try await NFCTagSession.scan { UnlockSecret.matches($0, storedHashes: hashes) }
            endEarly(tripID, method: .nfcTag)
        } catch NFCTagSession.Failure.cancelled, NFCTagSession.Failure.wrongTag {
            // The scanning sheet already said what happened.
        } catch {
            message = Message(text: Self.describe(error))
        }
    }

    // MARK: Tags

    var canUseNFC: Bool { NFCTagSession.isAvailable }

    func pairTag() async {
        guard let files else { return }
        let token = UnlockSecret.makeToken()
        do {
            try await NFCTagSession.write(token: token)
            try UnlockKeys(files: files).add(tagHash: UnlockSecret.hash(token))
        } catch NFCTagSession.Failure.cancelled {
            return
        } catch let failure as NFCTagSession.Failure {
            Log.trips.error("Pairing failed: \(String(describing: failure), privacy: .public)")
        } catch {
            message = Message(text: Self.describe(error))
        }
        refresh()
    }

    func forgetAllTags() {
        guard let files else { return }
        try? UnlockKeys(files: files).removeAll()
        refresh()
    }

    // MARK: Notifications

    func requestNotifications() async {
        await refreshNotificationStatus()
        guard notificationStatus == .notDetermined else { return }
        do {
            _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            Log.trips.error("Notification authorization failed: \(error.localizedDescription, privacy: .public)")
        }
        await refreshNotificationStatus()
    }

    private func refreshNotificationStatus() async {
        notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    // MARK: Helpers

    static func isEmpty(_ selection: FamilyActivitySelection) -> Bool {
        selection.applicationTokens.isEmpty && selection.categoryTokens.isEmpty && selection.webDomainTokens.isEmpty
    }

    static func isOverLimit(_ selection: FamilyActivitySelection) -> Bool {
        selection.applicationTokens.count > Shielding.maximumTokens || selection.webDomainTokens.count > Shielding.maximumTokens
    }

    static var overLimitText: String {
        String(localized: "A trip can close up to \(Shielding.maximumTokens) apps and \(Shielding.maximumTokens) websites. Choose fewer, or choose a whole category.")
    }

    static func describe(_ problem: RegularSchedule.Problem) -> String {
        switch problem {
        case .noDays: String(localized: "Choose at least one day.")
        case .startEqualsEnd: String(localized: "Out at and Back at can't be the same time.")
        case .tooShort: String(localized: "A trip needs to be at least 20 minutes.")
        }
    }

    static func describe(_ error: any Error) -> String {
        switch error {
        case DeviceActivityCenter.MonitoringError.excessiveActivities:
            String(localized: "The phone can't watch any more trips. Delete one first.")
        case DeviceActivityCenter.MonitoringError.intervalTooShort:
            String(localized: "A trip needs to be at least 20 minutes.")
        case DeviceActivityCenter.MonitoringError.intervalTooLong:
            String(localized: "A trip can't be longer than a week.")
        case DeviceActivityCenter.MonitoringError.unauthorized:
            String(localized: "Turn on Screen Time access first.")
        case NFCTagSession.Failure.unavailable:
            String(localized: "This phone can't read NFC tags.")
        default:
            String(localized: "Something went wrong: \(error.localizedDescription)")
        }
    }

    private static let manualSelectionKey = "manualSelection"
    private static let manualUnlockRuleKey = "manualUnlockRule"

    private static func loadManualSelection() -> FamilyActivitySelection {
        guard let data = UserDefaults.standard.data(forKey: manualSelectionKey),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else {
            return FamilyActivitySelection()
        }
        return selection
    }

    private func saveManualSelection() {
        if let data = try? JSONEncoder().encode(manualSelection) {
            UserDefaults.standard.set(data, forKey: Self.manualSelectionKey)
        }
    }
}

/// An activity as the system has it registered. For checking schedules by hand.
struct RegisteredSchedule: Identifiable {
    let id: String
    let tripID: UUID
    let kind: TripKey.Kind
    let next: DateInterval?
}
