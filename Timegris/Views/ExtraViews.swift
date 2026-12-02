import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Vises når en periode fra en tidligere dag fortsatt er åpen.
struct ForgotStampOutSheet: View {
    let period: Period
    @Environment(\.dismiss) private var dismiss
    @State private var end: Date

    init(period: Period) {
        self.period = period
        // Forslag: tid som gir akkurat «pluss etter»-grensen (bidrag 0), men senest 23:59 samme dag.
        let r = TimeStore.shared.rules
        let suggestion = period.start.addingTimeInterval(Double(r.upperNormMinutes + r.defaultLunchMinutes) * 60)
        let endOfDay = Calendar.oslo.date(bySettingHour: 23, minute: 59, second: 0, of: period.start) ?? suggestion
        _end = State(initialValue: min(suggestion, endOfDay))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Du stemplet inn \(Fmt.day(period.start).lowercased()) kl. \(Fmt.time(period.start)), men ble aldri stemplet ut.")
                }
                Section {
                    DatePicker("Gikk hjem", selection: $end, in: period.start...)
                } footer: {
                    Text("Forslaget gir \(Fmt.hoursShort(TimeStore.shared.rules.upperNormMinutes)) arbeidstid (bidrag 0). Endringen logges.")
                }
            }
            .navigationTitle("Glemt å stemple ut?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lagre") {
                        TimeStore.shared.closeForgotten(period, end: end)
                        dismiss()
                    }
                }
            }
        }
        .interactiveDismissDisabled()
    }
}

/// Seksjon i Innstillinger for eksport, import og feilsøking.
struct DataSection: View {
    @State private var exportFile: ExportFile?
    @State private var exportType: UTType = .json
    @State private var exportName = ""
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var pendingImport: Data?
    @State private var message: String?

    var body: some View {
        Section {
            Button("Lagre sikkerhetskopi", systemImage: "externaldrive") {
                do {
                    export(try TimeStore.shared.makeBackup(), type: .json, name: "Timegris-backup-\(stamp())")
                } catch {
                    message = "Kunne ikke lage sikkerhetskopi: \(error.localizedDescription)"
                }
            }
            Button("Eksporter til regneark (CSV)", systemImage: "tablecells") {
                export(TimeStore.shared.makeCSV(), type: .commaSeparatedText, name: "Timegris-\(stamp())")
            }
            Button("Gjenopprett fra sikkerhetskopi", systemImage: "arrow.counterclockwise") {
                showImporter = true
            }
            NavigationLink {
                GeofenceLogView()
            } label: {
                Label("Logg for automatisk stempling", systemImage: "location.magnifyingglass")
            }
        } header: {
            Text("Data")
        } footer: {
            Text("Sikkerhetskopien inneholder alle stemplinger, bankposter, logg og innstillinger. Lagre den i Filer, f.eks. i iCloud Drive.")
        }
        .fileExporter(isPresented: $showExporter, document: exportFile, contentType: exportType,
                      defaultFilename: exportName) { result in
            if case .failure(let error) = result { message = error.localizedDescription }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do { pendingImport = try Data(contentsOf: url) } catch { message = error.localizedDescription }
            case .failure(let error):
                message = error.localizedDescription
            }
        }
        .confirmationDialog("Erstatte alle data?", isPresented: Binding(
            get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }
        ), titleVisibility: .visible) {
            Button("Erstatt med sikkerhetskopien", role: .destructive) {
                guard let data = pendingImport else { return }
                do {
                    let b = try TimeStore.shared.restore(from: data)
                    message = "Gjenopprettet \(b.periods.count) perioder og \(b.bank.count) bankposter."
                } catch {
                    message = "Kunne ikke gjenopprette: \(error.localizedDescription)"
                }
                pendingImport = nil
            }
        } message: {
            Text("Alt som ligger i appen nå blir erstattet. Lag gjerne en sikkerhetskopi først.")
        }
        .alert("Timegris", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private func export(_ data: Data, type: UTType, name: String) {
        exportFile = ExportFile(data: data)
        exportType = type
        exportName = name
        showExporter = true
    }

    private func stamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }
}

struct GeofenceLogView: View {
    @Query(sort: \GeofenceEvent.eventDate, order: .reverse) private var events: [GeofenceEvent]

    var body: some View {
        List(events) { e in
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: e.didStamp ? "checkmark.circle.fill" : "minus.circle")
                    .foregroundStyle(e.didStamp ? .green : .secondary)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(e.kind).font(.headline)
                        Spacer()
                        Text(Fmt.dateTime(e.eventDate))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(e.outcome).font(.subheadline)
                }
            }
        }
        .overlay {
            if events.isEmpty {
                ContentUnavailableView("Ingen hendelser ennå", systemImage: "location",
                                       description: Text("Her vises hver gang iOS melder at du kom til eller forlot jobben, og hva appen gjorde."))
            }
        }
        .navigationTitle("Automatisk stempling")
        .navigationBarTitleDisplayMode(.inline)
    }
}
