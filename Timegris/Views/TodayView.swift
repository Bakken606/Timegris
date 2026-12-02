import SwiftData
import SwiftUI
import TimegrisCore

struct TodayView: View {
    @Query(sort: \Period.start) private var periods: [Period]
    @Query private var settings: [DaySetting]
    @Query private var bank: [BankRecord]
    @AppStorage(SettingsKey.breakfastDefault) private var breakfastDefault = false
    @State private var tapCount = 0

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                let now = context.date
                let day = Calendar.oslo.startOfDay(for: now)
                let ledger = Ledger(periods: periods, settings: settings, bank: bank,
                                    defaultBreakfast: breakfastDefault)
                let result = ledger.result(for: day, now: now)
                let open = periods.last { $0.end == nil }

                List {
                    Section {
                        VStack(spacing: 6) {
                            Text(open.map { "Innstemplet siden \(Fmt.time($0.start))" } ?? "Ikke innstemplet")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(Fmt.duration(result.workedMinutes))
                                .font(.system(size: 52, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                            Text("arbeidstid i dag")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }

                    Section {
                        Button {
                            tapCount += 1
                            if open != nil {
                                TimeStore.shared.stampOut(source: .manual)
                            } else {
                                TimeStore.shared.stampIn(source: .manual)
                            }
                        } label: {
                            Label(open != nil ? "Stemple ut" : "Stemple inn",
                                  systemImage: open != nil ? "arrow.left.to.line" : "arrow.right.to.line")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(open != nil ? .orange : .accentColor)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                        .sensoryFeedback(.success, trigger: tapCount)
                    }

                    if open != nil {
                        Section("Prognose") {
                            ReachRow(label: "7,5 t nås", date: ledger.reaching(450, day: day, now: now), now: now)
                            ReachRow(label: "8 t nås", date: ledger.reaching(480, day: day, now: now), now: now)
                        }
                    }

                    Section("Timebank") {
                        LabeledContent("Saldo") {
                            BalanceText(minutes: ledger.balance(now: now))
                        }
                        LabeledContent("Bidrag i dag") {
                            BalanceText(minutes: result.balanceMinutes)
                        }
                    }

                    DaySections(day: day, now: now, ledger: ledger,
                                periods: periods.filter { $0.day == day })
                }
            }
            .navigationTitle("I dag")
        }
    }
}

private struct ReachRow: View {
    let label: String
    let date: Date?
    let now: Date

    var body: some View {
        LabeledContent(label) {
            if let date {
                Text(date <= now ? "nådd" : "kl. \(Fmt.time(date))")
                    .monospacedDigit()
            }
        }
    }
}

struct BalanceText: View {
    let minutes: Int

    var body: some View {
        Text(Fmt.signed(minutes))
            .monospacedDigit()
            .foregroundStyle(minutes > 0 ? .green : (minutes < 0 ? .red : .secondary))
    }
}
