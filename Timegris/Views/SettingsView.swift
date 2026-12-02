import CoreLocation
import MapKit
import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.breakfastDefault) private var breakfastDefault = false
    @AppStorage(SettingsKey.autoEnabled) private var autoEnabled = false
    @AppStorage(SettingsKey.hasWorkplace) private var hasWorkplace = false
    @AppStorage(SettingsKey.workLat) private var workLat = 0.0
    @AppStorage(SettingsKey.workLon) private var workLon = 0.0
    @AppStorage(SettingsKey.workRadius) private var workRadius = SettingsDefault.workRadius
    @AppStorage(SettingsKey.inStart) private var inStart = SettingsDefault.inStart
    @AppStorage(SettingsKey.inEnd) private var inEnd = SettingsDefault.inEnd
    @AppStorage(SettingsKey.outStart) private var outStart = SettingsDefault.outStart
    @AppStorage(SettingsKey.outEnd) private var outEnd = SettingsDefault.outEnd
    @AppStorage(SettingsKey.reminderEnabled) private var reminderEnabled = false
    @AppStorage(SettingsKey.reminderMinute) private var reminderMinute = SettingsDefault.reminderMinute
    @AppStorage(SettingsKey.noteAlertEnabled) private var noteAlertEnabled = SettingsDefault.noteAlertEnabled
    @AppStorage(SettingsKey.noteAlertMinutes) private var noteAlertMinutes = SettingsDefault.noteAlertMinutes

    @ObservedObject private var geo = GeofenceManager.shared
    @State private var locating = false
    @State private var locationFailed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        RulesView()
                    } label: {
                        Label("Regler for timeføring", systemImage: "slider.horizontal.3")
                    }
                } footer: {
                    Text("Normal arbeidsdag, når det blir pluss, lunsj og frokost.")
                }

                Section {
                    if hasWorkplace {
                        workplaceMap
                            .frame(height: 220)
                            .listRowInsets(EdgeInsets())
                        VStack(alignment: .leading) {
                            Text("Radius: \(Int(workRadius)) m")
                            Slider(value: $workRadius, in: 100...500, step: 25) { editing in
                                if !editing { restartGeofence() }
                            }
                        }
                    }
                    Button {
                        Task { await setWorkplace() }
                    } label: {
                        Label(locating ? "Henter posisjon …" : (hasWorkplace ? "Flytt til der jeg står nå" : "Bruk der jeg står nå"),
                              systemImage: "location")
                    }
                    .disabled(locating)
                } header: {
                    Text("Arbeidssted")
                } footer: {
                    if locationFailed {
                        Text("Fikk ikke posisjon. Sjekk at Timegris har tilgang til posisjon i Innstillinger.")
                    } else {
                        Text("Stå på jobb når du setter dette. Posisjonen lagres bare på telefonen.")
                    }
                }

                Section {
                    Toggle("Stemple automatisk", isOn: $autoEnabled)
                    if autoEnabled {
                        permissionRow
                        MinutePicker(title: "Inn fra", minute: $inStart)
                        MinutePicker(title: "Inn til", minute: $inEnd)
                        MinutePicker(title: "Ut fra", minute: $outStart)
                        MinutePicker(title: "Ut til", minute: $outEnd)
                    }
                } header: {
                    Text("Automatisk stempling")
                } footer: {
                    Text("Virker kun på hverdager, innenfor vinduene. Går du ut og kommer tilbake innen 10 min, fortsetter perioden som før.")
                }

                Section("Trekk") {
                    Toggle("Trekk frokost som standard", isOn: $breakfastDefault)
                }

                Section {
                    Toggle("Spør om notat ved mye pluss", isOn: $noteAlertEnabled)
                    if noteAlertEnabled {
                        Stepper(value: $noteAlertMinutes, in: 30...480, step: 15) {
                            LabeledContent("Når dagen gir over", value: Fmt.duration(noteAlertMinutes))
                        }
                    }
                } header: {
                    Text("Notat")
                } footer: {
                    Text("Etter utstempling får du et varsel. Trykk og hold på det for å skrive notatet direkte.")
                }

                Section {
                    Toggle("Påminn hvis jeg er innstemplet", isOn: $reminderEnabled)
                    if reminderEnabled {
                        MinutePicker(title: "Klokkeslett", minute: $reminderMinute)
                    }
                } header: {
                    Text("Påminnelse")
                }

                DataSection()

                Section("Om") {
                    LabeledContent("Versjon",
                                   value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")
                }
            }
            .navigationTitle("Innstillinger")
            .onChange(of: autoEnabled) { _, on in
                if on { geo.requestAlways() }
                restartGeofence()
            }
            .onChange(of: reminderEnabled) { updateReminder() }
            .onChange(of: reminderMinute) { updateReminder() }
        }
    }

    private var workplaceMap: some View {
        let center = CLLocationCoordinate2D(latitude: workLat, longitude: workLon)
        return Map(initialPosition: .region(MKCoordinateRegion(center: center,
                                                               latitudinalMeters: workRadius * 4,
                                                               longitudinalMeters: workRadius * 4))) {
            MapCircle(center: center, radius: workRadius)
                .foregroundStyle(Color.accentColor.opacity(0.25))
                .stroke(Color.accentColor, lineWidth: 2)
            Marker("Jobb", systemImage: "briefcase.fill", coordinate: center)
        }
        .id("\(workLat),\(workLon),\(workRadius)")
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var permissionRow: some View {
        if geo.authorization == .authorizedAlways {
            Label("Posisjonstilgang: Alltid", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else {
            Button {
                if geo.authorization == .notDetermined || geo.authorization == .authorizedWhenInUse {
                    geo.requestAlways()
                } else if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label("Gi posisjonstilgang «Alltid»", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        }
    }

    private func setWorkplace() async {
        locating = true
        locationFailed = false
        if let loc = await geo.currentLocation() {
            workLat = loc.coordinate.latitude
            workLon = loc.coordinate.longitude
            hasWorkplace = true
            TimeStore.shared.log("Arbeidssted satt", String(format: "%.5f, %.5f", workLat, workLon))
        } else {
            locationFailed = true
        }
        locating = false
        restartGeofence()
    }

    private func restartGeofence() {
        Task { await geo.start() }
    }

    private func updateReminder() {
        if TimeStore.shared.isStampedIn {
            Notifier.scheduleReminderIfNeeded()
        } else {
            Notifier.cancelReminder()
        }
    }
}

struct MinutePicker: View {
    let title: String
    @Binding var minute: Int

    var body: some View {
        DatePicker(title, selection: Binding(
            get: {
                Calendar.oslo.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
            },
            set: {
                let c = Calendar.oslo.dateComponents([.hour, .minute], from: $0)
                minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        ), displayedComponents: .hourAndMinute)
        .environment(\.timeZone, Calendar.oslo.timeZone)
        .environment(\.locale, Locale(identifier: "nb_NO"))
    }
}
