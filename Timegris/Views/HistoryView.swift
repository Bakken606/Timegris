import SwiftData
import SwiftUI
import TimegrisCore

struct HistoryView: View {
    @Query(sort: \Period.start) private var periods: [Period]
    @Query private var settings: [DaySetting]
    @Query private var bank: [BankRecord]
    @Query private var ruleRecords: [RuleRecord]
    @AppStorage(SettingsKey.breakfastDefault) private var breakfastDefault = false
    @State private var adding = false

    private let cal = Calendar.oslo

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let now = context.date
                let ledger = Ledger(periods: periods, settings: settings, bank: bank,
                                    rules: ruleRecords, defaultBreakfast: breakfastDefault)
                let weeks = Dictionary(grouping: ledger.stampedDays) { weekStart($0) }

                List {
                    if weeks.isEmpty {
                        ContentUnavailableView("Ingen stemplinger ennå", systemImage: "clock",
                                               description: Text("Dager du har stemplet vises her."))
                    }
                    ForEach(weeks.keys.sorted(by: >), id: \.self) { week in
                        let days = (weeks[week] ?? []).sorted(by: >)
                        let total = days.reduce(0) { $0 + ledger.result(for: $1, now: now).balanceMinutes }
                        Section {
                            ForEach(days, id: \.self) { day in
                                let r = ledger.result(for: day, now: now)
                                NavigationLink(value: day) {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            HStack(spacing: 4) {
                                                Text(Fmt.shortDay(day))
                                                if ledger.note(for: day) != nil {
                                                    Image(systemName: "note.text")
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                }
                                            }
                                            Text(Fmt.duration(r.workedMinutes))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        BalanceText(minutes: r.balanceMinutes)
                                    }
                                }
                            }
                        } header: {
                            HStack {
                                Text("Uke \(cal.component(.weekOfYear, from: week))")
                                Spacer()
                                BalanceText(minutes: total)
                            }
                        }
                    }
                }
                .navigationDestination(for: Date.self) { DayDetailView(day: $0) }
            }
            .navigationTitle("Historikk")
            .toolbar {
                Button("Legg til periode", systemImage: "plus") { adding = true }
            }
            .sheet(isPresented: $adding) {
                PeriodEditor(period: nil, day: cal.startOfDay(for: Date()))
            }
        }
    }

    private func weekStart(_ day: Date) -> Date {
        cal.dateInterval(of: .weekOfYear, for: day)?.start ?? day
    }
}
