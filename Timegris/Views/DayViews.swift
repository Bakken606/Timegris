import SwiftData
import SwiftUI
import TimegrisCore

/// Perioder, trekk og resultat for én dag. Brukes både i «I dag» og i historikken.
struct DaySections: View {
    let day: Date
    let now: Date
    let ledger: Ledger
    let periods: [Period]

    @State private var editing: EditTarget?

    var body: some View {
        let result = ledger.result(for: day, now: now)
        let options = ledger.options(for: day)
        let lunchOverride = ledger.settingsByDay[day]?.lunchMinutes

        Section("Perioder") {
            ForEach(periods.sorted { $0.start < $1.start }) { p in
                Button { editing = .existing(p) } label: {
                    HStack {
                        Text("\(Fmt.time(p.start)) – \(p.end.map { Fmt.time($0) } ?? "pågår")")
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: icon(for: p.source))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Button("Legg til periode", systemImage: "plus") { editing = .new(day) }
        }

        Section("Trekk") {
            Picker("Lunsj", selection: Binding(
                get: { lunchOverride },
                set: { TimeStore.shared.setLunch($0, for: day) }
            )) {
                Text("Standard (\(result.presenceMinutes > Rules.standard.lunchThresholdMinutes ? "30 min" : "0, under 5 t"))")
                    .tag(Int?.none)
                ForEach(Array(stride(from: 0, through: 60, by: 5)), id: \.self) { m in
                    Text(Fmt.duration(m)).tag(Int?.some(m))
                }
            }
            Toggle("Frokost (15 min)", isOn: Binding(
                get: { options.breakfast },
                set: { TimeStore.shared.setBreakfast($0, for: day) }
            ))
        }

        Section("Resultat") {
            LabeledContent("Tilstede", value: Fmt.duration(result.presenceMinutes))
            LabeledContent("Lunsj", value: "−\(Fmt.duration(result.lunchMinutes))")
            if result.breakfastMinutes > 0 {
                LabeledContent("Frokost", value: "−\(Fmt.duration(result.breakfastMinutes))")
            }
            LabeledContent("Arbeidstid", value: Fmt.duration(result.workedMinutes))
            LabeledContent(result.isWeekend ? "Bidrag (helg)" : "Bidrag") {
                BalanceText(minutes: result.balanceMinutes)
            }
        }
        .sheet(item: $editing) { target in
            switch target {
            case .existing(let p): PeriodEditor(period: p, day: day)
            case .new(let d): PeriodEditor(period: nil, day: d)
            }
        }
    }

    private func icon(for source: StampSource) -> String {
        switch source {
        case .manual: "hand.tap"
        case .geofence: "location"
        case .shortcut: "square.2.layers.3d"
        case .widget: "widget.small"
        }
    }
}

enum EditTarget: Identifiable {
    case existing(Period)
    case new(Date)

    var id: String {
        switch self {
        case .existing(let p): p.id.uuidString
        case .new(let d): "new-\(d.timeIntervalSince1970)"
        }
    }
}

struct PeriodEditor: View {
    let period: Period?
    @Environment(\.dismiss) private var dismiss
    @State private var start: Date
    @State private var end: Date
    @State private var ongoing: Bool
    @State private var confirmDelete = false

    init(period: Period?, day: Date) {
        self.period = period
        let defaultStart = Calendar.oslo.date(bySettingHour: 7, minute: 0, second: 0, of: day) ?? day
        _start = State(initialValue: period?.start ?? defaultStart)
        _end = State(initialValue: period?.end ?? (period == nil ? defaultStart.addingTimeInterval(8.5 * 3600) : Date()))
        _ongoing = State(initialValue: period != nil && period?.end == nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Inn", selection: $start)
                if period?.end == nil && period != nil {
                    Toggle("Pågår", isOn: $ongoing)
                }
                if !ongoing {
                    DatePicker("Ut", selection: $end, in: start...)
                }
                if period != nil {
                    Section {
                        Button("Slett periode", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(period == nil ? "Ny periode" : "Endre periode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lagre") { save() }
                        .disabled(!ongoing && end < start)
                }
            }
            .confirmationDialog("Slette perioden?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Slett", role: .destructive) {
                    if let period { TimeStore.shared.delete(period) }
                    dismiss()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let newEnd: Date? = ongoing ? nil : end
        if let period {
            if period.start != start || period.end != newEnd {
                TimeStore.shared.update(period, start: start, end: newEnd)
            }
        } else {
            TimeStore.shared.addPeriod(start: start, end: newEnd)
        }
        dismiss()
    }
}

struct DayDetailView: View {
    let day: Date
    @Query(sort: \Period.start) private var periods: [Period]
    @Query private var settings: [DaySetting]
    @Query private var bank: [BankRecord]
    @AppStorage(SettingsKey.breakfastDefault) private var breakfastDefault = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let ledger = Ledger(periods: periods, settings: settings, bank: bank,
                                defaultBreakfast: breakfastDefault)
            List {
                DaySections(day: day, now: context.date, ledger: ledger,
                            periods: periods.filter { $0.day == day })
            }
        }
        .navigationTitle(Fmt.day(day))
        .navigationBarTitleDisplayMode(.inline)
    }
}
