import Foundation

/// Regler som gjelder fra og med en bestemt dag.
public struct RuleVersion: Sendable, Equatable, Codable {
    public var validFrom: Date
    public var rules: Rules

    public init(validFrom: Date, rules: Rules) {
        self.validFrom = validFrom
        self.rules = rules
    }
}

/// Historikk over regelendringer. Hver dag beregnes med reglene som gjaldt den dagen,
/// slik at saldoen ikke endrer seg bakover i tid når reglene justeres.
public struct RuleHistory: Sendable {
    public let versions: [RuleVersion]
    public let calendar: Calendar

    public init(_ versions: [RuleVersion], calendar: Calendar = .oslo) {
        self.versions = versions.sorted { $0.validFrom < $1.validFrom }
        self.calendar = calendar
    }

    /// Reglene som gjaldt `day`. Dager før første endring bruker standardreglene.
    public func rules(for day: Date) -> Rules {
        let start = calendar.startOfDay(for: day)
        return versions.last { calendar.startOfDay(for: $0.validFrom) <= start }?.rules ?? .standard
    }

    public func calculator(for day: Date) -> DayCalculator {
        DayCalculator(rules: rules(for: day), calendar: calendar)
    }
}

extension Rules {
    /// Kort beskrivelse av forskjellene mot `other`, til loggen.
    public func differences(from other: Rules) -> [String] {
        var out: [String] = []
        func add(_ name: String, _ a: Int, _ b: Int) {
            if a != b { out.append("\(name): \(MinutesFormat.unsigned(b)) → \(MinutesFormat.unsigned(a))") }
        }
        add("Normal dag", lowerNormMinutes, other.lowerNormMinutes)
        add("Pluss etter", upperNormMinutes, other.upperNormMinutes)
        add("Lunsj", defaultLunchMinutes, other.defaultLunchMinutes)
        add("Lunsj trekkes over", lunchThresholdMinutes, other.lunchThresholdMinutes)
        add("Frokost", breakfastMinutes, other.breakfastMinutes)
        add("Korte turer ut", mergeGapMinutes, other.mergeGapMinutes)
        return out
    }
}
