import Foundation
import TimegrisCore

/// Beregninger over alle data. Bygges fra @Query-resultater i visningene.
struct Ledger {
    let history: RuleHistory
    let rawPeriodsByDay: [Date: [WorkPeriod]]
    let settingsByDay: [Date: DaySetting]
    let entries: [BankEntry]
    let defaultBreakfast: Bool

    init(periods: [Period], settings: [DaySetting], bank: [BankRecord], rules: [RuleRecord], defaultBreakfast: Bool) {
        history = RuleHistory(rules.map(\.version))
        rawPeriodsByDay = Dictionary(grouping: periods, by: \.day).mapValues { $0.map(\.workPeriod) }
        var s: [Date: DaySetting] = [:]
        for setting in settings { s[setting.day] = setting }
        settingsByDay = s
        entries = bank.map(\.entry)
        self.defaultBreakfast = defaultBreakfast
    }

    func rules(for day: Date) -> Rules { history.rules(for: day) }

    var currentRules: Rules { history.rules(for: Date()) }

    func options(for day: Date) -> DayOptions {
        let setting = settingsByDay[day]
        return DayOptions(lunchMinutes: setting?.lunchMinutes,
                          breakfast: setting?.breakfast ?? defaultBreakfast)
    }

    func note(for day: Date) -> String? {
        guard let n = settingsByDay[day]?.note, !n.isEmpty else { return nil }
        return n
    }

    func periods(for day: Date) -> [WorkPeriod] {
        history.calculator(for: day).merged(rawPeriodsByDay[day] ?? [])
    }

    func result(for day: Date, now: Date) -> DayResult {
        history.calculator(for: day)
            .calculate(periods: periods(for: day), options: options(for: day), day: day, now: now)
    }

    func balance(now: Date) -> Int {
        let days = rawPeriodsByDay.keys.reduce(0) { $0 + result(for: $1, now: now).balanceMinutes }
        return days + entries.reduce(0) { $0 + $1.minutes }
    }

    /// Når arbeidstiden når målet, hvis innstemplet.
    func reaching(_ target: Int, day: Date, now: Date) -> Date? {
        history.calculator(for: day)
            .timeWhenReaching(targetWorkedMinutes: target, periods: periods(for: day),
                              options: options(for: day), now: now)
    }

    var stampedDays: [Date] {
        Set(rawPeriodsByDay.keys).union(settingsByDay.compactMap { $0.value.note?.isEmpty == false ? $0.key : nil })
            .sorted(by: >)
    }
}
