import Core
import Foundation
import Observation

/// Days, stamps, places and the streak, derived from the trip log. Stamps and place visits are saved
/// as they happen; everything else is worked out again on every refresh.
@MainActor
@Observable
final class Journey {
    /// The screen to show after a trip ends.
    struct Return: Identifiable, Equatable {
        enum Kind: Equatable {
            /// The day's first finished trip: a place, a letter, a postcard side and a stamp.
            case firstOfDay(PlaceVisit)
            /// A later trip that day: a short line and the time back.
            case later
            /// A short, kind line. No stamp.
            case endedEarly
        }

        var id: String { record.occurrenceID }
        let record: TripRecord
        let kind: Kind
        /// The local day the trip belongs to.
        let day: DayKey
        /// Who went out.
        let traveler: Traveler
        /// A generated letter for the day's place, if one was made ahead. Otherwise the written one is shown.
        var letter: String? = nil
    }

    private(set) var profile = Profile()
    let catalog: PlaceCatalog
    private(set) var stamps: [DayKey: StampRecord] = [:]
    /// Oldest first.
    private(set) var visits: [PlaceVisit] = []
    private(set) var earned: [EarnedDay] = []
    private(set) var streak = Streak(count: 0, restDays: [])
    private(set) var today: DayKey
    private(set) var pendingReturn: Return?
    private(set) var pendingTravelerStamp: DayKey?

    private let files: SharedFiles?
    let writer = LetterWriter()

    init(files: SharedFiles?) {
        self.files = files
        catalog = Self.loadCatalog()
        today = DayKey(.now, calendar: .current)
        profile = files?.profile.load() ?? Profile()
    }

