import Foundation
import UserNotifications

/// Lokale varsler: automatisk stempling (med angre) og påminnelse om utstempling.
@MainActor
enum Notifier {
    static let category = "AUTO_STAMP"
    static let undoAction = "UNDO"
    static let autoOutID = "auto-out"
    static let reminderID = "reminder"
    static let noteCategory = "NOTE"
    static let noteAction = "WRITE_NOTE"
    static let noteRequestID = "note-request"

    private static var center: UNUserNotificationCenter { .current() }

    static func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func registerCategories() {
        let undo = UNNotificationAction(identifier: undoAction, title: "Angre", options: [.destructive])
        let cat = UNNotificationCategory(identifier: category, actions: [undo], intentIdentifiers: [])
        let write = UNTextInputNotificationAction(identifier: noteAction, title: "Skriv notat",
                                                  options: [], textInputButtonTitle: "Lagre",
                                                  textInputPlaceholder: "Hvorfor ble det lang dag?")
        let noteCat = UNNotificationCategory(identifier: noteCategory, actions: [write], intentIdentifiers: [])
        center.setNotificationCategories([cat, noteCat])
    }

    static func notifyAutoIn(_ period: Period) {
        send(id: "auto-in-\(period.id.uuidString)",
             title: "Stemplet inn kl. \(Fmt.time(period.start))",
             body: "Du kom på jobb. Trykk og hold for å angre.",
             periodID: period.id, kind: "in", delay: nil)
    }

    /// Sendes etter 10 min, slik at det kan avbrytes hvis du kommer tilbake.
    static func notifyAutoOut(_ period: Period, delayMinutes: Int) {
        send(id: autoOutID,
             title: "Stemplet ut kl. \(Fmt.time(period.end ?? Date()))",
             body: "Du forlot jobben. Trykk og hold for å angre.",
             periodID: period.id, kind: "out", delay: TimeInterval(delayMinutes * 60))
    }

    static func notifyStale(_ period: Period) {
        let content = UNMutableNotificationContent()
        content.title = "Du er fortsatt innstemplet"
        content.body = "Perioden fra \(Fmt.shortDay(period.start)) kl. \(Fmt.time(period.start)) ble aldri avsluttet. Åpne Timegris og sett ut-tiden."
        content.sound = .default
        center.add(UNNotificationRequest(identifier: "stale-\(period.id.uuidString)", content: content, trigger: nil))
    }

    static func cancelPendingOut() {
        center.removePendingNotificationRequests(withIdentifiers: [autoOutID, noteRequestID])
    }

    /// Spør om notat etter en lang dag. Trykk og hold for å skrive rett i varselet.
    static func askForNote(day: Date, plus: Int, delayMinutes: Int) {
        let content = UNMutableNotificationContent()
        content.title = "Lang dag: \(Fmt.signed(plus))"
        content.body = "Vil du legge til et notat for \(Fmt.day(day).lowercased())? Trykk og hold for å skrive."
        content.sound = .default
        content.categoryIdentifier = noteCategory
        content.userInfo = ["day": day.timeIntervalSince1970]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(max(1, delayMinutes * 60)), repeats: false)
        center.add(UNNotificationRequest(identifier: noteRequestID, content: content, trigger: trigger))
    }

    static func cancelNoteRequest() {
        center.removePendingNotificationRequests(withIdentifiers: [noteRequestID])
        center.removeDeliveredNotifications(withIdentifiers: [noteRequestID])
    }

    private static func send(id: String, title: String, body: String, periodID: UUID, kind: String, delay: TimeInterval?) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = category
        content.userInfo = ["periodID": periodID.uuidString, "kind": kind]
        let trigger = delay.map { UNTimeIntervalNotificationTrigger(timeInterval: max(1, $0), repeats: false) }
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    /// Planlegger påminnelse i dag på valgt klokkeslett hvis du er innstemplet.
    static func scheduleReminderIfNeeded() {
        cancelReminder()
        let s = AppSettings.current
        guard s.reminderEnabled else { return }
        var c = Calendar.oslo.dateComponents([.year, .month, .day], from: Date())
        c.hour = s.reminderMinute / 60
        c.minute = s.reminderMinute % 60
        guard let fire = Calendar.oslo.date(from: c), fire > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Fortsatt innstemplet"
        content.body = "Klokka er \(Fmt.time(fire)). Glemte du å stemple ut?"
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: c, repeats: false)
        center.add(UNNotificationRequest(identifier: reminderID, content: content, trigger: trigger))
    }

    static func cancelReminder() {
        center.removePendingNotificationRequests(withIdentifiers: [reminderID])
    }
}
