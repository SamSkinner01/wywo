import Core
import Foundation
import os

/// The app's name as people see it. Set once, as APP_DISPLAY_NAME in Config/Base.xcconfig.
enum AppInfo {
    /// The running target's display name, or its bundle name if it has none. Empty if neither is set.
    static let displayName: String =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
        ?? ""
}

/// Loggers shared by the app and its extensions, one per category. The subsystem is the running target's
/// bundle identifier, so the app's and each extension's messages can be told apart.
enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "wywo"
    /// Starting, ending and registering trips, and the permissions and pairing around them.
    static let trips = Logger(subsystem: subsystem, category: "trips")
    /// Reading and writing saved files.
    static let files = Logger(subsystem: subsystem, category: "files")
    /// Generated letters.
    static let letters = Logger(subsystem: subsystem, category: "letters")
}

/// Files the app and its extensions share, all inside one App Group container.
///
/// The app writes trip settings. Everyone may append events and update a trip's run state.
/// Extensions never read the whole event log.
struct SharedFiles: Sendable {
    /// The App Group container. Every shared file lives under it.
    let root: URL

    /// Trip settings, run state and events hold only schedules, opaque app tokens and times.
    /// They're written without file protection so the monitor can still start a scheduled trip
    /// after the phone restarts but before it's first unlocked. See docs/plans/milestone-0.md.
    static let writingOptions: Data.WritingOptions = [.atomic, .noFileProtection]

    /// The App Group's identifier, from the running target's Info.plist. Empty if it's missing.
    static let appGroupID = Bundle.main.object(forInfoDictionaryKey: "WYWOAppGroupID") as? String ?? ""

    /// The shared files of this target's App Group. Nil if the App Group isn't set up (missing entitlement or wrong ID).
    static func current() -> SharedFiles? {
        guard !appGroupID.isEmpty,
              let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
            Log.files.error("App Group container unavailable")
            return nil
        }
        return SharedFiles(root: url)
    }

    /// Every trip's settings, as one array of ``TripConfig``. See ``TripConfigStore``.
    var tripsFile: URL { root.appending(path: "trips.json") }
    /// Paired tags' and codes' hashes and names. The app reads and writes it through `UnlockKeys`.
    var unlockFile: URL { root.appending(path: "unlock.json") }
    /// Settings the extensions read. See ``SharedSettings``.
    var settingsFile: URL { root.appending(path: "settings.json") }
    /// Left by the blocked screen's button for the app to find. See ``ReturnRequest``.
    var returnRequestFile: URL { root.appending(path: "return-request.json") }
    /// One file per trip with its latest run. See ``RunStateStore``.
    var stateDirectory: URL { root.appending(path: "state", directoryHint: .isDirectory) }
    /// The append-only trip log, one file per event, written with ``writingOptions``.
    var eventLog: EventLog {
        EventLog(directory: root.appending(path: "events", directoryHint: .isDirectory), writingOptions: Self.writingOptions)
    }

    /// Decodes a JSON file. Nil if it's missing or doesn't decode; a file that doesn't decode is logged.
    func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            Log.files.error("Couldn't decode \(url.lastPathComponent, privacy: .public)")
            return nil
        }
    }

    /// Writes a value as JSON with sorted keys, atomically and with ``writingOptions``, making its folder if needed.
    func write<T: Encodable>(_ value: T, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(value).write(to: url, options: Self.writingOptions)
    }
}

/// Tells a running app that an extension changed the shared files.
enum SharedFilesChanged {
    /// The Darwin notification's name. The app listens for it and refreshes.
    static let name = "wywo.shared-files-changed"

    /// Posts the notification to every process. It carries nothing: the app reads the files again.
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
