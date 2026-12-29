import Foundation
import SwiftUI

extension SampleData {
    /// `-samplePage postcard` opens the return screen with the letter turned over to the real place. Always false in release builds.
    static var startsOnPostcard: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "samplePage") == "postcard"
        #else
        false
        #endif
    }

    /// `-samplePage stamp` opens the return screen on its stamp page, and `stamped` too, then stamps the day by
    /// itself. Always false in release builds.
    static var startsOnStamp: Bool {
        #if DEBUG
        ["stamp", "stamped"].contains(UserDefaults.standard.string(forKey: "samplePage"))
        #else
        false
        #endif
    }

    /// `-samplePage stamped` and `demo` press the stamp by themselves, to see and record it. Always false in
    /// release builds.
    static var stampsByItself: Bool {
        #if DEBUG
        ["stamped", "demo"].contains(UserDefaults.standard.string(forKey: "samplePage"))
        #else
        false
        #endif
    }

    /// `-samplePage demo` plays the return by itself, to record it: the letter turns over and back, then the stamp
    /// page stamps the day and opens the passport. Always false in release builds.
    static var playsReturnByItself: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "samplePage") == "demo"
        #else
        false
        #endif
    }

    /// `-sampleOpenDay 2` opens the letter from two days ago over the passport. Nil in release builds.
    static var openDayOnLaunch: Int? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "sampleOpenDay").flatMap(Int.init)
        #else
        nil
        #endif
    }

    /// `-sampleMonthBack 1` opens the passport on last month. Nil in release builds.
    static var monthsBackOnLaunch: Int? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "sampleMonthBack").flatMap(Int.init)
        #else
        nil
        #endif
    }

    /// `-sampleTour 3` opens "Show me around" at that step, counting from 1; `offer` and `goals` open its first and
    /// last cards. Nil in release builds.
    @MainActor
    static var tourOnLaunch: Tour? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "sampleTour") {
        case nil: return nil
        case "offer": return .offer
        case "goals": return .goals
        case let number?: return Int(number).map { .step(max(0, $0 - 1)) }
        }
        #else
        nil
        #endif
    }

    /// `-samplePlace bled` sends the sample's latest day to that place, to see its letter and postcard.
    /// Nil in release builds.
    static var placeOnLaunch: String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "samplePlace")
        #else
        nil
        #endif
    }

    /// `-sampleKeys` pairs two tags and two codes with names, and has the sample trips choose the first tag.
    /// False in release builds.
    static var pairsKeys: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "sampleKeys")
        #else
        false
        #endif
    }

    /// `-samplePage websites` opens the typed websites sheet by itself. Always false in release builds.
    static var opensWebsites: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "samplePage") == "websites"
        #else
        false
        #endif
    }

    /// `-sampleScroll bottom` opens every page scrolled to its end, to see what's below the fold, and a number
    /// from 0 to 1 opens it that far down, to frame a screenshot. Always nil in release builds.
    static var scrollAnchor: UnitPoint? {
        #if DEBUG
        let value = UserDefaults.standard.string(forKey: "sampleScroll")
        if value == "bottom" { return .bottom }
        return value.flatMap(Double.init).map { UnitPoint(x: 0.5, y: $0) }
        #else
        nil
        #endif
    }

    /// `-samplePage flip` turns the letter over by itself shortly after the return opens, to record it.
    /// Always false in release builds.
    static var turnsOverByItself: Bool {
        #if DEBUG
        ["flip", "demo"].contains(UserDefaults.standard.string(forKey: "samplePage"))
        #else
        false
        #endif
    }
}

#if !DEBUG
/// Release builds have no sample data. Every launch switch in the extension is off.
enum SampleData {}
#endif

#if DEBUG
import Core
import FamilyControls
import Foundation

/// Debug builds only: fills the shared files with made-up trips so each screen can be seen in the
/// simulator, where trips can't really run. Launch with `-sample <screen>`, where screen is one of
/// `new` (a first launch, with "Show me around" offered), `passport`, `return`, `later`, `early`, `traveler`, `out`,
/// `back`, `exit` and `exitHome` (an emergency exit
/// from a regular trip that can be resumed, on its letter or on the passport), `nextOut` (a trip running while an
/// earlier one today is unseen and unstamped) or `waiting` (today's trip left with "Stamp later").
/// Optional: `-sampleRule nfcTag`, and `-sampleWebsites YES` to give "Go out" three typed websites.
/// Who goes out is picked at random from the seed: `-sampleSeed 7` tries another. This erases the app's shared files first.
enum SampleData {
    /// The screen named by `-sample`. Nil for an ordinary launch.
    static var screen: String? { UserDefaults.standard.string(forKey: "sample") }