    nonisolated static func loadCatalog() -> PlaceCatalog {
        guard let url = Bundle.main.url(forResource: "places", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? PlaceCatalog(json: data) else {
            Log.files.error("Couldn't read places.json")
            return PlaceCatalog(places: [])
        }
        return catalog
    }

    // MARK: Derived

    var earnedDays: Set<DayKey> { Set(earned.map(\.day)) }
    /// Where the passport starts: the day the user set the app up, or an earlier trip's day if there is one.
    /// Days before it aren't missed days.
    var startDay: DayKey {
        let firstTrip = earned.map(\.day).min() ?? today
        return min(profile.startedOn ?? firstTrip, firstTrip)
    }
    var readyIDs: Set<String> { Set(catalog.ready.map(\.id)) }

    func visit(for day: DayKey) -> PlaceVisit? { visits.first { $0.day == day } }
    func earnedDay(for day: DayKey) -> EarnedDay? { earned.first { $0.day == day } }
    func place(_ id: String) -> Place? { catalog.place(id) }

    func canStamp(_ day: DayKey) -> Bool {
        Stamping.canStamp(day, earned: earnedDays, stamps: stamps, today: today)
    }

    /// What a day brings: its visit if it's earned, otherwise the next in the user's order.
    /// Showing it doesn't use it up.
    func destination(for day: DayKey) -> PlaceVisit {
        visit(for: day) ?? Itinerary.nextVisit(for: day, order: profile.placeOrder, ready: readyIDs, visits: visits)
    }

    /// Where a trip is heading: what the day it ends on brings.
    func destination(for record: TripRecord) -> PlaceVisit {
        destination(for: Days.day(headingFor: record, calendar: .current))
    }

    /// Who's out on a trip, or was. Nobody chooses; see `Travelers`.
    func traveler(for record: TripRecord) -> Traveler {
        Travelers.forTrip(record.occurrenceID, seed: profile.seed)
    }

    /// Who brought back a day's visit, and stamps it if the user doesn't: the traveler of the trip that earned it.
    func traveler(forDay day: DayKey) -> Traveler {
        earnedDay(for: day).map { Travelers.forTrip($0.occurrenceID, seed: profile.seed) } ?? .penny
    }

    /// The letter a day's visit brought, to read again from the passport: the generated one if it had one,
    /// otherwise the written one.
    func letter(forDay day: DayKey) -> String? {
        guard let visit = visit(for: day) else { return nil }
        return writer.claimedLetter(for: day) ?? Letters.letter(for: visit, place: place(visit.placeID), traveler: traveler(forDay: day))
    }

    /// One of the user's goals, the same every time for this key, as it reads mid-sentence ("sleep better").
    /// Nil if there are none.
    func goal(for key: String) -> String? {
        let goal = Seeded.element(of: profile.goals, key: "goal:\(key)", seed: profile.seed).map(GoalText.inSentence)
        return goal?.isEmpty == false ? goal : nil
    }


    /// True once every ready place has been visited.
    var placesUsedUp: Bool {
        let used = Set(visits.filter { $0.kind == .place }.map(\.placeID))
        return readyIDs.isSubset(of: used)
    }

    // MARK: Refresh

    func update(records: [TripRecord], now: Date) {
        guard let files else { return }
        let calendar = Calendar.current
        today = DayKey(now, calendar: calendar)
        var profile = files.profile.load()
        var changed = false
        if profile.seed == 0 {
            profile.seed = UInt64.random(in: 1 ... .max)
            changed = true
        }
        let order = Itinerary.extend(profile.placeOrder, with: catalog.ready.map(\.id), seed: profile.seed)
        if order != profile.placeOrder {
            profile.placeOrder = order
            changed = true
        }

        earned = Days.earned(records, calendar: calendar)
        if profile.setupDone, profile.startedOn == nil {
            // Set up before the start day was kept: the first trip's day stands in for it.
            profile.startedOn = earned.map(\.day).min() ?? today
            changed = true
        }
        var stamps = Stamping.resolve(files.stamps.all())
        var visits = Itinerary.resolve(files.visits.all())
        if profile.setupDone {
            let missed = Stamping.catchUp(earned: earned.map(\.day), stamps: stamps, today: today, stampForMe: profile.stampForMe, now: now)
            for record in missed {
                save(record, files: files)
                stamps[record.day] = record
            }
            let fresh = Itinerary.assign(earned: earned.map(\.day), order: profile.placeOrder, ready: readyIDs, visits: visits)
            for visit in fresh {
                do {
                    try files.visits.save(visit, for: visit.day)
                } catch {
                    Log.files.error("Couldn't save a visit: \(error.localizedDescription, privacy: .public)")
                }
                visits.append(visit)
            }
        }
        self.stamps = stamps
        self.visits = visits.sorted { $0.number < $1.number }
        // The return below asks who went out, which uses the seed.
        self.profile = profile

        if profile.setupDone {
            // Only the latest trip gets a return screen. Older ones are passed over.
            let seen = Set(profile.seenReturns)
            let unseen = records
                .filter { $0.endedAt != nil && !seen.contains($0.occurrenceID) }
                .sorted { ($0.endedAt ?? .distantPast, $0.occurrenceID) < ($1.endedAt ?? .distantPast, $1.occurrenceID) }
            if unseen.count > 1 {
                profile.seenReturns = Self.trimmed(profile.seenReturns + unseen.dropLast().map(\.occurrenceID))
                changed = true
            }
            pendingReturn = unseen.last.flatMap { makeReturn($0, calendar: calendar) }
            let shownThrough = profile.travelerStampShownThrough
            pendingTravelerStamp = stamps.values
                .filter { record in record.by == .traveler && shownThrough.map { record.day > $0 } ?? true }
                .map(\.day)
                .max()
        } else {
            pendingReturn = nil
            pendingTravelerStamp = nil
        }

        if changed { save(profile, files: files) }
        self.profile = profile
        streak = Streak.current(earned: earnedDays, today: today, restDays: profile.restDays, firstWeekday: calendar.firstWeekday)
        scheduleTodaysNotice(files: files, now: now, calendar: calendar)
        if profile.setupDone {
            let next = Itinerary.upcoming(order: profile.placeOrder, ready: readyIDs, visits: self.visits, count: Self.lettersAhead)
            writer.fillAhead(next.compactMap(place), catalog: catalog)
        }
    }

    /// How many places ahead get generated letters, for each traveler.
    static let lettersAhead = 2

    private func makeReturn(_ record: TripRecord, calendar: Calendar) -> Return? {
        guard let day = Days.day(of: record, calendar: calendar) else { return nil }
        let traveler = traveler(for: record)
        switch record.outcome {
        case .inProgress:
            return nil
        case .endedEarly:
            return Return(record: record, kind: .endedEarly, day: day, traveler: traveler)
        case .finished:
            if earnedDay(for: day)?.occurrenceID == record.occurrenceID, let visit = visit(for: day) {
                // Only new places get a generated letter; return visits and everyday stamps keep their lines.
                let letter = visit.kind == .place ? place(visit.placeID).flatMap { writer.letter(for: day, place: $0, traveler: traveler) } : nil
                return Return(record: record, kind: .firstOfDay(visit), day: day, traveler: traveler, letter: letter)
            }
            return Return(record: record, kind: .later, day: day, traveler: traveler)
        }
    }

    /// If today is earned and not stamped yet, make sure the 8:00 AM notice is waiting, with the streak in it.
    private func scheduleTodaysNotice(files: SharedFiles, now: Date, calendar: Calendar) {
        guard profile.setupDone, profile.stampForMe, earnedDays.contains(today), stamps[today] == nil else { return }
        MorningNotices.schedule(
            for: today,
            files: files,
            now: now,
            calendar: calendar,
            title: Letters.noticeTitle(traveler(forDay: today)),
            body: Letters.noticeBody(traveler(forDay: today), streak: streak.count)
        )
    }

    // MARK: Actions

    /// Presses the stamp for an earned day. Returns false if it can't be stamped.
    @discardableResult
    func stamp(_ day: DayKey, now: Date) -> Bool {
        guard let files, canStamp(day) else { return false }
        let record = StampRecord(day: day, by: .user, at: now)
        save(record, files: files)
        stamps[day] = record
        MorningNotices.cancel(for: day)
        return true
    }

    func finishReturn() {
        guard let pending = pendingReturn else { return }
        edit { $0.seenReturns = Self.trimmed($0.seenReturns + [pending.id]) }
        pendingReturn = nil
    }

    func finishTravelerStamp() {
        guard let day = pendingTravelerStamp else { return }
        edit { $0.travelerStampShownThrough = day }
        pendingTravelerStamp = nil
        // Seen in the app, so the 8:00 AM notice about it would be news already told.
        MorningNotices.cancel(for: day)
    }

    /// Ends setup. Trips that ended before it get no return screen.
    func finishSetup(goals: [String], endedTrips: [String]) {
        edit {
            $0.setupDone = true
            $0.startedOn = $0.startedOn ?? today
            $0.goals = Profile.cleanGoals(goals)
            $0.seenReturns = Self.trimmed($0.seenReturns + endedTrips)
        }
    }

    func setGoals(_ goals: [String]) { edit { $0.goals = Profile.cleanGoals(goals) } }
    func setStampThunk(_ on: Bool) { edit { $0.stampThunk = on } }

    func setRestDays(_ on: Bool) {
        edit { $0.restDays = on }
        streak = Streak.current(earned: earnedDays, today: today, restDays: on, firstWeekday: Calendar.current.firstWeekday)
    }

    func setStampForMe(_ on: Bool) {
        edit { $0.stampForMe = on }
        if !on { MorningNotices.cancel(for: today) }
    }

    private func edit(_ change: (inout Profile) -> Void) {
        guard let files else { return }
        var profile = files.profile.load()
        change(&profile)
        save(profile, files: files)
        self.profile = profile
    }

    private func save(_ profile: Profile, files: SharedFiles) {
        do {
            try files.profile.save(profile)
        } catch {
            Log.files.error("Couldn't save the profile: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func save(_ record: StampRecord, files: SharedFiles) {
        do {
            try files.stamps.save(record, for: record.day)
        } catch {
            Log.files.error("Couldn't save a stamp: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func trimmed(_ ids: [String]) -> [String] {
        Array(ids.suffix(Profile.seenReturnsKept))
    }
}
