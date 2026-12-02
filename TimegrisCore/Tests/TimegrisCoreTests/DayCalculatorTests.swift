import Foundation
import Testing
@testable import TimegrisCore

let cal = Calendar.oslo

/// 2026-12-02 er en onsdag, 2026-12-05 en lørdag.
func at(_ h: Int, _ m: Int = 0, day: Int = 2) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m))!
}

func period(_ from: (Int, Int), _ to: (Int, Int)?, day: Int = 2) -> WorkPeriod {
    WorkPeriod(start: at(from.0, from.1, day: day), end: to.map { at($0.0, $0.1, day: day) })
}

let calc = DayCalculator()
let wednesday = at(0)
let saturday = at(0, day: 5)

@Suite("Hverdag – tabellen i planen")
struct WeekdayTable {
    @Test func plusOverEight() {
        let r = calc.calculate(periods: [period((7, 0), (16, 0))], day: wednesday)
        #expect(r.workedMinutes == 510)
        #expect(r.balanceMinutes == 30)
    }

    @Test func zeroAtEight() {
        let r = calc.calculate(periods: [period((7, 0), (15, 30))], day: wednesday)
        #expect(r.workedMinutes == 480)
        #expect(r.balanceMinutes == 0)
    }

    @Test func zeroAtSevenAndAHalf() {
        let r = calc.calculate(periods: [period((7, 0), (15, 0))], day: wednesday)
        #expect(r.workedMinutes == 450)
        #expect(r.balanceMinutes == 0)
    }

    @Test func zeroInBetween() {
        let r = calc.calculate(periods: [period((7, 0), (15, 15))], day: wednesday)
        #expect(r.balanceMinutes == 0)
    }

    @Test func minusUnderSevenAndAHalf() {
        let r = calc.calculate(periods: [period((7, 0), (14, 30))], day: wednesday)
        #expect(r.workedMinutes == 420)
        #expect(r.balanceMinutes == -30)
    }

    @Test func noStampingIsZero() {
        let r = calc.calculate(periods: [], day: wednesday)
        #expect(r.balanceMinutes == 0)
    }
}

@Suite("Lunsj og frokost")
struct Deductions {
    @Test func noLunchOnShortDay() {
        // 4 t tilstede → ingen lunsj, 4 t arbeid → −3,5 t
        let r = calc.calculate(periods: [period((8, 0), (12, 0))], day: wednesday)
        #expect(r.lunchMinutes == 0)
        #expect(r.balanceMinutes == -210)
    }

    @Test func noLunchAtExactlyFiveHours() {
        let r = calc.calculate(periods: [period((8, 0), (13, 0))], day: wednesday)
        #expect(r.lunchMinutes == 0)
    }

    @Test func lunchJustOverFiveHours() {
        let r = calc.calculate(periods: [period((8, 0), (13, 1))], day: wednesday)
        #expect(r.lunchMinutes == 30)
    }

    @Test func shortenedLunch() {
        // 07–15:20 = 8 t 20 min, 20 min lunsj → 8 t arbeid → 0
        let r = calc.calculate(periods: [period((7, 0), (15, 20))],
                               options: DayOptions(lunchMinutes: 20), day: wednesday)
        #expect(r.workedMinutes == 480)
        #expect(r.balanceMinutes == 0)
    }

    @Test func breakfastDeducted() {
        // 07–16 = 9 t − 30 − 15 = 8 t 15 → +15
        let r = calc.calculate(periods: [period((7, 0), (16, 0))],
                               options: DayOptions(breakfast: true), day: wednesday)
        #expect(r.breakfastMinutes == 15)
        #expect(r.balanceMinutes == 15)
    }

    @Test func workedNeverNegative() {
        let r = calc.calculate(periods: [period((8, 0), (8, 10))],
                               options: DayOptions(lunchMinutes: 30, breakfast: true), day: wednesday)
        #expect(r.workedMinutes == 0)
    }
}

@Suite("Helg")
struct Weekend {
    @Test func weekendIsPurePlus() {
        let r = calc.calculate(periods: [period((10, 0), (13, 0), day: 5)], day: saturday)
        #expect(r.isWeekend)
        #expect(r.balanceMinutes == 180)
    }

    @Test func weekendLunchFollowsSameRule() {
        let r = calc.calculate(periods: [period((8, 0), (14, 0), day: 5)], day: saturday)
        #expect(r.lunchMinutes == 30)
        #expect(r.balanceMinutes == 330)
    }
}

