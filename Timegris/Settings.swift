import Foundation
import TimegrisCore

/// Nøkler for innstillinger i UserDefaults (brukes også av @AppStorage).
enum SettingsKey {
    static let breakfastDefault = "breakfastDefault"
    static let autoEnabled = "autoEnabled"
    static let hasWorkplace = "hasWorkplace"
    static let workLat = "workLat"
    static let workLon = "workLon"
    static let workRadius = "workRadius"
    static let inStart = "inStart"
    static let inEnd = "inEnd"
    static let outStart = "outStart"
    static let outEnd = "outEnd"
    static let reminderEnabled = "reminderEnabled"
    static let reminderMinute = "reminderMinute"
    static let noteAlertEnabled = "noteAlertEnabled"
    static let noteAlertMinutes = "noteAlertMinutes"
}

enum SettingsDefault {
    static let workRadius = 150.0
    static let inStart = TimeWindow.defaultIn.startMinute
    static let inEnd = TimeWindow.defaultIn.endMinute
    static let outStart = TimeWindow.defaultOut.startMinute
    static let outEnd = TimeWindow.defaultOut.endMinute
    static let reminderMinute = 18 * 60
    static let noteAlertEnabled = true
    static let noteAlertMinutes = 90
}

/// Lesbar kopi av innstillingene for tjenester utenfor SwiftUI.
struct AppSettings {
    var breakfastDefault: Bool
    var autoEnabled: Bool
    var hasWorkplace: Bool
    var workLat: Double
    var workLon: Double
    var workRadius: Double
    var inWindow: TimeWindow
    var outWindow: TimeWindow
    var reminderEnabled: Bool
    var reminderMinute: Int
    var noteAlertEnabled: Bool
    var noteAlertMinutes: Int

    static var current: AppSettings {
        let d = UserDefaults.standard
        func int(_ key: String, _ fallback: Int) -> Int { d.object(forKey: key) as? Int ?? fallback }
        return AppSettings(
            breakfastDefault: d.bool(forKey: SettingsKey.breakfastDefault),
            autoEnabled: d.bool(forKey: SettingsKey.autoEnabled),
            hasWorkplace: d.bool(forKey: SettingsKey.hasWorkplace),
            workLat: d.double(forKey: SettingsKey.workLat),
            workLon: d.double(forKey: SettingsKey.workLon),
            workRadius: d.object(forKey: SettingsKey.workRadius) as? Double ?? SettingsDefault.workRadius,
            inWindow: TimeWindow(startMinute: int(SettingsKey.inStart, SettingsDefault.inStart),
                                 endMinute: int(SettingsKey.inEnd, SettingsDefault.inEnd)),
            outWindow: TimeWindow(startMinute: int(SettingsKey.outStart, SettingsDefault.outStart),
                                  endMinute: int(SettingsKey.outEnd, SettingsDefault.outEnd)),
            reminderEnabled: d.bool(forKey: SettingsKey.reminderEnabled),
            reminderMinute: int(SettingsKey.reminderMinute, SettingsDefault.reminderMinute),
            noteAlertEnabled: d.object(forKey: SettingsKey.noteAlertEnabled) as? Bool ?? SettingsDefault.noteAlertEnabled,
            noteAlertMinutes: int(SettingsKey.noteAlertMinutes, SettingsDefault.noteAlertMinutes)
        )
    }
}

enum Fmt {
    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nb_NO")
        f.timeZone = Calendar.oslo.timeZone
        f.setLocalizedDateFormatFromTemplate(format)
        return f
    }

    private static let timeF = formatter("HHmm")
    private static let dayF = formatter("EEEEdMMM")
    private static let shortDayF = formatter("EEEdMMM")
    private static let dateTimeF = formatter("dMMMHHmm")

    static func time(_ d: Date) -> String { timeF.string(from: d) }
    static func day(_ d: Date) -> String { dayF.string(from: d).capitalizedFirst }
    static func shortDay(_ d: Date) -> String { shortDayF.string(from: d).capitalizedFirst }
    static func dateTime(_ d: Date) -> String { dateTimeF.string(from: d) }
    static func signed(_ m: Int) -> String { MinutesFormat.signed(m) }
    static func duration(_ m: Int) -> String { MinutesFormat.unsigned(m) }

    /// «7,5 t», «8 t» eller «7 t 45 min».
    static func hoursShort(_ m: Int) -> String { shortHours(m) }

    static func clock(minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
