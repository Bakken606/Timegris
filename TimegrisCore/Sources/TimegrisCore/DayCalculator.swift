import Foundation

/// En stemplet periode. `end == nil` betyr at den pågår.
public struct WorkPeriod: Sendable, Equatable, Codable, Hashable {
    public var start: Date
    public var end: Date?

    public init(start: Date, end: Date? = nil) {
        self.start = start
        self.end = end
    }
}

/// Det brukeren har valgt for en bestemt dag.
public struct DayOptions: Sendable, Equatable, Codable, Hashable {
    /// Overstyrt lunsjlengde. `nil` = standard (og kun over terskelen).
    public var lunchMinutes: Int?
    /// Om frokost trekkes denne dagen.
    public var breakfast: Bool

    public init(lunchMinutes: Int? = nil, breakfast: Bool = false) {
        self.lunchMinutes = lunchMinutes
        self.breakfast = breakfast
    }
}

/// Resultatet for én dag.
public struct DayResult: Sendable, Equatable {
    public var presenceMinutes: Int
    public var lunchMinutes: Int
    public var breakfastMinutes: Int
    public var workedMinutes: Int
    /// Bidrag til timebanken (+/−).
    public var balanceMinutes: Int
    public var isWeekend: Bool
}

public struct DayCalculator: Sendable {
    public var rules: Rules
    public var calendar: Calendar

    public init(rules: Rules = .standard, calendar: Calendar = .oslo) {
        self.rules = rules
        self.calendar = calendar
    }

    /// Beregner en dag. Pågående perioder regnes frem til `now`.
    public func calculate(
        periods: [WorkPeriod],
        options: DayOptions = DayOptions(),
        day: Date,
        now: Date = Date()
    ) -> DayResult {
        let weekend = calendar.isDateInWeekend(day)
        let presence = presenceMinutes(periods, now: now)

        guard presence > 0 else {
            return DayResult(presenceMinutes: 0, lunchMinutes: 0, breakfastMinutes: 0,
                             workedMinutes: 0, balanceMinutes: 0, isWeekend: weekend)
        }

        let lunch: Int
        if let override = options.lunchMinutes {
            lunch = max(0, override)
        } else {
            lunch = presence > rules.lunchThresholdMinutes ? rules.defaultLunchMinutes : 0
        }
        let breakfast = options.breakfast ? rules.breakfastMinutes : 0
        let worked = max(0, presence - lunch - breakfast)

        return DayResult(
            presenceMinutes: presence,
            lunchMinutes: lunch,
            breakfastMinutes: breakfast,
            workedMinutes: worked,
            balanceMinutes: balance(worked: worked, weekend: weekend),
            isWeekend: weekend
        )
    }

    /// Bidrag til timebanken gitt arbeidstid.
    public func balance(worked: Int, weekend: Bool) -> Int {
        if weekend { return worked }
        if worked > rules.upperNormMinutes { return worked - rules.upperNormMinutes }
        if worked < rules.lowerNormMinutes { return worked - rules.lowerNormMinutes }
        return 0
    }

    /// Sum tilstedetid i hele minutter.
    public func presenceMinutes(_ periods: [WorkPeriod], now: Date) -> Int {
        let seconds = periods.reduce(0.0) { sum, p in
            let end = p.end ?? now
            return sum + max(0, end.timeIntervalSince(p.start))
        }
        return Int(seconds / 60)
    }

    /// Slår sammen perioder med opphold kortere enn `rules.mergeGapMinutes`.
    public func merged(_ periods: [WorkPeriod]) -> [WorkPeriod] {
        let sorted = periods.sorted { $0.start < $1.start }
        var result: [WorkPeriod] = []
        for p in sorted {
            guard var last = result.last else { result.append(p); continue }
            guard let lastEnd = last.end else {
                // Pågående periode sluker alt etter seg.
                continue
            }
            let gap = p.start.timeIntervalSince(lastEnd)
            if gap < Double(rules.mergeGapMinutes * 60) {
                if let pEnd = p.end {
                    last.end = max(lastEnd, pEnd)
                } else {
                    last.end = nil
                }
                result[result.count - 1] = last
            } else {
                result.append(p)
            }
        }
        return result
    }

    /// Når arbeidstiden når `targetWorkedMinutes`, gitt at nåværende periode pågår.
    /// Tar hensyn til at lunsj først trekkes etter terskelen. `nil` hvis ingen pågående periode.
    public func timeWhenReaching(
        targetWorkedMinutes: Int,
        periods: [WorkPeriod],
        options: DayOptions = DayOptions(),
        now: Date = Date()
    ) -> Date? {
        guard periods.contains(where: { $0.end == nil }) else { return nil }
        let presence = presenceMinutes(periods, now: now)
        let breakfast = options.breakfast ? rules.breakfastMinutes : 0
        var neededPresence = targetWorkedMinutes + breakfast
        if let override = options.lunchMinutes {
            neededPresence += override
        } else if neededPresence > rules.lunchThresholdMinutes {
            neededPresence += rules.defaultLunchMinutes
        }
        let remaining = neededPresence - presence
        return now.addingTimeInterval(Double(remaining * 60))
    }
}

extension Calendar {
    /// Gregoriansk kalender i norsk tidssone med mandag som første ukedag.
    public static var oslo: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Oslo")!
        cal.firstWeekday = 2
        cal.locale = Locale(identifier: "nb_NO")
        return cal
    }
}
