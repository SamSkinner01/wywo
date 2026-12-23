import SwiftUI
import UIKit
import UserNotifications

@main
struct WYWOApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(appDelegate.model)
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active { appDelegate.model.refresh(catchUp: true) }
                }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let model = AppModel()

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// The blocked screen's "Get back in early" button sends a notification. Tapping it lands here.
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
