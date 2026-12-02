import Foundation
import SwiftData
import TimegrisCore

// Alle modeller er CloudKit-kompatible: standardverdier på alt, ingen unike felter, ingen relasjoner.

enum StampSource: String, Codable {
    case manual, geofence, shortcut, widget

    var label: String {
        switch self {
        case .manual: "manuelt"
        case .geofence: "automatisk"
        case .shortcut: "via Snarveier"
        case .widget: "fra widget"
        }
    }
}

@Model
final class Period {
    var id: UUID = UUID()
    var start: Date = Date()
    var end: Date? = nil
    var sourceRaw: String = StampSource.manual.rawValue

    init(start: Date, end: Date? = nil, source: StampSource) {
        self.id = UUID()
        self.start = start
        self.end = end
        self.sourceRaw = source.rawValue
    }

    var source: StampSource { StampSource(rawValue: sourceRaw) ?? .manual }
    var workPeriod: WorkPeriod { WorkPeriod(start: start, end: end) }
    var day: Date { Calendar.oslo.startOfDay(for: start) }
}

/// Valg for en bestemt dag. `nil` betyr «bruk standard».
@Model
final class DaySetting {
    var day: Date = Date.distantPast
    var lunchMinutes: Int? = nil
    var breakfast: Bool? = nil
    var note: String? = nil

    init(day: Date) {
        self.day = Calendar.oslo.startOfDay(for: day)
    }
}

@Model
final class BankRecord {
    var id: UUID = UUID()
    var date: Date = Date()
    var minutes: Int = 0
    var kindRaw: String = BankEntry.Kind.adjustment.rawValue
    var note: String = ""
    var createdAt: Date = Date()

    init(date: Date, minutes: Int, kind: BankEntry.Kind, note: String) {
        self.id = UUID()
        self.date = date
        self.minutes = minutes
        self.kindRaw = kind.rawValue
        self.note = note
        self.createdAt = Date()
    }

    var kind: BankEntry.Kind { BankEntry.Kind(rawValue: kindRaw) ?? .adjustment }
    var entry: BankEntry { BankEntry(date: date, minutes: minutes, kind: kind, note: note) }
    var kindLabel: String { kind == .timeOff ? "Avspasering" : "Justering" }
}

@Model
final class LogRecord {
    var timestamp: Date = Date()
    var title: String = ""
    var detail: String = ""

    init(title: String, detail: String) {
        self.timestamp = Date()
        self.title = title
        self.detail = detail
    }
}

/// Hva iOS meldte om arbeidsstedet, og hva appen gjorde med det. Brukes til feilsøking.
@Model
final class GeofenceEvent {
    var timestamp: Date = Date()
    var eventDate: Date = Date()
    var kind: String = ""
    var outcome: String = ""
    var didStamp: Bool = false

    init(eventDate: Date, kind: String, outcome: String, didStamp: Bool) {
        self.timestamp = Date()
        self.eventDate = eventDate
        self.kind = kind
        self.outcome = outcome
        self.didStamp = didStamp
    }
}

/// Regler som gjelder fra og med `validFrom`. Ny rad (eller oppdatert rad for i dag) hver gang reglene endres.
@Model
final class RuleRecord {
    var validFrom: Date = Date.distantPast
    var lowerNorm: Int = 450
    var upperNorm: Int = 480
    var lunch: Int = 30
    var lunchThreshold: Int = 300
    var breakfast: Int = 15
    var mergeGap: Int = 10

    init(validFrom: Date, rules: Rules) {
        self.validFrom = Calendar.oslo.startOfDay(for: validFrom)
        self.rules = rules
    }

    var rules: Rules {
        get {
            Rules(lowerNormMinutes: lowerNorm, upperNormMinutes: upperNorm, defaultLunchMinutes: lunch,
                  lunchThresholdMinutes: lunchThreshold, breakfastMinutes: breakfast, mergeGapMinutes: mergeGap)
        }
        set {
            lowerNorm = newValue.lowerNormMinutes
            upperNorm = newValue.upperNormMinutes
            lunch = newValue.defaultLunchMinutes
            lunchThreshold = newValue.lunchThresholdMinutes
            breakfast = newValue.breakfastMinutes
            mergeGap = newValue.mergeGapMinutes
        }
    }

    var version: RuleVersion { RuleVersion(validFrom: validFrom, rules: rules) }
}
