import SwiftData
import SwiftUI
import UserNotifications

@main
struct TimegrisApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(TimeStore.shared.container)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifier.registerCategories()
        // Start geofence tidlig, også når iOS vekker appen i bakgrunnen.
        Task { @MainActor in await GeofenceManager.shared.start() }
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        if response.actionIdentifier == Notifier.undoAction,
           let idString = info["periodID"] as? String, let id = UUID(uuidString: idString),
           let kind = info["kind"] as? String {
            Task { @MainActor in TimeStore.shared.undo(periodID: id, kind: kind) }
        }
        completionHandler()
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            Tab("I dag", systemImage: "clock") { TodayView() }
            Tab("Historikk", systemImage: "calendar") { HistoryView() }
            Tab("Timebank", systemImage: "banknote") { BankView() }
            Tab("Innstillinger", systemImage: "gearshape") { SettingsView() }
        }
        .task { Notifier.requestAuthorization() }
    }
}
