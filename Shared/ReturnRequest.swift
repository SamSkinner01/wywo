import Foundation

/// Left by the blocked screen's "Get back in early" button, so the app opens on that trip's sheet
/// however it was opened: directly (iOS 26.5 and later) or through the notification.
struct ReturnRequest: Codable {
    var tripID: UUID?
    var at: Date

    /// A request older than this is ignored: the person has moved on.
    static let freshFor: TimeInterval = 120
}

/// Settings the extensions read. Written by the app.
struct SharedSettings: Codable {
    /// On iOS 26.5 and later, the blocked screen's button can open the app directly.
    /// Off means it always sends a notification instead. A testing switch for milestone 0.
    var shieldButtonOpensApp = true

    static func load(_ files: SharedFiles) -> SharedSettings {
        files.read(SharedSettings.self, from: files.settingsFile) ?? SharedSettings()
    }

    func save(_ files: SharedFiles) throws {
        try files.write(self, to: files.settingsFile)
    }
}
