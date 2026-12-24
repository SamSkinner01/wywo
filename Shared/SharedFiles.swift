import Core
import Foundation
import os

/// The app's name as people see it. Set once, as APP_DISPLAY_NAME in Config/Base.xcconfig.
enum AppInfo {
    static let displayName: String =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
        ?? ""
}

enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "wywo"
    static let trips = Logger(subsystem: subsystem, category: "trips")
    static let files = Logger(subsystem: subsystem, category: "files")
    static let letters = Logger(subsystem: subsystem, category: "letters")
}

/// Files the app and its extensions share, all inside one App Group container.
///
/// The app writes trip settings. Everyone may append events and update a trip's run state.
/// Extensions never read the whole event log.
struct SharedFiles: Sendable {
    let root: URL

    /// Trip settings, run state and events hold only schedules, opaque app tokens and times.
    /// They're written without file protection so the monitor can still start a scheduled trip
    /// after the phone restarts but before it's first unlocked. See docs/plans/milestone-0.md.
    static let writingOptions: Data.WritingOptions = [.atomic, .noFileProtection]

    static let appGroupID = Bundle.main.object(forInfoDictionaryKey: "WYWOAppGroupID") as? String ?? ""

    /// Nil if the App Group isn't set up (missing entitlement or wrong ID).
    static func current() -> SharedFiles? {
        guard !appGroupID.isEmpty,
              let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
            Log.files.error("App Group container unavailable")
            return nil
        }
        return SharedFiles(root: url)
    }

    var tripsFile: URL { root.appending(path: "trips.json") }
    var unlockFile: URL { root.appending(path: "unlock.json") }
    var settingsFile: URL { root.appending(path: "settings.json") }
    var returnRequestFile: URL { root.appending(path: "return-request.json") }
    var stateDirectory: URL { root.appending(path: "state", directoryHint: .isDirectory) }
    var eventLog: EventLog {
        EventLog(directory: root.appending(path: "events", directoryHint: .isDirectory), writingOptions: Self.writingOptions)
    }

    func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            Log.files.error("Couldn't decode \(url.lastPathComponent, privacy: .public)")
            return nil
        }
    }

    func write<T: Encodable>(_ value: T, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(value).write(to: url, options: Self.writingOptions)
    }
}

/// Tells a running app that an extension changed the shared files.
enum SharedFilesChanged {
    static let name = "wywo.shared-files-changed"

    static func post() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(name as CFString),
            nil,
            nil,
            true
        )
    }
}
