import Foundation
import TimegrisCore

/// Beregninger over alle data. Bygges fra @Query-resultater i visningene.
struct Ledger {
    let calc = DayCalculator()
    let periodsByDay: [Date: [WorkPeriod]]
    let settingsByDay: [Date: DaySetting]
    let entries: [BankEntry]
    let defaultBreakfast: Bool

    init(periods: [Period], settings: [DaySetting], bank: [BankRecord], defaultBreakfast: Bool) {
        periodsByDay = Dictionary(grouping: periods, by: \.day).mapValues { $0.map(\.workPeriod) }
        var s: [Date: DaySetting] = [:]
        for setting in settings { s[setting.day] = setting }
        settingsByDay = s
        entries = bank.map(\.entry)
        self.defaultBreakfast = defaultBreakfast
    }

    func options(for day: Date) -> DayOptions {
        let setting = settingsByDay[day]
        return DayOptions(lunchMinutes: setting?.lunchMinutes,
                          breakfast: setting?.breakfast ?? defaultBreakfast)
    }

    func periods(for day: Date) -> [WorkPeriod] {
        calc.merged(periodsByDay[day] ?? [])
    }

    func result(for day: Date, now: Date) -> DayResult {
        calc.calculate(periods: periods(for: day), options: options(for: day), day: day, now: now)
    }

    func balance(now: Date) -> Int {
        let days = periodsByDay.keys.reduce(0) { $0 + result(for: $1, now: now).balanceMinutes }
        return days + entries.reduce(0) { $0 + $1.minutes }
    }

    /// Når arbeidstiden i dag når målet, hvis innstemplet.
    func reaching(_ target: Int, day: Date, now: Date) -> Date? {
        calc.timeWhenReaching(targetWorkedMinutes: target, periods: periods(for: day),
                              options: options(for: day), now: now)
    }

    var stampedDays: [Date] { periodsByDay.keys.sorted(by: >) }
}
