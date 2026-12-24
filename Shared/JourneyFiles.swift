import Core
import Foundation
import UserNotifications

/// The user's choices and the app's small saved values. Written by the app; the monitor reads it.
struct Profile: Codable, Equatable {
    var setupDone = false
    /// The day setup finished. The passport shows days before it as not started yet, rather than missed.
    var startedOn: DayKey?
    /// "I want to…", as typed: up to `goalsKept`, maybe none. Nobody chooses a traveler: see `Travelers`.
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

    static let seenReturnsKept = 200
    static let goalLimit = 80
    static let goalsKept = 3

    /// Older builds kept one goal and a chosen traveler.
    private enum OlderKeys: String, CodingKey {
        case goal
    }

    init() {}

    /// Trimmed, without blanks or repeats, each cut to `goalLimit`, at most `goalsKept`.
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
    }
}

struct ProfileStore {
    let files: SharedFiles

    private var url: URL { files.root.appending(path: "profile.json") }

    func load() -> Profile {
        files.read(Profile.self, from: url) ?? Profile()
    }

    /// Only the app writes the profile.
    func save(_ profile: Profile) throws {
        try files.write(profile, to: url)
    }
}

/// One file per day, so checking a day doesn't mean reading them all.
struct DayFileStore<Value: Codable> {
    let directory: URL
    let files: SharedFiles

    func url(for day: DayKey) -> URL {
        directory.appending(path: "\(day).json")
    }

    func value(for day: DayKey) -> Value? {
        files.read(Value.self, from: url(for: day))
    }

    func contains(_ day: DayKey) -> Bool {
        FileManager.default.fileExists(atPath: url(for: day).path)
    }

    func save(_ value: Value, for day: DayKey) throws {
        try files.write(value, to: url(for: day))
    }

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
    var stamps: DayFileStore<StampRecord> {
        DayFileStore(directory: root.appending(path: "stamps", directoryHint: .isDirectory), files: self)
    }

    var visits: DayFileStore<PlaceVisit> {
        DayFileStore(directory: root.appending(path: "visits", directoryHint: .isDirectory), files: self)
    }

    var profile: ProfileStore { ProfileStore(files: self) }
}

/// The 8:00 AM "stamped yesterday" notice. Each target passes its own words, from its own catalog.
enum MorningNotices {
    /// Schedules (or replaces) the notice for an earned day, unless it's stamped or the time has passed.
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

    static func cancel(for day: DayKey) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [MorningNotice.identifier(for: day)])
    }
}