    /// Pretend tags and codes: random hashes that no real tag or code carries.
    static func pairKeys(files: SharedFiles) -> PairedKey? {
        let keys = UnlockKeys(files: files)
        var first: PairedKey?
        for (kind, name) in [(PairedKey.Kind.tag, "Desk"), (.tag, "Front door"), (.code, "Fridge"), (.code, "Car")] {
            guard let key = try? keys.add(kind, hash: UnlockSecret.hash(UnlockSecret.makeToken())) else { continue }
            try? keys.rename(key, to: name)
            if first == nil { first = PairedKey(kind: kind, hash: key.hash, name: name) }
        }
        return first
    }

    /// Erases the shared files and fills them for ``SampleData/screen``. Does nothing without `-sample`.
    static func seed(files: SharedFiles) {
        guard let screen else { return }
        let manager = FileManager.default
        for name in ["events", "stamps", "visits", "state", "trips.json", "profile.json", "unlock.json", "return-request.json"] {
            try? manager.removeItem(at: files.root.appending(path: name))
        }
        if screen == "new" {
            // A first launch: nothing saved, so the passport starts today and "Show me around" is offered.
            UserDefaults.standard.set([String](), forKey: "manualWebsites")
            return
        }
        let calendar = Calendar.current
        let now = Date.now
        let zone = TimeZone.current.identifier
        let today = DayKey(now, calendar: calendar)
        var seen: [String] = []
        var earnedDays: Set<DayKey> = []
        let desk = pairsKeys ? pairKeys(files: files) : nil
        // Who goes out, and the return screen's color, come from trip IDs. Made from the seed, they come out the
        // same on every launch, so screenshots and recordings can be made again.
        let seed = max(1, UserDefaults.standard.integer(forKey: "sampleSeed"))
        var made = 0
        func nextID() -> UUID {
            made += 1
            return UUID(uuidString: String(format: "5A3B1E00-%04d-4000-8000-%012d", made, seed)) ?? UUID()
        }

        func trip(endingOn day: DayKey, hours: Double, endHour: Int = 11, early: Bool = false, stamped: Bool = true) {
            guard let start = day.start(in: calendar),
                  let end = calendar.date(bySettingHour: endHour, minute: 0, second: 0, of: start) else { return }
            add(start: end.addingTimeInterval(-hours * 3600), end: end, early: early)
            if stamped, !early {
                try? files.stamps.save(StampRecord(day: day, by: .user, at: end.addingTimeInterval(60)), for: day)
            }
        }

        func add(start: Date, end: Date, early: Bool, markSeen: Bool = true) {
            let id = nextID()
            let occurrence = OccurrenceID.manual(tripID: id)
            try? files.eventLog.append(TripEvent(kind: .started, tripID: id, occurrenceID: occurrence, at: start, timeZoneID: zone, plannedEnd: end, writer: .app))
            try? files.eventLog.append(TripEvent(kind: early ? .endedEarly : .finished, tripID: id, occurrenceID: occurrence, at: end, timeZoneID: zone, method: early ? .justTap : nil, writer: .app))
            if markSeen { seen.append(occurrence) }
            if !early { earnedDays.insert(DayKey(end, calendar: calendar)) }
        }

        // Twelve days out, with a rest day five days ago.
        for offset in 1...13 where offset != 6 {
            trip(endingOn: today.adding(days: -offset), hours: offset % 3 == 0 ? 3 : 2, stamped: !(screen == "traveler" && offset == 1))
        }
        // A few days about a month back, so there's an earlier month to swipe to.
        for offset in 28...31 {
            trip(endingOn: today.adding(days: -offset), hours: 2, stamped: true)
        }

        switch screen {
        case "return":
            add(start: now.addingTimeInterval(-2 * 3600 - 600), end: now.addingTimeInterval(-600), early: false, markSeen: false)
        case "later":
            trip(endingOn: today, hours: 1, endHour: 9)
            add(start: now.addingTimeInterval(-45 * 60 - 300), end: now.addingTimeInterval(-300), early: false, markSeen: false)
        case "early":
            add(start: now.addingTimeInterval(-40 * 60), end: now.addingTimeInterval(-60), early: true, markSeen: false)
        case "waiting":
            add(start: now.addingTimeInterval(-2 * 3600 - 600), end: now.addingTimeInterval(-600), early: false)
        case "out", "back", "nextOut":
            if screen == "nextOut" {
                // Finished an hour ago, not seen or stamped. The "out" screen still comes first.
                add(start: now.addingTimeInterval(-3 * 3600), end: now.addingTimeInterval(-3600), early: false, markSeen: false)
            }
            let id = nextID()
            let end = now.addingTimeInterval(50 * 60)
            let rule = UserDefaults.standard.string(forKey: "sampleRule").flatMap(UnlockRule.init) ?? .nfcTag
            let config = TripConfig(id: id, name: "Work hours", timing: .manual(start: now.addingTimeInterval(-600), end: end), selection: FamilyActivitySelection(), unlockRule: rule,
                                    unlockKeys: rule == .nfcTag ? desk.map { [$0.hash] } : nil)
            try? TripConfigStore(files: files).save([config])
            let occurrence = OccurrenceID.manual(tripID: id)
            try? RunStateStore(files: files).save(TripRunState(occurrenceID: occurrence, phase: .open, startedAt: now.addingTimeInterval(-600), plannedEnd: end), for: id)
            try? files.eventLog.append(TripEvent(kind: .started, tripID: id, occurrenceID: occurrence, at: now.addingTimeInterval(-600), timeZoneID: zone, plannedEnd: end, writer: .app))
        case "exit", "exitHome":
            // A regular trip under way since two hours ago, ended five minutes ago by an emergency exit.
            let hour = calendar.component(.hour, from: now.addingTimeInterval(-2 * 3600))
            let schedule = RegularSchedule(days: Set((1...7).compactMap(Weekday.init)), start: ClockTime(hour: hour, minute: 0)!, end: ClockTime(hour: (hour + 6) % 24, minute: 0)!)
            let id = nextID()
            try? TripConfigStore(files: files).save([TripConfig(id: id, name: "Work hours", timing: .regular(schedule), selection: FamilyActivitySelection(), unlockRule: .justTap)])
            guard let occurrence = schedule.occurrence(inProgressAt: now, calendar: calendar) else { break }
            let run = OccurrenceID.regular(tripID: id, startDay: occurrence.startDay)
            let exitAt = now.addingTimeInterval(-300)
            try? files.eventLog.append(TripEvent(kind: .started, tripID: id, occurrenceID: run, at: occurrence.start, timeZoneID: zone, plannedEnd: occurrence.end, writer: .monitor))
            try? files.eventLog.append(TripEvent(kind: .endedEarly, tripID: id, occurrenceID: run, at: exitAt, timeZoneID: zone, method: .emergency, writer: .app))
            try? RunStateStore(files: files).save(TripRunState(occurrenceID: run, phase: .closed, startedAt: occurrence.start, plannedEnd: occurrence.end), for: id)
            if screen == "exitHome" { seen.append(run) }
        default:
            trip(endingOn: today, hours: 2)
            let selection = FamilyActivitySelection()
            let regular = TripConfig(
                id: nextID(), name: "Work hours",
                timing: .regular(RegularSchedule(days: Set((2...6).compactMap(Weekday.init)), start: ClockTime(hour: 9, minute: 0)!, end: ClockTime(hour: 17, minute: 0)!)),
                selection: selection, unlockRule: desk == nil ? .qrCode : .nfcTag, unlockKeys: desk.map { [$0.hash] })
            try? TripConfigStore(files: files).save([regular])
        }

        let websites = UserDefaults.standard.bool(forKey: "sampleWebsites") ? ["youtube.com", "reddit.com", "news.ycombinator.com"] : []
        UserDefaults.standard.set(websites, forKey: "manualWebsites")

        var profile = Profile()
        profile.setupDone = true
        // Started the day of the first sample trip, so the days before it show as not started.
        profile.startedOn = today.adding(days: -31)
        // "Show me around" is offered only with `-sample new`, or opened with `-sampleTour`.
        profile.tourOffered = true
        profile.goals = ["Learn guitar", "Sleep better"]
        profile.seed = UInt64(max(1, UserDefaults.standard.integer(forKey: "sampleSeed")))
        if let id = placeOnLaunch {
            let others = Journey.loadCatalog().ready.map(\.id).filter { $0 != id }
            profile.placeOrder = Array(others.prefix(max(0, earnedDays.count - 1))) + [id]
        }
        profile.seenReturns = seen
        try? files.profile.save(profile)
    }

