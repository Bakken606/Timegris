import Foundation
import TimegrisCore

let appGroupID = "group.com.bakken606.timegris"

/// Det widgetene trenger for å regne selv: dagens perioder og saldo uten denne dagen.
/// Skrives av appen ved hver endring, leses av widgetene.
struct WidgetSnapshot: Codable {
    var day: Date
    var periods: [WorkPeriod]
    var options: DayOptions
    var balanceExcludingDay: Int
    var writtenAt: Date
    var rules: Rules? = nil

    private var calculator: DayCalculator { DayCalculator(rules: rules ?? .standard) }
    var lowerNorm: Int { (rules ?? .standard).lowerNormMinutes }
    var upperNorm: Int { (rules ?? .standard).upperNormMinutes }

    private static let key = "widgetSnapshot"
    private static var defaults: UserDefaults { UserDefaults(suiteName: appGroupID) ?? .standard }

    static func load() -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            Self.defaults.set(data, forKey: Self.key)
        }
    }

    var openSince: Date? { periods.first { $0.end == nil }?.start }
    var isStampedIn: Bool { openSince != nil }

    func dayResult(at date: Date) -> DayResult {
        calculator.calculate(periods: periods, options: options, day: day, now: date)
    }

    func balance(at date: Date) -> Int {
        balanceExcludingDay + dayResult(at: date).balanceMinutes
    }

    /// Arbeidstid i dag (0 hvis øyeblikksbildet er fra en tidligere dag og du ikke er innstemplet).
    func workedToday(at date: Date) -> Int {
        guard Calendar.oslo.isDate(day, inSameDayAs: date) || isStampedIn else { return 0 }
        return dayResult(at: date).workedMinutes
    }

    func reaching(_ target: Int, at date: Date) -> Date? {
        calculator.timeWhenReaching(targetWorkedMinutes: target, periods: periods, options: options, now: date)
    }

    static var placeholder: WidgetSnapshot {
        let start = Calendar.oslo.date(bySettingHour: 7, minute: 2, second: 0, of: Date()) ?? Date()
        return WidgetSnapshot(day: Calendar.oslo.startOfDay(for: Date()),
                              periods: [WorkPeriod(start: start)],
                              options: DayOptions(), balanceExcludingDay: 6 * 60 + 35,
                              writtenAt: Date())
    }
}

/// «7,5 t», «8 t» eller «7 t 45 min».
func shortHours(_ m: Int) -> String {
    if m % 60 == 0 { return "\(m / 60) t" }
    if m % 30 == 0 { return "\(m / 60),5 t" }
    return MinutesFormat.unsigned(m)
}

/// «07:02» i norsk tid.
func osloClock(_ d: Date) -> String {
    var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "nb_NO"))
    style.timeZone = Calendar.oslo.timeZone
    return d.formatted(style)
}
