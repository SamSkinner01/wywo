import Core
import FamilyControls
import Foundation
import ManagedSettings

/// A trip's settings, written by the app and read by the extensions.
struct TripConfig: Codable, Identifiable, Equatable {
    /// When a trip runs.
    enum Timing: Codable, Equatable {
        /// Started by hand, runs once.
        case manual(start: Date, end: Date)
        /// Runs on a schedule.
        case regular(RegularSchedule)
    }

    /// The trip's ID, carried in its activity and store names.
    var id: UUID
    /// As the user typed it. A trip started by hand is named "Out now".
    var name: String
    /// Once, started by hand, or on a schedule.
    var timing: Timing
    /// What it blocks: opaque app, website and category tokens, from Apple's picker.
    var selection: FamilyActivitySelection
    /// Websites typed in by hand, as domains. Apple's web filter blocks them, so they get Safari's own blocked page,
    /// not ours. See `Websites`.
    var websites: [String] = []
    /// How it can be ended early.
    var unlockRule: UnlockRule
    /// The paired tags or codes that end this trip early, by their tokens' hashes. Nil: any paired one.
    /// See `UnlockSecret.accepted`.
    var unlockKeys: Set<String>?
    /// A regular trip that's switched off keeps its settings but isn't registered.
    var isOn = true

    /// A trip with these settings. By default it has no typed websites, any paired tag or code ends it, and it's on.
    init(id: UUID, name: String, timing: Timing, selection: FamilyActivitySelection, websites: [String] = [],
         unlockRule: UnlockRule, unlockKeys: Set<String>? = nil, isOn: Bool = true) {
        self.id = id
        self.name = name
        self.timing = timing
        self.selection = selection
        self.websites = websites
        self.unlockRule = unlockRule
        self.unlockKeys = unlockKeys
        self.isOn = isOn
    }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        timing = try c.decode(Timing.self, forKey: .timing)
        selection = try c.decode(FamilyActivitySelection.self, forKey: .selection)
        unlockRule = try c.decode(UnlockRule.self, forKey: .unlockRule)
        // Added after milestone 0.
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? true
        // Added after milestone 4.
        unlockKeys = try c.decodeIfPresent(Set<String>.self, forKey: .unlockKeys)
        // Added in v1.
        websites = try c.decodeIfPresent([String].self, forKey: .websites) ?? []
    }

    /// Registered with the system: every trip started by hand, and regular trips that are on.
    var isActive: Bool { isManual || isOn }

    /// True for a trip started by hand from "Go out".
    var isManual: Bool {
        if case .manual = timing { true } else { false }
    }

    /// Started by hand or regular, as its activity and store names record it.
    var kind: TripKey.Kind { isManual ? .manual : .regular }

    /// A regular trip's schedule. Nil for a trip started by hand.
    var regularSchedule: RegularSchedule? {
        if case .regular(let schedule) = timing { schedule } else { nil }
    }

    /// True if this trip blocks the app, website or category with these tokens.
    func blocks(application: ApplicationToken? = nil, webDomain: WebDomainToken? = nil, category: ActivityCategoryToken? = nil) -> Bool {
        if let application, selection.applicationTokens.contains(application) { return true }
        if let webDomain, selection.webDomainTokens.contains(webDomain) { return true }
        if let category, selection.categoryTokens.contains(category) { return true }
        return false
    }
}

/// Reads and writes every trip's settings, in one file.
struct TripConfigStore {
    /// The shared files it reads and writes through.
    let files: SharedFiles

    /// Every trip's settings. Empty if there's no file or it doesn't decode.
    func load() -> [TripConfig] {
        files.read([TripConfig].self, from: files.tripsFile) ?? []
    }

    /// One trip's settings, read from the file each time.
    func trip(_ id: UUID) -> TripConfig? {
        load().first { $0.id == id }
    }

    /// Replaces every trip's settings. Only the app writes them.
    func save(_ trips: [TripConfig]) throws {
        try files.write(trips, to: files.tripsFile)
    }
}

/// The latest run of each trip. See `TripRunState`.
struct RunStateStore {
    /// The shared files it reads and writes through.
    let files: SharedFiles

    private func url(for tripID: UUID) -> URL {
        files.stateDirectory.appending(path: "\(tripID.uuidString).json")
    }

    /// A trip's latest run, if it has run.
    func state(for tripID: UUID) -> TripRunState? {
        files.read(TripRunState.self, from: url(for: tripID))
    }

    /// Replaces a trip's latest run.
    func save(_ state: TripRunState, for tripID: UUID) throws {
        try files.write(state, to: url(for: tripID))
    }

    /// Deletes a trip's run, if it has one.
    func remove(for tripID: UUID) {
        try? FileManager.default.removeItem(at: url(for: tripID))
    }

    /// Every trip's latest run, by trip ID. Files not named for a trip, or that don't decode, are skipped.
    func all() -> [UUID: TripRunState] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: files.stateDirectory, includingPropertiesForKeys: nil)) ?? []
        var states: [UUID: TripRunState] = [:]
        for url in urls {
            guard let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent),
                  let state = files.read(TripRunState.self, from: url) else { continue }
            states[id] = state
        }
        return states
    }
}