    /// The screens to open over the passport at launch, from `-sampleRoute`. Empty without `-sample`.
    ///
    /// `-sampleRoute settings`, `trips`, `trip`, `newTrip`, `tags`, `who`, `goal`, `credits`, `goOut`, `testing` or `letters`.
    @MainActor
    static var route: [SettingsRoute] {
        guard screen != nil else { return [] }
        return switch UserDefaults.standard.string(forKey: "sampleRoute") {
        case "settings": [.settings]
        case "trips": [.trips]
        case "trip": SharedFiles.current().flatMap { TripConfigStore(files: $0).load().first }.map { [.trips, .trip($0.id)] } ?? []
        case "newTrip": [.trips, .newTrip]
        case "tags": [.settings, .tags]
        case "who": [.settings, .who]
        case "goal": [.settings, .goal]
        case "credits": [.settings, .credits]
        case "goOut": [.goOut]
        case "testing": [.settings, .testing]
        case "letters": [.settings, .testing, .letters]
        default: []
        }
    }

    /// For `-sample back`: opens "Want Penny back early?" for the sample trip.
    @MainActor
    static func afterLaunch(_ model: AppModel) {
        if screen == "back", let out = model.currentOut {
            model.endEarlyRequest = EndEarlyRequest(id: out.tripID)
        }
    }
}
#endif
