import AppIntents
import SwiftUI
import TimegrisCore
import WidgetKit

@main
struct TimegrisWidgetsBundle: WidgetBundle {
    var body: some Widget {
        BalanceWidget()
        StatusWidget()
        StampControl()
        StampLiveActivity()
    }
}

// MARK: - Tidslinje

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        let s = context.isPreview ? .placeholder : (WidgetSnapshot.load() ?? .placeholder)
        completion(SnapshotEntry(date: .now, snapshot: s))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let now = Date()
        guard let s = WidgetSnapshot.load() else {
            completion(Timeline(entries: [SnapshotEntry(date: now, snapshot: .placeholder)], policy: .never))
            return
        }
        let nextMidnight = Calendar.oslo.date(byAdding: .day, value: 1, to: Calendar.oslo.startOfDay(for: now)) ?? now
        if s.isStampedIn {
            // Oppdater hvert 5. minutt de neste 3 timene; appen ber om ny tidslinje ved endringer.
            let entries = (0..<36).map { i in
                SnapshotEntry(date: now.addingTimeInterval(Double(i) * 300), snapshot: s)
            }
            completion(Timeline(entries: entries, policy: .atEnd))
        } else {
            completion(Timeline(entries: [SnapshotEntry(date: now, snapshot: s),
                                          SnapshotEntry(date: nextMidnight, snapshot: s)],
                                policy: .after(nextMidnight)))
        }
    }
}

// MARK: - Saldo (hjemskjerm + låseskjerm)

struct BalanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Balance", provider: SnapshotProvider()) { entry in
            BalanceWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Timebank")
        .description("Saldo og dagens arbeidstid, med knapp for å stemple.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryInline, .accessoryRectangular])
    }
}

struct BalanceWidgetView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    private var balance: Int { entry.snapshot.balance(at: entry.date) }
    private var worked: Int { entry.snapshot.workedToday(at: entry.date) }
    private var stampedIn: Bool { entry.snapshot.isStampedIn }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label("Timebank \(MinutesFormat.signed(balance))", systemImage: "banknote")
        case .accessoryCircular:
            VStack(spacing: 0) {
                Image(systemName: "banknote")
                    .font(.caption2)
                Text(short(balance))
                    .font(.system(.headline, design: .rounded))
                    .minimumScaleFactor(0.6)
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("Timebank")
                    .font(.caption)
                    .widgetAccentable()
                Text(MinutesFormat.signed(balance))
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                Text("I dag: \(MinutesFormat.unsigned(worked))")
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 4) {
                Text("Timebank")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(MinutesFormat.signed(balance))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(balance >= 0 ? Color.primary : Color.red)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("I dag \(MinutesFormat.unsigned(worked))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Button(intent: ToggleStampIntent()) {
                    Label(stampedIn ? "Stemple ut" : "Stemple inn",
                          systemImage: stampedIn ? "arrow.left.to.line" : "arrow.right.to.line")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(stampedIn ? .orange : .pink)
            }
        }
    }

    /// Kort format for den runde widgeten: «+6:35».
    private func short(_ m: Int) -> String {
        let sign = m > 0 ? "+" : (m < 0 ? "−" : "")
        return "\(sign)\(abs(m) / 60):" + String(format: "%02d", abs(m) % 60)
    }
}

// MARK: - Status (låseskjerm)

struct StatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Status", provider: SnapshotProvider()) { entry in
            StatusWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Inne eller ute")
        .description("Viser om du er stemplet inn, og siden når.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct StatusWidgetView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let since = entry.snapshot.openSince
        switch family {
        case .accessoryInline:
            if let since {
                Label("Inne siden \(time(since))", systemImage: "briefcase.fill")
            } else {
                Label("Ute", systemImage: "house.fill")
            }
        case .accessoryCircular:
            VStack(spacing: 0) {
                Image(systemName: since == nil ? "house.fill" : "briefcase.fill")
                Text(since == nil ? "Ute" : time(since!))
                    .font(.caption2)
            }
        default:
            VStack(alignment: .leading, spacing: 1) {
                if let since {
                    Text("Inne siden \(time(since))")
                        .font(.caption)
                        .widgetAccentable()
                    Text(MinutesFormat.unsigned(entry.snapshot.workedToday(at: entry.date)))
                        .font(.system(.title3, design: .rounded).weight(.semibold))
                    if let r = entry.snapshot.reaching(450, at: entry.date), r > entry.date {
                        Text("7,5 t kl. \(time(r))")
                            .font(.caption)
                    } else {
                        Text("7,5 t nådd")
                            .font(.caption)
                    }
                } else {
                    Text("Ikke innstemplet")
                        .font(.caption)
                        .widgetAccentable()
                    Text("I dag: \(MinutesFormat.unsigned(entry.snapshot.workedToday(at: entry.date)))")
                        .font(.headline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func time(_ d: Date) -> String {
        d.formatted(Date.FormatStyle(date: .omitted, time: .shortened)
            .locale(Locale(identifier: "nb_NO"))
            .timeZone(Calendar.oslo.timeZone))
    }
}

// MARK: - Kontrollsenteret

struct StampControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.bakken606.timegris.stamp", provider: StampControlProvider()) { isIn in
            ControlWidgetToggle("Stempling", isOn: isIn, action: SetStampIntent()) { on in
                Label(on ? "Inne" : "Ute", systemImage: on ? "briefcase.fill" : "house.fill")
            }
            .tint(.pink)
        }
        .displayName("Stemple inn/ut")
        .description("Stempler inn eller ut i Timegris.")
    }
}

struct StampControlProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        WidgetSnapshot.load()?.isStampedIn ?? false
    }
}
