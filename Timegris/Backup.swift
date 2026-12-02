import Foundation
import SwiftData
import SwiftUI
import TimegrisCore
import UniformTypeIdentifiers

/// Full sikkerhetskopi av alle data og innstillinger som JSON.
struct Backup: Codable {
    struct P: Codable { var id: UUID; var start: Date; var end: Date?; var source: String }
    struct D: Codable { var day: Date; var lunchMinutes: Int?; var breakfast: Bool?; var note: String? }
    struct B: Codable { var id: UUID; var date: Date; var minutes: Int; var kind: String; var note: String; var createdAt: Date }
    struct L: Codable { var timestamp: Date; var title: String; var detail: String }

    var app = "Timegris"
    var version = 1
    var exportedAt: Date
    var periods: [P]
    var daySettings: [D]
    var bank: [B]
    var log: [L]
    var settings: [String: Double]
    var rules: [RuleVersion]?

    /// Innstillinger som tas med (alle lagres som tall for enkelhets skyld).
    static let settingKeys: [(key: String, isBool: Bool)] = [
        (SettingsKey.breakfastDefault, true), (SettingsKey.autoEnabled, true), (SettingsKey.hasWorkplace, true),
        (SettingsKey.workLat, false), (SettingsKey.workLon, false), (SettingsKey.workRadius, false),
        (SettingsKey.inStart, false), (SettingsKey.inEnd, false), (SettingsKey.outStart, false),
        (SettingsKey.outEnd, false), (SettingsKey.reminderEnabled, true), (SettingsKey.reminderMinute, false),
        (SettingsKey.noteAlertEnabled, true), (SettingsKey.noteAlertMinutes, false),
    ]

    static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }

    static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}

enum BackupError: LocalizedError {
    case notTimegris

    var errorDescription: String? { "Filen er ikke en sikkerhetskopi fra Timegris." }
}

extension TimeStore {
    func makeBackup() throws -> Data {
        let periods = try context.fetch(FetchDescriptor<Period>())
        let settings = try context.fetch(FetchDescriptor<DaySetting>())
        let bank = try context.fetch(FetchDescriptor<BankRecord>())
        let logs = try context.fetch(FetchDescriptor<LogRecord>())
        let d = UserDefaults.standard
        var prefs: [String: Double] = [:]
        for (key, _) in Backup.settingKeys {
            if let v = d.object(forKey: key) as? NSNumber { prefs[key] = v.doubleValue }
        }
        let backup = Backup(
            exportedAt: Date(),
            periods: periods.map { .init(id: $0.id, start: $0.start, end: $0.end, source: $0.sourceRaw) },
            daySettings: settings.map { .init(day: $0.day, lunchMinutes: $0.lunchMinutes, breakfast: $0.breakfast, note: $0.note) },
            bank: bank.map { .init(id: $0.id, date: $0.date, minutes: $0.minutes, kind: $0.kindRaw, note: $0.note, createdAt: $0.createdAt) },
            log: logs.map { .init(timestamp: $0.timestamp, title: $0.title, detail: $0.detail) },
            settings: prefs,
            rules: ruleRecords().map(\.version))
        return try Backup.encoder.encode(backup)
    }

    /// Erstatter alle data med innholdet i sikkerhetskopien.
    func restore(from data: Data) throws -> Backup {
        let backup = try Backup.decoder.decode(Backup.self, from: data)
        guard backup.app == "Timegris" else { throw BackupError.notTimegris }

        try context.delete(model: Period.self)
        try context.delete(model: DaySetting.self)
        try context.delete(model: BankRecord.self)
        try context.delete(model: LogRecord.self)
        try context.delete(model: RuleRecord.self)
        for v in backup.rules ?? [] {
            context.insert(RuleRecord(validFrom: v.validFrom, rules: v.rules))
        }

        for p in backup.periods {
            let period = Period(start: p.start, end: p.end, source: StampSource(rawValue: p.source) ?? .manual)
            period.id = p.id
            context.insert(period)
        }
        for s in backup.daySettings {
            let setting = DaySetting(day: s.day)
            setting.lunchMinutes = s.lunchMinutes
            setting.breakfast = s.breakfast
            setting.note = s.note
            context.insert(setting)
        }
        for b in backup.bank {
            let record = BankRecord(date: b.date, minutes: b.minutes,
                                    kind: BankEntry.Kind(rawValue: b.kind) ?? .adjustment, note: b.note)
            record.id = b.id
            record.createdAt = b.createdAt
            context.insert(record)
        }
        for l in backup.log {
            let log = LogRecord(title: l.title, detail: l.detail)
            log.timestamp = l.timestamp
            context.insert(log)
        }

        let d = UserDefaults.standard
        for (key, isBool) in Backup.settingKeys {
            guard let v = backup.settings[key] else { continue }
            if isBool { d.set(v != 0, forKey: key) }
            else if key == SettingsKey.workLat || key == SettingsKey.workLon || key == SettingsKey.workRadius { d.set(v, forKey: key) }
            else { d.set(Int(v), forKey: key) }
        }

        log("Gjenopprettet fra sikkerhetskopi",
            "\(backup.periods.count) perioder og \(backup.bank.count) bankposter fra \(Fmt.dateTime(backup.exportedAt))")
        try context.save()
        ExternalSync.refresh(store: self)
        return backup
    }

    /// Én rad per dag, klar for Excel/Numbers (semikolon og desimalkomma).
    func makeCSV(now: Date = Date()) -> Data {
        let ledger = ledger()
        func hours(_ m: Int) -> String {
            String(format: "%.2f", Double(m) / 60).replacingOccurrences(of: ".", with: ",")
        }
        let dateF = DateFormatter()
        dateF.dateFormat = "yyyy-MM-dd"
        dateF.timeZone = Calendar.oslo.timeZone

        var rows = ["Dato;Ukedag;Perioder;Tilstede (t);Lunsj (t);Frokost (t);Arbeidstid (t);Bidrag (t);Notat"]
        for day in ledger.stampedDays.sorted() {
            let r = ledger.result(for: day, now: now)
            let periods = ledger.periods(for: day)
                .map { "\(Fmt.time($0.start))-\($0.end.map { Fmt.time($0) } ?? "pågår")" }
                .joined(separator: " ")
            let weekday = Fmt.shortDay(day).components(separatedBy: " ").first ?? ""
            rows.append([dateF.string(from: day), weekday, periods, hours(r.presenceMinutes), hours(r.lunchMinutes),
                         hours(r.breakfastMinutes), hours(r.workedMinutes), hours(r.balanceMinutes),
                         (ledger.note(for: day) ?? "").replacingOccurrences(of: ";", with: ",")
                            .replacingOccurrences(of: "\n", with: " ")].joined(separator: ";"))
        }
        let records = (try? context.fetch(FetchDescriptor<BankRecord>(sortBy: [SortDescriptor(\.date)]))) ?? []
        if !records.isEmpty {
            rows.append("")
            rows.append("Dato;Type;Notat;;;;;Timer (t)")
            for b in records {
                rows.append([dateF.string(from: b.date), b.kindLabel, b.note.replacingOccurrences(of: ";", with: ","),
                             "", "", "", "", hours(b.minutes)].joined(separator: ";"))
            }
        }
        rows.append("")
        rows.append("Saldo;;;;;;;\(hours(ledger.balance(now: now)))")
        // BOM så Excel leser æøå riktig.
        return Data(("\u{FEFF}" + rows.joined(separator: "\n")).utf8)
    }
}

/// Fil som kan lagres med .fileExporter.
struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
