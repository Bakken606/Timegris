import SwiftData
import SwiftUI
import UserNotifications

@main
struct TimegrisApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
                // Alltid norsk format og norsk tid i datovelgere, uansett telefonens språk.
                .environment(\.locale, Locale(identifier: "nb_NO"))
                .environment(\.timeZone, Calendar.oslo.timeZone)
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
        if !Demo.isActive {
            Task { @MainActor in await GeofenceManager.shared.start() }
        }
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
        if response.actionIdentifier == Notifier.noteAction,
           let text = (response as? UNTextInputNotificationResponse)?.userText,
           let ts = info["day"] as? Double {
            let day = Date(timeIntervalSince1970: ts)
            Task { @MainActor in TimeStore.shared.setNote(text, for: day) }
        } else if response.actionIdentifier == Notifier.undoAction,
           let idString = info["periodID"] as? String, let id = UUID(uuidString: idString),
           let kind = info["kind"] as? String {
            Task { @MainActor in TimeStore.shared.undo(periodID: id, kind: kind) }
        }
        completionHandler()
    }
}

struct RootView: View {
    @State private var tab = UserDefaults.standard.integer(forKey: "tab")
    @Environment(\.scenePhase) private var scenePhase
    @State private var stalePeriod: Period?

    var body: some View {
        if let screen = Demo.screen {
            DemoScreen(name: screen)
        } else {
            tabs
        }
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            Tab("I dag", systemImage: "clock", value: 0) { TodayView() }
            Tab("Historikk", systemImage: "calendar", value: 1) { HistoryView() }
            Tab("Timebank", systemImage: "banknote", value: 2) { BankView() }
            Tab("Innstillinger", systemImage: "gearshape", value: 3) { SettingsView() }
        }
        .task {
            if !Demo.isActive { Notifier.requestAuthorization() }
            stalePeriod = TimeStore.shared.staleOpenPeriod()
        }
        .onChange(of: scenePhase) { _, phase in
            // Innstillinger som frokost-standard kan ha endret seg, og Live Activity kan bare startes i forgrunnen.
            if phase == .active {
                ExternalSync.refresh()
                stalePeriod = TimeStore.shared.staleOpenPeriod()
            }
        }
        .sheet(item: $stalePeriod) { ForgotStampOutSheet(period: $0) }
    }
}

/// Enkeltskjermer for skjermbilder i demomodus.
private struct DemoScreen: View {
    let name: String

    var body: some View {
        NavigationStack {
            switch name {
            case "rules": RulesView()
            case "geolog": GeofenceLogView()
            case "day": DayDetailView(day: Demo.noteDay ?? Calendar.oslo.startOfDay(for: Date()))
            default:
                Form { DataSection() }
                    .navigationTitle("Innstillinger")
            }
        }
    }
}
