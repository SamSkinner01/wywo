import Core
import DeviceActivity
import FamilyControls
import Foundation
import Observation
import StoreKit
import UserNotifications

/// Asks the screen to show "Want Penny back early?" for one trip.
struct EndEarlyRequest: Identifiable, Equatable {
    /// The trip's ID.
    let id: UUID
}

/// Something to tell the user, shown as an alert over the current screen. Set when an action is refused or fails.
struct Message: Identifiable, Equatable {
    let id = UUID()
    /// What the alert says, already localized.
    let text: String
}

/// A regular trip being made or changed.
struct TripDraft: Equatable {
    /// The trip being changed. Nil for a new one.
    var id: UUID?
    /// As typed. Saving trims it and cuts it to 40 characters; a blank one is saved as "Regular trip".
    var name: String
    /// When it runs.
    var schedule: RegularSchedule
    /// What it closes, from Apple's picker.
    var selection: FamilyActivitySelection
    /// Websites typed in by hand, as domains.
    var websites: [String] = []
    /// How it can be ended early.
    var unlockRule: UnlockRule
    /// The tags or codes chosen to end it, by hash. Empty: any paired one.
    var unlockKeys: Set<String> = []

    /// Weekdays, 9:00 to 5:00, as in the setup design.
    static func standard(selection: FamilyActivitySelection = FamilyActivitySelection(), websites: [String] = []) -> TripDraft {
        TripDraft(
            id: nil,
            name: "",
            schedule: RegularSchedule(days: Set((2...6).compactMap(Weekday.init)), start: ClockTime(hour: 9, minute: 0)!, end: ClockTime(hour: 17, minute: 0)!),
            selection: selection,
            websites: websites,
            unlockRule: .justTap
        )
    }

    /// A draft with these settings. By default it has no typed websites, and any paired tag or code ends it.
    init(id: UUID?, name: String, schedule: RegularSchedule, selection: FamilyActivitySelection, websites: [String] = [],
         unlockRule: UnlockRule, unlockKeys: Set<String> = []) {
        self.id = id
        self.name = name
        self.schedule = schedule
        self.selection = selection
        self.websites = websites
        self.unlockRule = unlockRule
        self.unlockKeys = unlockKeys
    }

    /// A draft of a saved regular trip, to change it. Nil for a trip started by hand.
    init?(trip: TripConfig) {
        guard let schedule = trip.regularSchedule else { return nil }
        self.init(id: trip.id, name: trip.name, schedule: schedule, selection: trip.selection, websites: trip.websites,
                  unlockRule: trip.unlockRule, unlockKeys: trip.unlockKeys ?? [])
    }
}

/// The full-screen view on top of the passport, if any. Only one at a time, in the order `CoverOrder` gives.
enum Cover: Identifiable, Equatable {
    /// "Want Penny back early?" for a running trip, by its ID.
    case getBackIn(UUID)
    /// The "out" screen while a trip runs, by the occurrence ID of the run that ends last.
    case out(String)
    /// The return screen for a trip that ended, by its occurrence ID.
    case returnTrip(String)
    /// The traveler stamped this day because the user didn't.
    case travelerStamp(DayKey)

    var id: String {
        switch self {
        case .getBackIn(let id): "back.\(id)"
        case .returnTrip(let id): "return.\(id)"
        case .travelerStamp(let day): "stamp.\(day)"
        case .out(let id): "out.\(id)"
        }
    }
}

/// The app's state and actions, shared by every screen through the environment.
///
/// Each ``refresh(catchUp:)`` reads trips, events and paired keys from the shared files, and has ``journey`` work
/// out days, stamps and places again. Extensions say when they've changed the files with ``SharedFilesChanged``.
/// Actions that report a problem set ``message`` instead of throwing. Changing, switching off or deleting a running
/// trip is refused, so none of them can become a way back in.
@MainActor
@Observable
final class AppModel {
    /// Whether trips may block apps, as far as the app knows.
    enum ScreenTimeAccess: Equatable {
        /// Access was granted before; confirming it after launch.
        case checking
        /// Trips can block apps.
        case granted
        /// Never granted.
        case notYet
        /// Granted once and gone now, for example turned off in Settings.
        case lost
    }

