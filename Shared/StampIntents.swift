import AppIntents
import Foundation

// Intensjonene er LiveActivityIntent, slik at iOS kjører dem i selve appen
// også når de trykkes i en widget, Live Activity eller Kontrollsenteret.
// Widget-utvidelsen (WIDGET) har ikke databasen, men trenger typene.

struct StampInIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stemple inn"
    static var description = IntentDescription("Stempler inn i Timegris.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        #if WIDGET
        return .result(dialog: "")
        #else
        let text = await MainActor.run { () -> String in
            switch TimeStore.shared.stampIn(source: .shortcut) {
            case .new(let p): return "Stemplet inn kl. \(Fmt.time(p.start))."
            case .reopened(let p): return "Perioden fra kl. \(Fmt.time(p.start)) fortsetter."
            case .alreadyIn: return "Du er allerede stemplet inn."
            }
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
        #endif
    }
}

struct StampOutIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stemple ut"
    static var description = IntentDescription("Stempler ut i Timegris.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        #if WIDGET
        return .result(dialog: "")
        #else
        let text = await MainActor.run { () -> String in
            let store = TimeStore.shared
            guard let p = store.stampOut(source: .shortcut) else { return "Du er ikke stemplet inn." }
            let balance = store.ledger().balance(now: Date())
            return "Stemplet ut kl. \(Fmt.time(p.end ?? Date())). Timebank: \(Fmt.signed(balance))."
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
        #endif
    }
}

/// Bytter mellom inn og ut. Brukes av knappen i widgeten.
struct ToggleStampIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stemple inn eller ut"
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        #if !WIDGET
        await MainActor.run {
            let store = TimeStore.shared
            if store.isStampedIn {
                store.stampOut(source: .widget)
            } else {
                store.stampIn(source: .widget)
            }
        }
        #endif
        return .result()
    }
}

/// Bryteren i Kontrollsenteret.
struct SetStampIntent: SetValueIntent, LiveActivityIntent {
    static var title: LocalizedStringResource = "Sett stempling"
    static var isDiscoverable = false

    @Parameter(title: "Innstemplet")
    var value: Bool

    init() {}

    func perform() async throws -> some IntentResult {
        #if !WIDGET
        let on = value
        await MainActor.run {
            let store = TimeStore.shared
            if on {
                store.stampIn(source: .widget)
            } else {
                store.stampOut(source: .widget)
            }
        }
        #endif
        return .result()
    }
}
