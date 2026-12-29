import Core
import Foundation
import UserNotifications

/// The user's choices and the app's small saved values. Written by the app; the monitor reads it.
struct Profile: Codable, Equatable {
    /// True once the app has opened for the first time, which starts the passport's days. Named for the setup
    /// screens of older builds; the app now sets it on its first load.
    var setupDone = false
    /// The day the app first opened. The passport shows days before it as not started yet, rather than missed.
    var startedOn: DayKey?
    /// True once "Show me around" has been offered, whether the user took it or skipped it.
    var tourOffered = false
    /// "I want to…", as typed: up to ``Profile/goalsKept``, maybe none. Nobody chooses a traveler: see `Travelers`.
    var goals: [String] = []
    /// One missed day per calendar week keeps the streak.
    var restDays = true
    /// The traveler stamps an earned day at 12:01 AM if the user didn't.
    var stampForMe = true
    /// Sound and haptic when stamping.
    var stampThunk = true
    /// The user's shuffled place order, made once.
    var placeOrder: [String] = []
    /// Seeds the place order and the stamps' looks. Zero until made.
    var seed: UInt64 = 0
    /// Trips whose return screen has been shown or passed over, newest last.
    var seenReturns: [String] = []
    /// The latest day whose traveler stamp has been shown.
    var travelerStampShownThrough: DayKey?

    /// How many trips ``Profile/seenReturns`` remembers. Older ones are dropped.
    static let seenReturnsKept = 200
    /// The most characters a goal keeps.
    static let goalLimit = 80
    /// The most goals kept.
    static let goalsKept = 3

    /// Older builds kept one goal and a chosen traveler.
    private enum OlderKeys: String, CodingKey {
        case goal
    }

    /// A profile before the app's first load, with no goals or seed yet and every switch on.
    init() {}

    /// The goals as kept: trimmed, without blanks or repeats (ignoring case), each cut to ``Profile/goalLimit``,
    /// at most ``Profile/goalsKept``.
    static func cleanGoals(_ goals: [String]) -> [String] {
        var seen: Set<String> = []
        let cleaned = goals
            .map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(goalLimit)) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
        return Array(cleaned.prefix(goalsKept))
    }

    init(from decoder: any Decoder) throws {
        // Every field has a default, so a file from an older build still reads.
        let c = try decoder.container(keyedBy: CodingKeys.self)
        setupDone = try c.decodeIfPresent(Bool.self, forKey: .setupDone) ?? false
        // Added after milestone 4. Filled in for older setups by `Journey`.
        startedOn = try c.decodeIfPresent(DayKey.self, forKey: .startedOn)
        if let goals = try? c.decodeIfPresent([String].self, forKey: .goals) {
            self.goals = Self.cleanGoals(goals)
        } else {
            let older = try decoder.container(keyedBy: OlderKeys.self)
            goals = Self.cleanGoals([(try? older.decodeIfPresent(String.self, forKey: .goal)) ?? ""])
        }
        restDays = try c.decodeIfPresent(Bool.self, forKey: .restDays) ?? true
        stampForMe = try c.decodeIfPresent(Bool.self, forKey: .stampForMe) ?? true
        stampThunk = try c.decodeIfPresent(Bool.self, forKey: .stampThunk) ?? true
        placeOrder = try c.decodeIfPresent([String].self, forKey: .placeOrder) ?? []
        seed = try c.decodeIfPresent(UInt64.self, forKey: .seed) ?? 0
        seenReturns = try c.decodeIfPresent([String].self, forKey: .seenReturns) ?? []
        travelerStampShownThrough = try? c.decodeIfPresent(DayKey.self, forKey: .travelerStampShownThrough)
        tourOffered = try c.decodeIfPresent(Bool.self, forKey: .tourOffered) ?? false
    }
}

/// Reads and writes the ``Profile``, in `profile.json`.
struct ProfileStore {
    /// The shared files it lives in.
    let files: SharedFiles

    private var url: URL { files.root.appending(path: "profile.json") }

    /// The saved profile, or a new one if there's none or it doesn't decode.
    func load() -> Profile {
        files.read(Profile.self, from: url) ?? Profile()
    }

    /// Replaces the saved profile. Only the app writes it.
    func save(_ profile: Profile) throws {
        try files.write(profile, to: url)
    }
}

/// One file per day, so checking a day doesn't mean reading them all.
struct DayFileStore<Value: Codable> {
    /// The folder holding one file per day.
    let directory: URL
    /// The shared files it reads and writes through.
    let files: SharedFiles

    /// A day's file, named after the day, such as `2026-12-23.json`.
    func url(for day: DayKey) -> URL {
        directory.appending(path: "\(day).json")
    }

    /// A day's saved value, if it has one that decodes.
    func value(for day: DayKey) -> Value? {
        files.read(Value.self, from: url(for: day))
    }

    /// True if a day has a file, without reading it.
    func contains(_ day: DayKey) -> Bool {
        FileManager.default.fileExists(atPath: url(for: day).path)
    }

    /// Replaces a day's value.
    func save(_ value: Value, for day: DayKey) throws {
        try files.write(value, to: url(for: day))
    }

    /// Every day's value. Files not named for a day, over 4 KB, or that don't decode are skipped.
    func all() -> [Value] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return urls.compactMap { url in
            guard url.pathExtension == "json", DayKey(string: url.deletingPathExtension().lastPathComponent) != nil,
                  let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4096 else { return nil }
            return files.read(Value.self, from: url)
        }
    }
}

extension SharedFiles {
    /// Each earned day's stamp: pressed by the user, by the traveler, or left blank.
    var stamps: DayFileStore<StampRecord> {
        DayFileStore(directory: root.appending(path: "stamps", directoryHint: .isDirectory), files: self)
    }

    /// Each earned day's visit: a place, a return visit or an everyday stamp.
    var visits: DayFileStore<PlaceVisit> {
        DayFileStore(directory: root.appending(path: "visits", directoryHint: .isDirectory), files: self)
    }

    /// The user's profile.
    var profile: ProfileStore { ProfileStore(files: self) }
}

/// The 8:00 AM "stamped yesterday" notice. Each target passes its own words, from its own catalog.
enum MorningNotices {
    /// Schedules (or replaces) the notice for an earned day, unless it's stamped or the time has passed.
    ///
    /// Does nothing before setup is done or with Stamp for me off. If 8:00 AM falls inside a regular trip,
    /// the notice waits until that trip ends (see `MorningNotice`).
    static func schedule(for day: DayKey, files: SharedFiles, now: Date, calendar: Calendar, title: String, body: String) {
        let profile = files.profile.load()
        guard profile.setupDone, profile.stampForMe, !files.stamps.contains(day) else { return }
        let schedules = TripConfigStore(files: files).load().compactMap(\.regularSchedule)
        let busy = MorningNotice.busyIntervals(schedules, forEarned: day, calendar: calendar)
        guard let fire = MorningNotice.fireDate(forEarned: day, calendar: calendar, busy: busy), fire > now else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.userInfo = ["route": "travelerStamp", "day": day.description]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fire.timeIntervalSince(now), repeats: false)
        let request = UNNotificationRequest(identifier: MorningNotice.identifier(for: day), content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error { Log.trips.error("Couldn't schedule the morning notice: \(error.localizedDescription, privacy: .public)") }
        }
    }

    /// Removes a day's notice if it hasn't been shown yet.
    static func cancel(for day: DayKey) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [MorningNotice.identifier(for: day)])
    }
}