    /// Screen Time access, confirmed each time the app comes to the front.
    private(set) var access: ScreenTimeAccess
    /// True only when ``access`` is ``ScreenTimeAccess/granted``.
    var hasScreenTimeAccess: Bool { access == .granted }
    /// Every trip's settings: regular trips, and trips started by hand until catching up removes them after they end.
    private(set) var trips: [TripConfig] = []
    /// Our activities as the system has them registered, with their next interval. For testing.
    private(set) var registered: [RegisteredSchedule] = []
    /// Every run of every trip, worked out from the event log.
    private(set) var records: [TripRecord] = []
    /// Every event in the log, newest first.
    private(set) var events: [TripEvent] = []
    /// How many event files couldn't be read on the last refresh.
    private(set) var skippedEventFiles = 0
    /// Paired NFC tags, in the order they were paired.
    private(set) var pairedTags: [PairedKey] = []
    /// Paired QR codes, in the order they were paired.
    private(set) var pairedCodes: [PairedKey] = []
    /// How many NFC tags are paired.
    var pairedTagCount: Int { pairedTags.count }
    /// How many QR codes are paired.
    var pairedCodeCount: Int { pairedCodes.count }
    /// Whether the app may send notifications. Checked again on every refresh.
    private(set) var notificationStatus: UNAuthorizationStatus = .notDetermined
    /// The alert to show, if any. Cleared when the alert closes.
    var message: Message?
    /// Set to show "Want Penny back early?" for a running trip. Cleared once that trip isn't running.
    var endEarlyRequest: EndEarlyRequest?
    /// "Show me around", while it's showing: its offer, a step, or the goals at the end.
    var tour: Tour?
    /// Whether Settings offers For testing: debug builds and TestFlight uploads only. See ``checkForTesting()``.
    private(set) var showsTesting = false
    /// What "Go out" blocks, from Apple's picker. Remembered between launches.
    var manualSelection: FamilyActivitySelection {
        didSet { saveManualSelection() }
    }
    /// The websites "Go out" blocks, typed in by hand. Remembered between launches.
    var manualWebsites: [String] {
        didSet { UserDefaults.standard.set(manualWebsites, forKey: Self.manualWebsitesKey) }
    }
    /// Developer mode, in debug builds only: emergency exits never run out. Each one is still logged, so it counts
    /// toward the month again once this is off. Release builds ignore the saved value.
    var unlimitedEmergencyExits: Bool {
        didSet { UserDefaults.standard.set(unlimitedEmergencyExits, forKey: Self.unlimitedExitsKey) }
    }
    /// How a trip started by hand can be ended early. Remembered between launches.
    var manualUnlockRule: UnlockRule {
        didSet { UserDefaults.standard.set(manualUnlockRule.rawValue, forKey: Self.manualUnlockRuleKey) }
    }
    /// When each running trip's 5-minute wait is up, by occurrence ID. Kept across leaving and relaunching the app.
    private var waitEnds: [String: Date] {
        didSet { UserDefaults.standard.set(waitEnds.mapValues(\.timeIntervalSince1970), forKey: Self.waitEndsKey) }
    }
    /// Testing switch: on iOS 26.5 and later, whether the blocked screen's button opens the app directly
    /// (true) or sends a notification (false). Saved in ``SharedSettings``, where the extension reads it.
    var shieldButtonOpensApp: Bool {
        didSet {
            guard let files else { return }
            var settings = SharedSettings.load(files)
            settings.shieldButtonOpensApp = shieldButtonOpensApp
            try? settings.save(files)
        }
    }

    /// Days, stamps, places and the streak.
    let journey: Journey
    private let files: SharedFiles?
    private let engine: TripEngine?
    /// False if the App Group isn't set up. The app then shows only a "Something's missing" screen.
    var hasSharedFiles: Bool { files != nil }

    /// Loads everything from the shared files and starts listening for changes from the extensions.
    /// In debug builds, a `-sample` launch fills the files with sample data first (see ``SampleData``).
    init() {
        let files = SharedFiles.current()
        #if DEBUG
        if let files { SampleData.seed(files: files) }
        #endif
        self.files = files
        engine = files.map { TripEngine(files: $0, writer: .app) }
        journey = Journey(files: files)
        access = UserDefaults.standard.bool(forKey: Self.hadAccessKey) ? .checking : .notYet
        manualSelection = Self.loadManualSelection()
        manualWebsites = Websites.cleaned(UserDefaults.standard.stringArray(forKey: Self.manualWebsitesKey) ?? [])
        manualUnlockRule = UserDefaults.standard.string(forKey: Self.manualUnlockRuleKey).flatMap(UnlockRule.init) ?? .justTap
        #if DEBUG
        unlimitedEmergencyExits = UserDefaults.standard.bool(forKey: Self.unlimitedExitsKey)
        #else
        unlimitedEmergencyExits = false
        #endif
        waitEnds = (UserDefaults.standard.dictionary(forKey: Self.waitEndsKey) as? [String: Double] ?? [:])
            .mapValues(Date.init(timeIntervalSince1970:))
        shieldButtonOpensApp = files.map { SharedSettings.load($0).shieldButtonOpensApp } ?? true
        observeExtensions()
        refresh()
        #if DEBUG
        SampleData.afterLaunch(self)
        #endif
    }

