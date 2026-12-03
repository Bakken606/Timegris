import Foundation
import SwiftData
import TimegrisCore

/// Demomodus for skjermbilder: start appen med `-demo YES`.
/// Bruker en database i minnet med eksempeldata, og rører ikke ekte data.
enum Demo {
    static var isActive: Bool { UserDefaults.standard.bool(forKey: "demo") }
    /// Viser én bestemt skjerm (for skjermbilder): rules, geolog, day, data.
    static var screen: String? { isActive ? UserDefaults.standard.string(forKey: "screen") : nil }
    /// Lar perioden fra i går stå åpen, så «Glemt å stemple ut?» vises.
    static var stale: Bool { isActive && UserDefaults.standard.bool(forKey: "stale") }
    /// Dagen med notat i eksempeldataene.
    @MainActor static var noteDay: Date?

    @MainActor
    static func seed(_ context: ModelContext) {
        let cal = Calendar.oslo
        let today = cal.startOfDay(for: Date())

        func at(_ day: Date, _ h: Int, _ m: Int) -> Date {
            cal.date(bySettingHour: h, minute: m, second: 0, of: day)!
        }

        // (inn t, inn m, ut t, ut m, lunsj, frokost)
        let pattern: [(Int, Int, Int, Int, Int?, Bool?)] = [
            (7, 2, 15, 48, nil, nil),
            (6, 55, 15, 31, nil, nil),
            (7, 30, 16, 40, 20, nil),
            (7, 10, 14, 35, nil, nil),
            (6, 45, 16, 5, nil, true),
            (7, 5, 15, 20, nil, nil),
            (8, 15, 17, 2, nil, nil),
        ]

        var i = 0
        var timeOffDay: Date?
        var yesterdayPeriod: Period?
        for offset in 1...16 {
            let day = cal.date(byAdding: .day, value: -offset, to: today)!
            if cal.isDateInWeekend(day) {
                if offset > 7 && offset < 12 && cal.component(.weekday, from: day) == 7 {
                    context.insert(Period(start: at(day, 10, 0), end: at(day, 13, 0), source: .manual))
                }
                continue
            }
            if offset == 6 { timeOffDay = day; continue }
            let p = pattern[i % pattern.count]
            i += 1
            let source: StampSource = i % 4 == 0 ? .manual : .geofence
            let period = Period(start: at(day, p.0, p.1), end: at(day, p.2, p.3), source: source)
            context.insert(period)
            if offset == 1 { yesterdayPeriod = period }
            if p.4 != nil || p.5 != nil || p.2 >= 17 {
                let s = DaySetting(day: day)
                s.lunchMinutes = p.4
                s.breakfast = p.5
                if p.2 >= 17 {
                    s.note = "Ble igjen for å bli ferdig med leveransen til Bergen"
                    noteDay = day
                }
                context.insert(s)
            }
        }

        // I dag: innstemplet siden 07:02, med en kort tur ut.
        if stale {
            if let yesterdayPeriod {
                yesterdayPeriod.end = nil
            } else {
                context.insert(Period(start: at(cal.date(byAdding: .day, value: -1, to: today)!, 7, 2), end: nil, source: .geofence))
            }
        } else {
            // Innstemplet for 4 t 28 min siden, uansett når skjermbildet tas.
            let start = min(at(today, 7, 2), Date().addingTimeInterval(-(4 * 3600 + 28 * 60)))
            context.insert(Period(start: start, end: nil, source: .geofence))
        }

        context.insert(BankRecord(date: cal.date(byAdding: .day, value: -17, to: today)!,
                                  minutes: 12 * 60, kind: .adjustment, note: "Startsaldo fra lista på kontoret"))
        if let timeOffDay {
            context.insert(BankRecord(date: timeOffDay, minutes: -450, kind: .timeOff, note: "Langhelg"))
        }

        context.insert(LogRecord(title: "Justering av saldo", detail: "+12 t: Startsaldo fra lista på kontoret"))
        context.insert(LogRecord(title: "Avspasering", detail: "−7 t 30 min: Langhelg"))
        context.insert(LogRecord(title: "Endret lunsj", detail: "standard → 20 min"))
        context.insert(LogRecord(title: "Stemplet inn", detail: "Kl. 07:02, automatisk"))
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        context.insert(GeofenceEvent(eventDate: at(today, 7, 2), kind: "Kom til jobb", outcome: "Stemplet inn", didStamp: true))
        context.insert(GeofenceEvent(eventDate: at(yesterday, 21, 14), kind: "Kom til jobb", outcome: "Ignorert: utenfor vinduet 05:00–10:00", didStamp: false))
        context.insert(GeofenceEvent(eventDate: at(yesterday, 15, 31), kind: "Forlot jobb", outcome: "Stemplet ut", didStamp: true))
        context.insert(GeofenceEvent(eventDate: at(yesterday, 11, 38), kind: "Kom til jobb", outcome: "Tilbake innen 10 min, perioden fra 06:55 fortsetter", didStamp: true))
        context.insert(GeofenceEvent(eventDate: at(yesterday, 11, 31), kind: "Forlot jobb", outcome: "Ignorert: utenfor vinduet 13:00–20:00", didStamp: false))
        try? context.save()
    }
}
