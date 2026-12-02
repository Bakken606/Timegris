import AppIntents
import TimegrisCore

// StampInIntent og StampOutIntent ligger i Shared/StampIntents.swift.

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