    /// Confirms Screen Time access, catches up on anything the monitor missed, then takes any fresh request the
    /// blocked screen left. Called whenever the app comes to the front.
    func becameActive() {
        Task {
            await checkForTesting()
            await confirmScreenTimeAccess()
            refresh(catchUp: true)
            takeReturnRequest()
        }
    }

    // MARK: Derived

    /// Runs still in progress.
    var openRecords: [TripRecord] { records.filter { $0.outcome == .inProgress } }
    /// Trips that run on a schedule.
    var regularTrips: [TripConfig] { trips.filter { !$0.isManual } }
    /// The length of every trip that has ended, early or not, added up.
    var timeBack: TimeInterval { TripLog.timeBack(records) }
    /// True while a trip started by hand is running. Only one may run at a time.
    var isManualTripRunning: Bool { openRecords.contains { trip($0.tripID)?.isManual ?? false } }

    /// A trip's settings, by ID.
    func trip(_ id: UUID) -> TripConfig? { trips.first { $0.id == id } }
    /// True while the trip has a run in progress.
    func isRunning(_ tripID: UUID) -> Bool { openRecords.contains { $0.tripID == tripID } }
    /// Emergency exits left in the calendar month containing `now`.
    func emergencyExitsLeft(now: Date) -> Int { EmergencyExits.remaining(records, now: now, calendar: .current) }
    /// True if an emergency exit can be used at `now`: one is left this month, or developer mode is on.
    func canUseEmergencyExit(now: Date) -> Bool {
        EmergencyExits.canUse(records, now: now, calendar: .current, unlimited: unlimitedEmergencyExits)
    }
    /// The trip's run in progress, if any.
    func openRecord(for tripID: UUID) -> TripRecord? { openRecords.first { $0.tripID == tripID } }

    /// The running trip that ends last, which is how long the user is out.
    var currentOut: TripRecord? { openRecords.max { $0.plannedEnd < $1.plannedEnd } }

    /// What to show over the passport, if anything. Getting back in comes first, then the "out" screen while any
    /// trip runs, then a return, then a traveler's stamp. While a trip runs the app is only the "out" screen: an
    /// earlier trip's letter and stamp wait until it ends.
    var cover: Cover? {
        let request = endEarlyRequest.flatMap { isRunning($0.id) ? $0.id : nil }
        let out = currentOut
        let pending = journey.pendingReturn
        let day = journey.pendingTravelerStamp
        var due: Set<CoverOrder.Cover> = []
        if request != nil { due.insert(.gettingBackIn) }
        if out != nil { due.insert(.out) }
        if pending != nil { due.insert(.returnTrip) }
        if day != nil { due.insert(.travelerStamp) }
        switch CoverOrder.first(of: due) {
        case .gettingBackIn: return request.map(Cover.getBackIn)
        case .out: return out.map { .out($0.occurrenceID) }
        case .returnTrip: return pending.map { .returnTrip($0.id) }
        case .travelerStamp: return day.map(Cover.travelerStamp)
        case nil: return nil
        }
    }

    /// Records that a cover was closed. Each kind remembers that differently.
    func coverClosed(_ cover: Cover) {
        switch cover {
        case .getBackIn: endEarlyRequest = nil
        case .returnTrip: journey.finishReturn()
        case .travelerStamp: journey.finishTravelerStamp()
        case .out: break // It stays until the trip ends.
        }
    }

    // MARK: Refresh

