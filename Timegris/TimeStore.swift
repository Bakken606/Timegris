import Foundation
import SwiftData
import TimegrisCore

/// All endring av data går gjennom her, slik at alt logges likt
/// uansett om det kommer fra skjermen, geofence eller Snarveier.
@MainActor
final class TimeStore {
    static let shared = TimeStore()

    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    private init() {
        let schema = Schema([Period.self, DaySetting.self, BankRecord.self, LogRecord.self, GeofenceEvent.self, RuleRecord.self])
        // .automatic: bruker iCloud når appen får iCloud-tillatelse, ellers kun lokalt.
        let config = Demo.isActive
            ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            : ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        do {
            container = try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("Kunne ikke åpne databasen: \(error)")
        }
        if Demo.isActive { Demo.seed(container.mainContext) }
    }

    // MARK: - Oppslag

    func openPeriod() -> Period? {
        let d = FetchDescriptor<Period>(predicate: #Predicate { $0.end == nil },
                                        sortBy: [SortDescriptor(\.start, order: .reverse)])
        return (try? context.fetch(d))?.first
    }

    func lastClosedPeriod() -> Period? {
        var d = FetchDescriptor<Period>(predicate: #Predicate { $0.end != nil },
                                        sortBy: [SortDescriptor(\.start, order: .reverse)])
        d.fetchLimit = 1
        return (try? context.fetch(d))?.first
    }

