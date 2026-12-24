import SwiftUI
import UIKit
import UserNotifications

/// The app's entry point: ``RootView`` with the shared ``AppModel``, which is told each time the app comes to
/// the front.
@main
struct WYWOApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appDelegate.model)
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active { appDelegate.model.becameActive() }
                }
        }
    }
}

/// Owns the ``AppModel`` and handles notifications: shows them while the app is open, and opens
/// "Want Penny back early?" when the blocked screen's notification is tapped.
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// The one model the whole app shares.
    let model = AppModel()

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Opens "Want Penny back early?" when the notification from the blocked screen's "Get back in early" button
    /// is tapped. Tapping any other notification just opens the app.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        guard info["route"] as? String == "endEarly" else { return }
        let tripID = (info["tripID"] as? String).flatMap(UUID.init(uuidString:))
        await MainActor.run { model.openEndEarly(tripID: tripID) }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