    /// Reloads everything from the shared files. With `catchUp`, first repairs anything the monitor missed.
    func refresh(catchUp: Bool = false) {
        guard let files, let engine else { return }
        if catchUp { self.catchUp(engine: engine, now: .now) }
        trips = engine.configs.load()
        let read = files.eventLog.readAll()
        events = read.events.sorted { $0.at > $1.at }
        skippedEventFiles = read.skipped
        records = TripLog.records(from: read.events)
        let keys = UnlockKeys(files: files)
        pairedTags = keys.tags
        pairedCodes = keys.codes
        let center = DeviceActivityCenter()
        registered = center.activities.compactMap { name in
            TripKey.parse(activityName: name.rawValue).map {
                RegisteredSchedule(id: name.rawValue, tripID: $0.tripID, kind: $0.kind, next: center.schedule(for: name)?.nextInterval)
            }
        }
        journey.update(records: records, now: .now)
        if let request = endEarlyRequest, !isRunning(request.id) { endEarlyRequest = nil }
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
            for trip in trips where trip.regularSchedule != nil && trip.isOn {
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
            for trip in trips where trip.regularSchedule != nil && trip.isOn {
                do {
                    try Schedules.register(trip, calendar: calendar)
                } catch {
                    Log.trips.error("Couldn't register \(trip.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
                }
            }
            let orphans = Schedules.orphans(keeping: trips.filter(\.isActive))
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
    ///
    /// Returns true if access is granted. If asking fails, sets ``message``.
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

    // MARK: Show me around

    /// Offers "Show me around" if it hasn't been offered yet and nothing covers the passport.
    func offerTourIfNew() {
        guard tour == nil, cover == nil, !journey.profile.tourOffered else { return }
        tour = .offer
    }

    /// Starts "Show me around" at its first step: from its offer, or from Settings.
    func startTour() {
        if !journey.profile.tourOffered { journey.markTourOffered() }
        tour = .step(0)
    }

    /// The next step, then the goals, then done.
    func nextTourStep() {
        switch tour {
        case .offer: startTour()
        case .step(let index): tour = TourStep.all.indices.contains(index + 1) ? .step(index + 1) : .goals
        case .goals, nil: endTour()
        }
    }

    /// Ends "Show me around", or skips it. It isn't offered again on its own.
    func endTour() {
        if !journey.profile.tourOffered { journey.markTourOffered() }
        tour = nil
    }

    /// Shows For testing in debug builds, and in builds `scripts/testflight.sh` uploads for TestFlight, which it
    /// compiles with `TESTFLIGHT`. The build submitted to App Review (`--for-review`) leaves it out: App Review
    /// runs apps in StoreKit's sandbox, as TestFlight does, so the sandbox alone can't keep it from the reviewer.
    ///
    /// A `TESTFLIGHT` build still checks for the sandbox, so it never shows For testing if it reaches the App Store
    /// by mistake. Hidden while StoreKit can't tell, such as offline on a first launch; asked again on the next
    /// activation.
    func checkForTesting() async {
        #if DEBUG
        showsTesting = true
        #elseif TESTFLIGHT
        guard !showsTesting, case .verified(let transaction)? = try? await AppTransaction.shared else { return }
        showsTesting = transaction.environment == .sandbox
        #endif
    }

    // MARK: Trips

    /// Starts a trip from "Go out" that runs until `end`. Returns false and sets `message` if it can't.
    @discardableResult
    func startManualTrip(until end: Date) -> Bool {
        guard let engine else { return false }
        guard hasScreenTimeAccess else {
            message = Message(text: String(localized: "Turn on Screen Time access first."))
            return false
        }
        guard !isManualTripRunning else {
            message = Message(text: String(localized: "You're already out. Get back in before starting another trip."))
            return false
        }
        guard !Self.isEmpty(manualSelection, websites: manualWebsites) else {
            message = Message(text: String(localized: "Choose at least one app or website."))
            return false
        }
        guard !Self.isOverLimit(manualSelection) else {
            message = Message(text: Self.overLimitText)
            return false
        }
        guard canUse(manualUnlockRule) else {
            message = Message(text: Self.pairFirstText(manualUnlockRule))
            return false
        }
        let now = Date.now
        guard end.timeIntervalSince(now) >= TimeInterval(RegularSchedule.minimumMinutes * 60) else {
            message = Message(text: String(localized: "A trip is at least 20 minutes."))
            return false
        }
        let trip = TripConfig(
            id: UUID(),
            name: String(localized: "Out now"),
            timing: .manual(start: now, end: end),
            selection: manualSelection,
            websites: Websites.cleaned(manualWebsites),
            unlockRule: manualUnlockRule
        )
        guard addAndRegister(trip, engine: engine) else { return false }
        engine.intervalStarted(tripID: trip.id, now: now, calendar: .current)
        refresh()
        return true
    }

    /// Saves a new or changed regular trip and registers it. Returns false and sets `message` if it can't.
    /// A running trip can't be changed, so changing it can't become a way back in.
    func saveRegularTrip(_ draft: TripDraft) -> Bool {
        guard let engine else { return false }
        guard hasScreenTimeAccess else {
            message = Message(text: String(localized: "Turn on Screen Time access first."))
            return false
        }
        if let problem = draft.schedule.problems.first {
            message = Message(text: Self.describe(problem))
            return false
        }
        guard !Self.isEmpty(draft.selection, websites: draft.websites) else {
            message = Message(text: String(localized: "Choose at least one app or website."))
            return false
        }
        guard !Self.isOverLimit(draft.selection) else {
            message = Message(text: Self.overLimitText)
            return false
        }
        guard canUse(draft.unlockRule) else {
            message = Message(text: Self.pairFirstText(draft.unlockRule))
            return false
        }
        let trimmed = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? String(localized: "Regular trip") : String(trimmed.prefix(40))

        if let id = draft.id, let existing = trip(id) {
            guard !isRunning(id) else {
                message = Message(text: String(localized: "You can change this trip after it ends."))
                return false
            }
            var changed = existing
            changed.name = name
            changed.timing = .regular(draft.schedule)
            changed.selection = draft.selection
            changed.websites = Websites.cleaned(draft.websites)
            changed.unlockRule = draft.unlockRule
            changed.unlockKeys = chosenKeys(in: draft)
            let before = engine.configs.load()
            do {
                try engine.configs.save(before.map { $0.id == id ? changed : $0 })
                if changed.isOn { try Schedules.register(changed, calendar: .current) }
            } catch {
                try? engine.configs.save(before)
                message = Message(text: Self.describe(error))
                return false
            }
        } else {
            // Keep one activity free for a trip started by hand.
            guard regularTrips.filter(\.isOn).count < Schedules.maximumActivities - 1 else {
                message = Message(text: String(localized: "You have as many regular trips as the phone allows."))
                return false
            }
            let trip = TripConfig(id: UUID(), name: name, timing: .regular(draft.schedule), selection: draft.selection,
                                  websites: Websites.cleaned(draft.websites), unlockRule: draft.unlockRule,
                                  unlockKeys: chosenKeys(in: draft))
            guard addAndRegister(trip, engine: engine) else { return false }
        }
        refresh(catchUp: true)
        return true
    }

    /// Switches a regular trip on or off. Refused while it's running.
    func setTrip(_ tripID: UUID, on: Bool) {
        guard let engine, var trip = trip(tripID), trip.isOn != on else { return }
        guard !isRunning(tripID) else {
            message = Message(text: String(localized: "You can switch this trip off after it ends."))
            return
        }
        if on {
            guard hasScreenTimeAccess else {
                message = Message(text: String(localized: "Turn on Screen Time access first."))
                return
            }
            guard regularTrips.filter(\.isOn).count < Schedules.maximumActivities - 1 else {
                message = Message(text: String(localized: "You have as many regular trips as the phone allows."))
                return
            }
            guard canUse(trip.unlockRule) else {
                message = Message(text: Self.pairFirstText(trip.unlockRule))
                return
            }
        }
        trip.isOn = on
        let before = engine.configs.load()
        do {
            try engine.configs.save(before.map { $0.id == tripID ? trip : $0 })
            if on {
                try Schedules.register(trip, calendar: .current)
            } else {
                Schedules.unregister(trip)
                Shielding.clear(tripID: tripID, kind: trip.kind)
            }
        } catch {
            try? engine.configs.save(before)
            message = Message(text: Self.describe(error))
        }
        refresh(catchUp: true)
    }

    /// Deletes a regular trip and lifts its block. Its events stay, so what it earned stays in the passport.
    /// Refused while the trip is running, so it can't be used to get back in.
    func deleteRegularTrip(_ tripID: UUID) {
        guard let engine, let trip = trip(tripID) else { return }
        guard !isRunning(tripID) else {
            message = Message(text: String(localized: "You can delete this trip after it ends."))
            return
        }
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

    /// Opens "Want Penny back early?" for a trip, or for the running trip that ends last if that one isn't running.
    ///
    /// Called when the blocked screen's notification is tapped, and for a fresh request it left. Removes the request
    /// file so it isn't taken twice. It catches up first, so a trip that has just ended isn't offered.
    func openEndEarly(tripID: UUID?) {
        if let files { try? FileManager.default.removeItem(at: files.returnRequestFile) }
        refresh(catchUp: true)
        if let tripID, isRunning(tripID) {
            endEarlyRequest = EndEarlyRequest(id: tripID)
        } else if let out = currentOut {
            endEarlyRequest = EndEarlyRequest(id: out.tripID)
        }
    }

    /// The blocked screen's button leaves a request. If it's fresh, open that trip's screen.
    private func takeReturnRequest() {
        guard let files, let request = files.read(ReturnRequest.self, from: files.returnRequestFile) else { return }
        try? FileManager.default.removeItem(at: files.returnRequestFile)
        let age = Date.now.timeIntervalSince(request.at)
        guard age >= -60, age < ReturnRequest.freshFor else { return }
        openEndEarly(tripID: request.tripID)
    }

    /// Ends a running trip early.
    ///
    /// Does nothing if the trip's rule doesn't allow `method`, or for an emergency exit with none left this month
    /// (unless developer mode is on).
    /// A trip started by hand is also unregistered, to free its activity.
    func endEarly(_ tripID: UUID, method: EndMethod) {
        guard let engine, let trip = trip(tripID), trip.unlockRule.allows(method) else { return }
        if method == .emergency, !canUseEmergencyExit(now: .now) { return }
        engine.endEarly(tripID: tripID, kind: trip.kind, method: method, now: .now, timeZone: .current)
        if trip.isManual {
            Schedules.unregister(trip)
        }
        endEarlyRequest = nil
        refresh(catchUp: true)
    }

    /// Regular trips that ended early, in any way, and can be picked up again at `now`, soonest end first.
    /// None without Screen Time access, which picking up needs.
    func resumable(now: Date) -> [Resuming.Resume] {
        #if DEBUG
        // Sample data has no Screen Time access in the simulator, but should still show the button.
        guard hasScreenTimeAccess || SampleData.screen != nil else { return [] }
        #else
        guard hasScreenTimeAccess else { return [] }
        #endif
        return regularTrips.filter(\.isOn).compactMap { trip in
            trip.regularSchedule.flatMap { Resuming.resumable(records, tripID: trip.id, schedule: $0, now: now, calendar: .current) }
        }
        .sorted { $0.end < $1.end }
    }

    /// Picks a regular trip up again after it ended early, until its scheduled end. If its "came back early"
    /// letter is still showing, that closes, and the "out" screen takes over.
    func resume(_ tripID: UUID) {
        guard let engine, let resume = resumable(now: .now).first(where: { $0.tripID == tripID }) else {
            refresh()
            return
        }
        if engine.resume(resume, now: .now, timeZone: .current), journey.pendingReturn?.id == resume.resumes {
            journey.finishReturn()
        }
        refresh(catchUp: true)
    }

    /// Scans an NFC tag, and ends the trip if it's one that ends it.
    ///
    /// With no tag paired, sets ``message`` instead. A cancelled scan or the wrong tag ends quietly, because the
    /// scanning sheet already said what happened. Other failures set ``message``.
    func endEarlyWithTag(_ tripID: UUID) async {
        guard let files else { return }
        let paired = UnlockKeys(files: files).tagHashes
        guard !paired.isEmpty else {
            message = Message(text: String(localized: "No tag is paired yet. Use an emergency exit, or pair a tag after this trip."))
            return
        }
        let chosen = trip(tripID)?.unlockKeys
        do {
            try await NFCTagSession.scan { UnlockSecret.verdict(for: $0, paired: paired, chosen: chosen) }
            endEarly(tripID, method: .nfcTag)
        } catch NFCTagSession.Failure.cancelled, NFCTagSession.Failure.wrongTag {
            // The scanning sheet already said what happened.
        } catch let failure as NFCTagSession.Failure {
            lastNFCProblem = Self.nfcProblem("Scanning", failure)
        } catch {
            lastNFCProblem = "Scanning: " + NFCTagSession.describe(error)
            message = Message(text: Self.describe(error))
        }
    }

    /// The last NFC pairing or scan that failed, in Core NFC's words, for the For testing screen. Not saved.
    private(set) var lastNFCProblem: String?

    private static func nfcProblem(_ what: String, _ failure: NFCTagSession.Failure) -> String {
        if case .failed(let detail) = failure { return "\(what): \(detail)" }
        return "\(what): \(failure)"
    }

    /// True if at least one QR code is paired.
    var hasPairedCode: Bool { pairedCodeCount > 0 }

    /// Checks a scanned QR code, and ends the trip if it's one that ends it. Returns the verdict, so the scanner
    /// can say why it refused.
    func endEarlyWithCode(_ tripID: UUID, payload: String) -> UnlockSecret.Verdict {
        guard let files, let token = UnlockSecret.token(fromScanned: payload) else { return .notPaired }
        let verdict = UnlockSecret.verdict(for: token, paired: UnlockKeys(files: files).codeHashes, chosen: trip(tripID)?.unlockKeys)
        if verdict == .accepted { endEarly(tripID, method: .qrCode) }
        return verdict
    }

    // MARK: Tags and codes

    /// True if this phone can read NFC tags.
    var canUseNFC: Bool { NFCTagSession.isAvailable }

    /// Writes a new token to a tag and pairs it. Returns it, so the user can name it.
    func pairTag() async -> PairedKey? {
        guard let files else { return nil }
        let token = UnlockSecret.makeToken()
        var key: PairedKey?
        do {
            try await NFCTagSession.write(token: token)
            key = try UnlockKeys(files: files).add(.tag, hash: UnlockSecret.hash(token))
            lastNFCProblem = nil
        } catch NFCTagSession.Failure.cancelled {
            return nil
        } catch let failure as NFCTagSession.Failure {
            // The scanning sheet already said what happened.
            Log.trips.error("Pairing failed: \(String(describing: failure), privacy: .public)")
            lastNFCProblem = Self.nfcProblem("Pairing", failure)
        } catch {
            lastNFCProblem = "Pairing: " + NFCTagSession.describe(error)
            message = Message(text: Self.describe(error))
        }
        refresh()
        return key
    }

    /// Pairs a QR code the user has kept (printed, saved or shared). Only the token's hash is stored.
    /// Returns it, so the user can name it.
    func pairCode(token: Data) -> PairedKey? {
        guard let files, pairedCode(for: token) == nil else { return nil }
        var key: PairedKey?
        do {
            key = try UnlockKeys(files: files).add(.code, hash: UnlockSecret.hash(token))
        } catch {
            message = Message(text: Self.describe(error))
        }
        refresh()
        return key
    }

    /// Pairs a QR code the user already had, such as one on a poster or a box, from its scanned text. Only the hash of
    /// the token it stands for is stored (see `UnlockSecret.token(fromScanned:)`). Nil if it's empty or already paired.
    func pairScannedCode(_ payload: String) -> PairedKey? {
        UnlockSecret.token(fromScanned: payload).flatMap(pairCode(token:))
    }

    /// The paired code a scanned QR code is, if it's paired already.
    func pairedCode(forScanned payload: String) -> PairedKey? {
        UnlockSecret.token(fromScanned: payload).flatMap(pairedCode(for:))
    }

    private func pairedCode(for token: Data) -> PairedKey? {
        let hash = UnlockSecret.hash(token)
        return pairedCodes.first { $0.hash == hash }
    }

    /// Renames a paired tag or code. A blank name is ignored.
    func rename(_ key: PairedKey, to name: String) {
        guard let files else { return }
        do {
            try UnlockKeys(files: files).rename(key, to: name)
        } catch {
            message = Message(text: Self.describe(error))
        }
        refresh()
    }

    /// Forgets a paired tag or code. Trips that chose it go on with the others they chose, or with any if it was
    /// their only one.
    ///
    /// Refused for the last tag, or the last code, while a regular trip that's on ends with one: that trip could
    /// then only be ended by an emergency exit.
    func forget(_ key: PairedKey) {
        guard let files else { return }
        let rule: UnlockRule = key.kind == .tag ? .nfcTag : .qrCode
        let needing = tripsNeedingLast(key)
        guard needing.isEmpty else {
            let names = needing.map(\.name).formatted(.list(type: .and))
            message = Message(text: rule == .nfcTag
                ? String(localized: "\(names) ends with a tag, and this is your last one. Change how it ends, or switch it off, first.")
                : String(localized: "\(names) ends with a QR code, and this is your last one. Change how it ends, or switch it off, first."))
            return
        }
        try? UnlockKeys(files: files).forget(key)
        refresh()
    }

    /// Regular trips that are on and would be left with nothing to end them if `key` were forgotten: it's the last
    /// of its kind, and they end with that kind.
    func tripsNeedingLast(_ key: PairedKey) -> [TripConfig] {
        let rule: UnlockRule = key.kind == .tag ? .nfcTag : .qrCode
        guard pairedKeys(for: rule).map(\.hash) == [key.hash] else { return [] }
        return regularTrips.filter { $0.isOn && $0.unlockRule == rule }
    }

    /// True if a trip can use `rule` now: it needs nothing paired, or a tag or code of its kind is paired.
    func canUse(_ rule: UnlockRule) -> Bool {
        rule.isUsable(pairedTags: pairedTagCount, pairedCodes: pairedCodeCount)
    }

    /// Says to pair a tag, or make a QR code, before a trip can use one.
    static func pairFirstText(_ rule: UnlockRule) -> String {
        rule == .qrCode
            ? String(localized: "Pair a QR code first, in Settings under Tags and codes. Or pick another way back in.")
            : String(localized: "Pair a tag first, in Settings under Tags and codes. Or pick another way back in.")
    }

    /// The tags for a tag trip, the codes for a code trip, and none for the other rules.
    func pairedKeys(for rule: UnlockRule) -> [PairedKey] {
        switch rule {
        case .nfcTag: pairedTags
        case .qrCode: pairedCodes
        case .justTap, .waitFiveMinutes: []
        }
    }

    /// The keys a trip chose that are still paired, in pairing order. Empty if it takes any
    /// (see `UnlockSecret.accepted`): a key paired later ends it only then.
    func chosenKeys(for trip: TripConfig) -> [PairedKey] {
        guard let chosen = trip.unlockKeys else { return [] }
        return pairedKeys(for: trip.unlockRule).filter { chosen.contains($0.hash) }
    }

    /// Regular trips that chose only this key, so forgetting it means they take any again.
    func tripsChoosingOnly(_ key: PairedKey) -> [TripConfig] {
        regularTrips.filter { chosenKeys(for: $0).map(\.hash) == [key.hash] }
    }

    /// What a draft saves: its chosen keys that are paired for its rule, or nil for any.
    private func chosenKeys(in draft: TripDraft) -> Set<String>? {
        let chosen = draft.unlockKeys.intersection(pairedKeys(for: draft.unlockRule).map(\.hash))
        return chosen.isEmpty ? nil : chosen
    }

    // MARK: Notifications

    /// Asks to send notifications, unless the user has already answered. Called just before the first trip starts
    /// or is saved: the blocked screen's button needs a notification to bring the user back (supervisor, 2026-12-29).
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

    /// True if a selection has no apps, categories or websites, and no websites were typed in.
    static func isEmpty(_ selection: FamilyActivitySelection, websites: [String] = []) -> Bool {
        selection.applicationTokens.isEmpty && selection.categoryTokens.isEmpty && selection.webDomainTokens.isEmpty
            && websites.isEmpty
    }

    /// True if a selection has more apps, or more websites, than one store can shield (``Shielding/maximumTokens``).
    static func isOverLimit(_ selection: FamilyActivitySelection) -> Bool {
        selection.applicationTokens.count > Shielding.maximumTokens || selection.webDomainTokens.count > Shielding.maximumTokens
    }

    /// Says how many apps and websites a trip can close, for when a selection has too many.
    static var overLimitText: String {
        String(localized: "A trip can close up to \(Shielding.maximumTokens) apps and \(Shielding.maximumTokens) websites. Choose fewer, or choose a whole category.")
    }

    /// Says what's wrong with a schedule, in words for the user.
    static func describe(_ problem: RegularSchedule.Problem) -> String {
        switch problem {
        case .noDays: String(localized: "Choose at least one day.")
        case .startEqualsEnd: String(localized: "Out at and Back at can't be the same time.")
        case .tooShort: String(localized: "A trip needs to be at least 20 minutes.")
        }
    }

    /// Says what went wrong, in words for the user. Errors the app doesn't expect get the system's description.
    static func describe(_ error: any Error) -> String {
        switch error {
        case DeviceActivityCenter.MonitoringError.excessiveActivities:
            String(localized: "The phone can't watch any more trips. Switch one off first.")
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
    private static let manualWebsitesKey = "manualWebsites"
    private static let manualUnlockRuleKey = "manualUnlockRule"
    private static let unlimitedExitsKey = "unlimitedEmergencyExits"
    private static let waitEndsKey = "waitEnds"

    // MARK: The 5-minute wait

    /// How long "Wait 5 minutes" waits.
    static let waitLength: TimeInterval = 5 * 60

    /// When the wait to end `tripID`'s current run early is up, if the user started it. Leaving the app doesn't
    /// stop it; "Never mind, stay out" does. Nothing happens when it's up, and no notification is sent: if the user doesn't come back and tap,
    /// the trip runs on.
    func waitEnd(for tripID: UUID) -> Date? {
        openRecord(for: tripID).flatMap { waitEnds[$0.occurrenceID] }
    }

    /// Forgets the wait for `tripID`'s current run, so getting back in early means waiting the full 5 minutes again.
    func cancelWait(for tripID: UUID) {
        guard let run = openRecord(for: tripID), waitEnds[run.occurrenceID] != nil else { return }
        waitEnds[run.occurrenceID] = nil
    }

    /// Starts the 5-minute wait for the trip's current run, from now. Waits for runs that have ended are forgotten.
    func startWait(for tripID: UUID) {
        guard let run = openRecord(for: tripID) else { return }
        let open = Set(openRecords.map(\.occurrenceID))
        var ends = waitEnds.filter { open.contains($0.key) }
        ends[run.occurrenceID] = .now.addingTimeInterval(Self.waitLength)
        waitEnds = ends
    }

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
    /// The activity's name.
    let id: String
    /// The trip the activity's name points to.
    let tripID: UUID
    /// Regular, or started by hand.
    let kind: TripKey.Kind
    /// The next interval, as the system reports it.
    let next: DateInterval?
}
