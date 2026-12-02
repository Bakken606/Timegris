import Foundation
import Testing
@testable import TimegrisCore

@Suite("Regelhistorikk")
struct RuleHistoryTests {
    let custom = Rules(lowerNormMinutes: 420, upperNormMinutes: 420, defaultLunchMinutes: 20)

    @Test func standardBeforeFirstChange() {
        let h = RuleHistory([RuleVersion(validFrom: at(0, day: 3), rules: custom)])
        #expect(h.rules(for: at(12, day: 2)) == .standard)
    }

    @Test func changeAppliesFromItsDay() {
        let h = RuleHistory([RuleVersion(validFrom: at(15, day: 3), rules: custom)])
        #expect(h.rules(for: at(6, day: 3)) == custom)
        #expect(h.rules(for: at(6, day: 4)) == custom)
    }

    @Test func latestVersionWins() {
        let later = Rules(lowerNormMinutes: 480, upperNormMinutes: 480)
        let h = RuleHistory([RuleVersion(validFrom: at(0, day: 5), rules: later),
                             RuleVersion(validFrom: at(0, day: 3), rules: custom)])
        #expect(h.rules(for: at(0, day: 4)) == custom)
        #expect(h.rules(for: at(0, day: 6)) == later)
    }

    @Test func customRulesChangeResult() {
        // 07–15 = 8 t − 20 min lunsj = 7 t 40; norm 7 t uten nullsone → +40
        let h = RuleHistory([RuleVersion(validFrom: at(0, day: 1), rules: custom)])
        let r = h.calculator(for: wednesday).calculate(periods: [period((7, 0), (15, 0))], day: wednesday)
        #expect(r.balanceMinutes == 40)
    }

    @Test func differencesDescribeChanges() {
        let d = custom.differences(from: .standard)
        #expect(d.contains("Normal dag: 7 t 30 min → 7 t"))
        #expect(d.contains("Lunsj: 30 min → 20 min"))
        #expect(d.count == 3)
    }
}
