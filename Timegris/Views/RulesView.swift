import SwiftUI
import TimegrisCore

/// Enkel justering av reglene. Endringer gjelder fra og med i dag.
struct RulesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Rules
    @State private var original: Rules

    init() {
        let r = TimeStore.shared.rules
        _draft = State(initialValue: r)
        _original = State(initialValue: r)
    }

    var body: some View {
        Form {
            Section {
                MinuteStepper(title: "Normal arbeidsdag", value: $draft.lowerNormMinutes, range: 60...720, step: 15)
                MinuteStepper(title: "Pluss først etter", value: $draft.upperNormMinutes,
                              range: draft.lowerNormMinutes...780, step: 15)
            } header: {
                Text("Arbeidsdag")
            } footer: {
                Text(zoneText)
            }

            Section {
                MinuteStepper(title: "Lengde", value: $draft.defaultLunchMinutes, range: 0...90, step: 5)
                MinuteStepper(title: "Trekkes når du er på jobb over", value: $draft.lunchThresholdMinutes,
                              range: 0...720, step: 30)
            } header: {
                Text("Lunsj")
            } footer: {
                Text("Kortere dager får ikke lunsjtrekk. Du kan alltid endre lunsjen for én bestemt dag.")
            }

            Section {
                MinuteStepper(title: "Lengde", value: $draft.breakfastMinutes, range: 0...60, step: 5)
            } header: {
                Text("Frokost")
            } footer: {
                Text("Trekkes bare de dagene frokost er slått på.")
            }

            Section {
                MinuteStepper(title: "Korte turer ut", value: $draft.mergeGapMinutes, range: 0...60, step: 5)
            } header: {
                Text("Automatisk stempling")
            } footer: {
                Text("Er du borte kortere enn dette, regnes det som om du aldri gikk.")
            }

            Section {
                ForEach(examples, id: \.label) { ex in
                    LabeledContent {
                        BalanceText(minutes: ex.result.balanceMinutes)
                    } label: {
                        Text(ex.label).monospacedDigit()
                        Text("Arbeidstid \(Fmt.duration(ex.result.workedMinutes))")
                    }
                }
            } header: {
                Text("Slik blir det")
            }

            Section {
                Button("Tilbakestill til standard") { draft = .standard }
                    .disabled(draft == .standard)
            } footer: {
                Text("Endringer gjelder fra og med i dag. Tidligere dager regnes med reglene som gjaldt da, så saldoen din endrer seg ikke bakover i tid.")
            }
        }
        .navigationTitle("Regler")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Lagre") {
                    TimeStore.shared.saveRules(draft)
                    original = draft
                    dismiss()
                }
                .disabled(draft == original)
            }
        }
        .onChange(of: draft.lowerNormMinutes) { _, new in
            if draft.upperNormMinutes < new { draft.upperNormMinutes = new }
        }
    }

    private var zoneText: String {
        let low = Fmt.hoursShort(draft.lowerNormMinutes)
        let high = Fmt.hoursShort(draft.upperNormMinutes)
        if draft.upperNormMinutes == draft.lowerNormMinutes {
            return "Under \(low) arbeidstid blir minus, over blir pluss."
        }
        return "Under \(low) arbeidstid blir minus, over \(high) blir pluss. Mellom \(low) og \(high) blir det 0."
    }

    private struct Example {
        let label: String
        let result: DayResult
    }

    private var examples: [Example] {
        let cal = Calendar.oslo
        // En vilkårlig hverdag (onsdag).
        let day = cal.date(from: DateComponents(year: 2026, month: 12, day: 2)) ?? Date()
        let calc = DayCalculator(rules: draft)
        return [(7, 0, 14, 30), (7, 0, 15, 30), (7, 0, 16, 30)].map { h1, m1, h2, m2 in
            let start = cal.date(bySettingHour: h1, minute: m1, second: 0, of: day)!
            let end = cal.date(bySettingHour: h2, minute: m2, second: 0, of: day)!
            return Example(label: "\(Fmt.time(start))–\(Fmt.time(end))",
                           result: calc.calculate(periods: [WorkPeriod(start: start, end: end)], day: day, now: end))
        }
    }
}

struct MinuteStepper: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int

    var body: some View {
        Stepper(value: $value, in: range, step: step) {
            LabeledContent(title, value: value == 0 ? "Av" : Fmt.duration(value))
        }
    }
}
