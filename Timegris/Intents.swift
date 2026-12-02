import AppIntents
import TimegrisCore

struct StampInIntent: AppIntent {
    static var title: LocalizedStringResource = "Stemple inn"
    static var description = IntentDescription("Stempler inn i Timegris.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let text: String
        switch TimeStore.shared.stampIn(source: .shortcut) {
        case .new(let p): text = "Stemplet inn kl. \(Fmt.time(p.start))."
        case .reopened(let p): text = "Perioden fra kl. \(Fmt.time(p.start)) fortsetter."
        case .alreadyIn: text = "Du er allerede stemplet inn."
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

struct StampOutIntent: AppIntent {
    static var title: LocalizedStringResource = "Stemple ut"
    static var description = IntentDescription("Stempler ut i Timegris.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = TimeStore.shared
        guard let p = store.stampOut(source: .shortcut) else {
            return .result(dialog: "Du er ikke stemplet inn.")
        }
        let balance = store.ledger().balance(now: Date())
        return .result(dialog: IntentDialog(stringLiteral:
            "Stemplet ut kl. \(Fmt.time(p.end ?? Date())). Timebank: \(Fmt.signed(balance))."))
    }
}

struct BalanceIntent: AppIntent {
    static var title: LocalizedStringResource = "Saldo i timebanken"
    static var description = IntentDescription("Viser saldoen i timebanken.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<Int> {
        let balance = TimeStore.shared.ledger().balance(now: Date())
        return .result(value: balance, dialog: IntentDialog(stringLiteral: "Timebanken står på \(Fmt.signed(balance))."))
    }
}

struct TimegrisShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StampInIntent(),
                    phrases: ["Stemple inn i \(.applicationName)"],
                    shortTitle: "Stemple inn", systemImageName: "arrow.right.to.line")
        AppShortcut(intent: StampOutIntent(),
                    phrases: ["Stemple ut i \(.applicationName)"],
                    shortTitle: "Stemple ut", systemImageName: "arrow.left.to.line")
        AppShortcut(intent: BalanceIntent(),
                    phrases: ["Hva er saldoen i \(.applicationName)"],
                    shortTitle: "Saldo", systemImageName: "banknote")
    }
}
