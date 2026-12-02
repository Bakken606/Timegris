import Foundation

/// Manuell post i timebanken.
public struct BankEntry: Sendable, Equatable {
    public enum Kind: String, Sendable, Codable {
        /// Avspasering. Lagres som negativt antall minutter.
        case timeOff
        /// Manuell justering, inkl. startsaldo.
        case adjustment
    }

    public var date: Date
    public var minutes: Int
    public var kind: Kind
    public var note: String

    public init(date: Date, minutes: Int, kind: Kind, note: String) {
        self.date = date
        self.minutes = minutes
        self.kind = kind
        self.note = note
    }

    public static func timeOff(date: Date, minutes: Int, note: String = "") -> BankEntry {
        BankEntry(date: date, minutes: -abs(minutes), kind: .timeOff, note: note)
    }
}

public struct Bank: Sendable {
    public var calculator: DayCalculator

    public init(calculator: DayCalculator = DayCalculator()) {
        self.calculator = calculator
    }

    /// Grupperer perioder per dag (dagen perioden startet).
    public func periodsByDay(_ periods: [WorkPeriod]) -> [Date: [WorkPeriod]] {
        Dictionary(grouping: periods) { calculator.calendar.startOfDay(for: $0.start) }
    }

    /// Total saldo i minutter.
    public func balance(
        periods: [WorkPeriod],
        options: [Date: DayOptions],
        entries: [BankEntry],
        defaultBreakfast: Bool,
        now: Date = Date()
    ) -> Int {
        let fromDays = periodsByDay(periods).reduce(0) { sum, item in
            let (day, dayPeriods) = item
            let opts = options[day] ?? DayOptions(breakfast: defaultBreakfast)
            return sum + calculator.calculate(periods: calculator.merged(dayPeriods),
                                              options: opts, day: day, now: now).balanceMinutes
        }
        return fromDays + entries.reduce(0) { $0 + $1.minutes }
    }
}

/// Formatering av minutter som «+1 t 30 min» / «−0 t 15 min».
public enum MinutesFormat {
    public static func signed(_ minutes: Int) -> String {
        let sign = minutes > 0 ? "+" : (minutes < 0 ? "−" : "")
        return sign + unsigned(abs(minutes))
    }

    public static func unsigned(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        if m == 0 { return "\(h) t" }
        return "\(h) t \(m) min"
    }
}
