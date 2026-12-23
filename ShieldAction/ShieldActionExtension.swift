import Core
import Foundation
import ManagedSettings
import UserNotifications

/// Buttons on the blocked screen. "Get back in early" opens our app directly on iOS 26.5 and later.
/// Before that there's no supported way, so it sends a local notification that opens the app.
final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, tripID: tripID { $0.blocks(application: application) }, completionHandler: completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, tripID: tripID { $0.blocks(webDomain: webDomain) }, completionHandler: completionHandler)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(to: action, tripID: tripID { $0.blocks(category: category) }, completionHandler: completionHandler)
    }

    private func respond(to action: ShieldAction, tripID: UUID?, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        let reply = Reply(completionHandler)
        switch action {
        case .secondaryButtonPressed:
            let files = SharedFiles.current()
            if let files {
                try? files.write(ReturnRequest(tripID: tripID, at: Date()), to: files.returnRequestFile)
            }
            let opensApp = files.map { SharedSettings.load($0).shieldButtonOpensApp } ?? true
            if #available(iOS 26.5, *), opensApp {
                reply.send(.openParentalControlsApp)
            } else {
                ReturnNotification.post(tripID: tripID) { reply.send(.close) }
            }
        default:
            // "Stay out", and anything newer we don't handle.
            reply.send(.close)
        }
    }

    /// The running trip that blocks this item, if any.
    private func tripID(where blocks: (TripConfig) -> Bool) -> UUID? {
        guard let files = SharedFiles.current() else { return nil }
        let runs = RunStateStore(files: files).all()
        return TripConfigStore(files: files).load()
            .filter { runs[$0.id]?.phase == .open && blocks($0) }
            .first?.id
    }
}

/// Carries the system's completion handler into the notification callback. It's called exactly once.
private final class Reply: @unchecked Sendable {
    private let handler: (ShieldActionResponse) -> Void
    init(_ handler: @escaping (ShieldActionResponse) -> Void) { self.handler = handler }
    func send(_ response: ShieldActionResponse) { handler(response) }
}

enum ReturnNotification {
    static func post(tripID: UUID?, then done: @escaping @Sendable () -> Void) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Want to get back in early?")
        content.body = String(localized: "Tap to open \(AppInfo.displayName).")
        content.userInfo = ["route": "endEarly", "tripID": tripID?.uuidString ?? ""]
        // One at a time: a second tap replaces the first notification.
        let request = UNNotificationRequest(identifier: "shield.getBackIn", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                Log.trips.error("Couldn't post return notification: \(error.localizedDescription, privacy: .public)")
            }
            done()
        }
    }
}
