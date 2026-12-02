import SwiftData
import SwiftUI
import TimegrisCore

extension BankEntry.Kind: @retroactive Identifiable {
    public var id: String { rawValue }
}

struct BankView: View {
    @Query(sort: \Period.start) private var periods: [Period]
    @Query private var settings: [DaySetting]
    @Query(sort: \BankRecord.date, order: .reverse) private var bank: [BankRecord]
    @Query private var ruleRecords: [RuleRecord]
    @AppStorage(SettingsKey.breakfastDefault) private var breakfastDefault = false
    @State private var sheet: BankEntry.Kind?

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let ledger = Ledger(periods: periods, settings: settings, bank: bank,
                                    rules: ruleRecords, defaultBreakfast: breakfastDefault)
                let balance = ledger.balance(now: context.date)

                List {
                    Section {
                        VStack(spacing: 4) {
                            Text("Saldo")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(Fmt.signed(balance))
                                .font(.system(size: 48, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(balance >= 0 ? Color.primary : Color.red)
                            let norm = max(1, ledger.currentRules.lowerNormMinutes)
                            Text("≈ \((Double(balance) / Double(norm)).formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "nb_NO")))) dager à \(Fmt.hoursShort(norm))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }

                    Section {
                        Button("Registrer avspasering", systemImage: "beach.umbrella") { sheet = .timeOff }
                        Button("Juster saldo", systemImage: "plusminus") { sheet = .adjustment }
                    }

                    Section("Poster") {
                        if bank.isEmpty {
                            Text("Ingen avspaseringer eller justeringer ennå.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(bank) { r in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(r.kindLabel)
                                    Text(Fmt.shortDay(r.date) + (r.note.isEmpty ? "" : " · \(r.note)"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                BalanceText(minutes: r.minutes)
                            }
                        }
                        .onDelete { offsets in
                            for i in offsets { TimeStore.shared.delete(bank[i]) }
                        }
                    }

                    Section {
                        NavigationLink("Logg over alle endringer") { LogView() }
                    }
                }
            }
            .navigationTitle("Timebank")
            .sheet(item: $sheet) { BankEntrySheet(kind: $0) }
        }
    }
}

struct BankEntrySheet: View {
    let kind: BankEntry.Kind
    @Environment(\.dismiss) private var dismiss
    @State private var hours: Int
    @State private var minutes: Int
    @State private var positive = true
    @State private var date = Date()
    @State private var note = ""

    init(kind: BankEntry.Kind) {
        self.kind = kind
        let norm = TimeStore.shared.rules.lowerNormMinutes
        _hours = State(initialValue: kind == .timeOff ? norm / 60 : 0)
        _minutes = State(initialValue: kind == .timeOff ? (norm % 60) / 5 * 5 : 0)
    }

    private var total: Int { hours * 60 + minutes }
    private var canSave: Bool { total > 0 && (kind == .timeOff || !note.trimmingCharacters(in: .whitespaces).isEmpty) }

    var body: some View {
        NavigationStack {
            Form {
                if kind == .adjustment {
                    Picker("Retning", selection: $positive) {
                        Text("Legg til").tag(true)
                        Text("Trekk fra").tag(false)
                    }
                    .pickerStyle(.segmented)
                }
                Section("Tid") {
                    Stepper("\(hours) t", value: $hours, in: 0...500)
                    Picker("Minutter", selection: $minutes) {
                        ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { Text("\($0) min").tag($0) }
                    }
                }
                DatePicker("Dato", selection: $date, displayedComponents: .date)
                Section {
                    TextField(kind == .adjustment ? "Hvorfor? (påkrevd)" : "Notat (valgfritt)", text: $note, axis: .vertical)
                } footer: {
                    if kind == .timeOff {
                        Text("Går du bare tidlig, gir stemplingen allerede minus. Før kun avspasering for tid du ikke stempler.")
                    }
                }
            }
            .navigationTitle(kind == .timeOff ? "Avspasering" : "Juster saldo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lagre") {
                        let signed = kind == .adjustment && !positive ? -total : total
                        TimeStore.shared.addBankEntry(kind: kind, minutes: signed, date: date,
                                                      note: note.trimmingCharacters(in: .whitespaces))
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }
}

struct LogView: View {
    @Query(sort: \LogRecord.timestamp, order: .reverse) private var logs: [LogRecord]

    var body: some View {
        List(logs) { log in
            VStack(alignment: .leading, spacing: 2) {
                Text(log.title).font(.headline)
                Text(log.detail).font(.subheadline)
                Text(Fmt.dateTime(log.timestamp))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .overlay {
            if logs.isEmpty { ContentUnavailableView("Ingen endringer ennå", systemImage: "list.bullet") }
        }
        .navigationTitle("Logg")
    }
}