@Suite("Flere perioder og sammenslåing")
struct Periods {
    @Test func multiplePeriodsSum() {
        // 07–11 + 12–16 = 8 t tilstede − 30 = 7,5 → 0
        let r = calc.calculate(periods: [period((7, 0), (11, 0)), period((12, 0), (16, 0))],
                               day: wednesday)
        #expect(r.presenceMinutes == 480)
        #expect(r.balanceMinutes == 0)
    }

    @Test func shortGapMerged() {
        let merged = calc.merged([period((7, 0), (11, 0)), period((11, 9), (15, 0))])
        #expect(merged == [period((7, 0), (15, 0))])
    }

    @Test func longGapKept() {
        let merged = calc.merged([period((7, 0), (11, 0)), period((11, 10), (15, 0))])
        #expect(merged.count == 2)
    }

    @Test func mergeIntoOngoing() {
        let merged = calc.merged([period((7, 0), (11, 0)), period((11, 5), nil)])
        #expect(merged == [period((7, 0), nil)])
    }

    @Test func ongoingCountsUntilNow() {
        let r = calc.calculate(periods: [period((7, 0), nil)], day: wednesday, now: at(12, 0))
        #expect(r.presenceMinutes == 300)
    }
}

@Suite("Når når jeg 7,5 / 8 t")
struct Projection {
    @Test func reachEightHours() {
        let t = calc.timeWhenReaching(targetWorkedMinutes: 480, periods: [period((7, 0), nil)],
                                      now: at(9, 0))
        #expect(t == at(15, 30))
    }

    @Test func reachWithBreakfast() {
        let t = calc.timeWhenReaching(targetWorkedMinutes: 450, periods: [period((7, 0), nil)],
                                      options: DayOptions(breakfast: true), now: at(9, 0))
        #expect(t == at(15, 15))
    }

    @Test func nilWhenNotStampedIn() {
        let t = calc.timeWhenReaching(targetWorkedMinutes: 450, periods: [period((7, 0), (9, 0))],
                                      now: at(10, 0))
        #expect(t == nil)
    }
}

@Suite("Tidsvindu")
struct Windows {
    @Test func insideMorningWindow() {
        #expect(TimeWindow.defaultIn.contains(at(6, 30)))
    }

    @Test func outsideEvening() {
        #expect(!TimeWindow.defaultOut.contains(at(21, 0)))
    }

    @Test func endIsExclusive() {
        #expect(!TimeWindow.defaultIn.contains(at(10, 0)))
    }

    @Test func neverOnWeekend() {
        #expect(!TimeWindow.defaultIn.contains(at(7, 0, day: 5)))
    }
}

@Suite("Timebank")
struct BankTests {
    @Test func balanceSumsDaysAndEntries() {
        let bank = Bank()
        let periods = [
            period((7, 0), (16, 0), day: 1),   // tirsdag +30
            period((7, 0), (14, 30), day: 2),  // onsdag −30
            period((7, 0), (17, 0), day: 3),   // torsdag +90
        ]
        let entries = [
            BankEntry(date: at(0, day: 1), minutes: 600, kind: .adjustment, note: "Startsaldo"),
            BankEntry.timeOff(date: at(0, day: 4), minutes: 450),
        ]
        let total = bank.balance(periods: periods, options: [:], entries: entries,
                                 defaultBreakfast: false, now: at(23, 0, day: 4))
        #expect(total == 30 - 30 + 90 + 600 - 450)
    }

    @Test func defaultBreakfastApplied() {
        let total = Bank().balance(periods: [period((7, 0), (16, 0))], options: [:], entries: [],
                                   defaultBreakfast: true, now: at(23, 0))
        #expect(total == 15)
    }

    @Test func dayOptionOverridesDefaultBreakfast() {
        let total = Bank().balance(periods: [period((7, 0), (16, 0))],
                                   options: [wednesday: DayOptions(breakfast: false)],
                                   entries: [], defaultBreakfast: true, now: at(23, 0))
        #expect(total == 30)
    }

    @Test func format() {
        #expect(MinutesFormat.signed(90) == "+1 t 30 min")
        #expect(MinutesFormat.signed(-15) == "−15 min")
        #expect(MinutesFormat.signed(0) == "0 min")
        #expect(MinutesFormat.signed(120) == "+2 t")
    }
}
