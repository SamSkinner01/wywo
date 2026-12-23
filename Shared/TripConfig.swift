import Core
import FamilyControls
import Foundation
import ManagedSettings

/// A trip's settings, written by the app and read by the extensions.
struct TripConfig: Codable, Identifiable, Equatable {
    enum Timing: Codable, Equatable {
        /// Started by hand, runs once.
        case manual(start: Date, end: Date)
        /// Runs on a schedule.
        case regular(RegularSchedule)
    }

    var id: UUID
    var name: String
    var timing: Timing
    var selection: FamilyActivitySelection
    var unlockRule: UnlockRule

    var isManual: Bool {
        if case .manual = timing { true } else { false }
    }

    var kind: TripKey.Kind { isManual ? .manual : .regular }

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

struct TripConfigStore {
    let files: SharedFiles

    func load() -> [TripConfig] {
        files.read([TripConfig].self, from: files.tripsFile) ?? []
    }

    func trip(_ id: UUID) -> TripConfig? {
        load().first { $0.id == id }
    }

    /// Only the app writes trip settings.
    func save(_ trips: [TripConfig]) throws {
        try files.write(trips, to: files.tripsFile)
    }
}

/// The latest run of each trip. See `TripRunState`.
struct RunStateStore {
    let files: SharedFiles

    private func url(for tripID: UUID) -> URL {
        files.stateDirectory.appending(path: "\(tripID.uuidString).json")
    }

    func state(for tripID: UUID) -> TripRunState? {
        files.read(TripRunState.self, from: url(for: tripID))
    }

    func save(_ state: TripRunState, for tripID: UUID) throws {
        try files.write(state, to: url(for: tripID))
    }

    func remove(for tripID: UUID) {
        try? FileManager.default.removeItem(at: url(for: tripID))
    }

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