    func period(id: UUID) -> Period? {
        let d = FetchDescriptor<Period>(predicate: #Predicate { $0.id == id })
        return (try? context.fetch(d))?.first
    }

    func daySetting(for day: Date) -> DaySetting? {
        let start = Calendar.oslo.startOfDay(for: day)
        let d = FetchDescriptor<DaySetting>(predicate: #Predicate { $0.day == start })
        return (try? context.fetch(d))?.first
    }

    func ledger() -> Ledger {
        Ledger(periods: (try? context.fetch(FetchDescriptor<Period>())) ?? [],
               settings: (try? context.fetch(FetchDescriptor<DaySetting>())) ?? [],
               bank: (try? context.fetch(FetchDescriptor<BankRecord>())) ?? [],
               rules: ruleRecords(),
               defaultBreakfast: AppSettings.current.breakfastDefault)
    }

    func ruleRecords() -> [RuleRecord] {
        (try? context.fetch(FetchDescriptor<RuleRecord>())) ?? []
    }

    /// Reglene som gjelder i dag.
    var rules: Rules {
        RuleHistory(ruleRecords().map(\.version)).rules(for: Date())
    }

    /// Lagrer nye regler fra og med i dag. Tidligere dager beholder sine regler.
    func saveRules(_ new: Rules) {
        let old = rules
        guard new != old else { return }
        let today = Calendar.oslo.startOfDay(for: Date())
        if let existing = ruleRecords().first(where: { $0.validFrom == today }) {
            existing.rules = new
        } else {
            context.insert(RuleRecord(validFrom: today, rules: new))
        }
        log("Endret regler", "Gjelder fra \(Fmt.shortDay(today)). " + new.differences(from: old).joined(separator: ", "))
        save()
    }

    var isStampedIn: Bool { openPeriod() != nil }

    /// Om siste periode ble avsluttet så nylig at en ny innstempling bør gjenåpne den.
    func canReopen(at date: Date) -> Bool {
        guard let last = lastClosedPeriod(), let end = last.end else { return false }
        let gap = date.timeIntervalSince(end)
        return gap >= 0 && gap < Double(rules.mergeGapMinutes * 60)
            && Calendar.oslo.isDate(end, inSameDayAs: date)
    }

    // MARK: - Stempling

    enum StampInResult {
        case new(Period)
        case reopened(Period)
        case alreadyIn
    }

    @discardableResult
    func stampIn(source: StampSource, at date: Date = Date()) -> StampInResult {
        if openPeriod() != nil { return .alreadyIn }

        if canReopen(at: date), let last = lastClosedPeriod() {
            last.end = nil
            log("Fortsatt innstemplet",
                "Kom tilbake kl. \(Fmt.time(date)) innen \(rules.mergeGapMinutes) min, perioden fra \(Fmt.time(last.start)) fortsetter (\(source.label))")
            save()
            Notifier.scheduleReminderIfNeeded()
            return .reopened(last)
        }

        let p = Period(start: date, source: source)
        context.insert(p)
        log("Stemplet inn", "Kl. \(Fmt.time(date)), \(source.label)")
        save()
        Notifier.scheduleReminderIfNeeded()
        return .new(p)
    }

    @discardableResult
    func stampOut(source: StampSource, at date: Date = Date()) -> Period? {
        guard let p = openPeriod() else { return nil }
        p.end = max(date, p.start)
        log("Stemplet ut", "Kl. \(Fmt.time(p.end!)), \(source.label)")
        save()
        Notifier.cancelReminder()
        askForNoteIfOvertime(day: p.day, delayMinutes: source == .geofence ? rules.mergeGapMinutes : 0)
        return p
    }

    /// Ber om et notat hvis dagen gir mer pluss enn grensen i innstillingene.
    private func askForNoteIfOvertime(day: Date, delayMinutes: Int) {
        let s = AppSettings.current
        guard s.noteAlertEnabled, daySetting(for: day)?.note?.isEmpty ?? true else { return }
        let plus = ledger().result(for: day, now: Date()).balanceMinutes
        guard plus > s.noteAlertMinutes else { return }
        Notifier.askForNote(day: day, plus: plus, delayMinutes: delayMinutes)
    }

    /// Angrer en automatisk stempling fra et varsel.
    func undo(periodID: UUID, kind: String) {
        guard let p = period(id: periodID) else { return }
        Notifier.cancelNoteRequest()
        if kind == "in" {
            log("Angret innstempling", "Perioden fra kl. \(Fmt.time(p.start)) ble fjernet")
            context.delete(p)
            Notifier.cancelReminder()
        } else {
            log("Angret utstempling", "Perioden fra kl. \(Fmt.time(p.start)) pågår igjen")
            p.end = nil
            Notifier.scheduleReminderIfNeeded()
        }
        save()
    }

    /// Åpen periode som startet en tidligere dag (glemt utstempling).
    func staleOpenPeriod(now: Date = Date()) -> Period? {
        guard let p = openPeriod() else { return nil }
        return p.day < Calendar.oslo.startOfDay(for: now) ? p : nil
    }

    func closeForgotten(_ p: Period, end: Date) {
        p.end = max(end, p.start)
        log("Glemt utstempling rettet", "\(Fmt.shortDay(p.start)): ut kl. \(Fmt.time(p.end!)) satt i etterkant")
        save()
        Notifier.cancelReminder()
    }

    // MARK: - Geofence-logg

    func recordGeofence(_ date: Date, kind: String, outcome: String, didStamp: Bool) {
        context.insert(GeofenceEvent(eventDate: date, kind: kind, outcome: outcome, didStamp: didStamp))
        var d = FetchDescriptor<GeofenceEvent>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
        d.fetchOffset = 300
        for old in (try? context.fetch(d)) ?? [] { context.delete(old) }
        save()
    }

    // MARK: - Redigering

    func addPeriod(start: Date, end: Date?) {
        context.insert(Period(start: start, end: end, source: .manual))
        log("La til periode", describe(start, end))
        save()
    }

    func update(_ p: Period, start: Date, end: Date?) {
        let old = describe(p.start, p.end)
        p.start = start
        p.end = end
        log("Endret periode", "\(old) → \(describe(start, end))")
        save()
    }

    func delete(_ p: Period) {
        log("Slettet periode", describe(p.start, p.end))
        context.delete(p)
        save()
    }

    func setLunch(_ minutes: Int?, for day: Date) {
        let s = daySetting(for: day) ?? insertSetting(day)
        let old = s.lunchMinutes.map { Fmt.duration($0) } ?? "standard"
        s.lunchMinutes = minutes
        log("Endret lunsj", "\(Fmt.day(day)): \(old) → \(minutes.map { Fmt.duration($0) } ?? "standard")")
        save()
    }

    func setBreakfast(_ on: Bool, for day: Date) {
        let s = daySetting(for: day) ?? insertSetting(day)
        s.breakfast = on
        log(on ? "Frokost trukket" : "Frokost fjernet", Fmt.day(day))
        save()
    }

    func setNote(_ text: String, for day: Date) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let s = daySetting(for: day) ?? insertSetting(day)
        guard (s.note ?? "") != trimmed else { return }
        s.note = trimmed.isEmpty ? nil : trimmed
        log(trimmed.isEmpty ? "Fjernet notat" : "Notat", "\(Fmt.day(day))\(trimmed.isEmpty ? "" : ": \(trimmed)")")
        save()
    }

    private func insertSetting(_ day: Date) -> DaySetting {
        let s = DaySetting(day: day)
        context.insert(s)
        return s
    }

    // MARK: - Timebank

    func addBankEntry(kind: BankEntry.Kind, minutes: Int, date: Date, note: String) {
        let signed = kind == .timeOff ? -abs(minutes) : minutes
        context.insert(BankRecord(date: date, minutes: signed, kind: kind, note: note))
        let label = kind == .timeOff ? "Avspasering" : "Justering av saldo"
        log(label, "\(Fmt.signed(signed)) \(Fmt.shortDay(date))\(note.isEmpty ? "" : ": \(note)")")
        save()
    }

    func delete(_ r: BankRecord) {
        log("Slettet \(r.kindLabel.lowercased())", "\(Fmt.signed(r.minutes)) \(Fmt.shortDay(r.date))\(r.note.isEmpty ? "" : ": \(r.note)")")
        context.delete(r)
        save()
    }

    // MARK: - Hjelpere

    func log(_ title: String, _ detail: String) {
        context.insert(LogRecord(title: title, detail: detail))
    }

    private func describe(_ start: Date, _ end: Date?) -> String {
        "\(Fmt.shortDay(start)) \(Fmt.time(start))–\(end.map { Fmt.time($0) } ?? "pågår")"
    }

    private func save() {
        try? context.save()
        ExternalSync.refresh(store: self)
    }
}
