import Core
import Foundation
import UserNotifications

/// The user's choices and the app's small saved values. Written by the app; the monitor reads it.
struct Profile: Codable, Equatable {
    var setupDone = false
    /// "I want to…", as typed. May be empty.
    var goal = ""
    var traveler: Traveler = .penny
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

    init() {}

    init(from decoder: any Decoder) throws {
        // Every field has a default, so a file from an older build still reads.
        let c = try decoder.container(keyedBy: CodingKeys.self)
        setupDone = try c.decodeIfPresent(Bool.self, forKey: .setupDone) ?? false
        goal = String((try c.decodeIfPresent(String.self, forKey: .goal) ?? "").prefix(Self.goalLimit))
        traveler = (try? c.decodeIfPresent(Traveler.self, forKey: .traveler)) ?? .penny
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
