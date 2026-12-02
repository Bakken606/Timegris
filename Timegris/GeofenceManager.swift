import CoreLocation
import Foundation
import TimegrisCore

/// Overvåker arbeidsstedet med CLMonitor. iOS vekker appen ved inn/ut, også når den er lukket.
@MainActor
final class GeofenceManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = GeofenceManager()

    private let manager = CLLocationManager()
    private var monitor: CLMonitor?
    private var session: CLServiceSession?
    private var eventTask: Task<Void, Never>?
    private let conditionID = "work"
    private let mergeGapMinutes = Rules.standard.mergeGapMinutes

    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined

    override private init() {
        super.init()
        manager.delegate = self
        authorization = manager.authorizationStatus
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.authorization = status }
    }

    func requestAlways() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.requestAlwaysAuthorization()
    }

    /// Starter eller oppdaterer overvåkingen ut fra innstillingene. Kalles ved oppstart og når innstillinger endres.
    func start() async {
        let s = AppSettings.current
        if monitor == nil {
            monitor = await CLMonitor("timegris")
        }
        guard let monitor else { return }

        // Må lytte på hendelser ved hver oppstart for å få med det som vekket appen.
        if eventTask == nil {
            eventTask = Task { [weak self] in
                do {
                    for try await event in await monitor.events {
                        self?.handle(event)
                    }
                } catch {}
            }
        }

        guard s.autoEnabled, s.hasWorkplace else {
            await monitor.remove(conditionID)
            session?.invalidate()
            session = nil
            return
        }

        if session == nil {
            session = CLServiceSession(authorization: .always)
        }
        let condition = CLMonitor.CircularGeographicCondition(
            center: CLLocationCoordinate2D(latitude: s.workLat, longitude: s.workLon),
            radius: s.workRadius)
        await monitor.add(condition, identifier: conditionID, assuming: .unsatisfied)
    }

    private func handle(_ event: CLMonitor.Event) {
        guard event.identifier == conditionID else { return }
        let s = AppSettings.current
        guard s.autoEnabled else { return }
        let store = TimeStore.shared
        let now = event.date

        switch event.state {
        case .satisfied:
            // Kom tilbake innen marginen → fortsett perioden og avbryt ut-varselet.
            let reopen = store.canReopen(at: now)
            guard reopen || s.inWindow.contains(now) else { return }
            switch store.stampIn(source: .geofence, at: now) {
            case .new(let p): Notifier.notifyAutoIn(p)
            case .reopened: Notifier.cancelPendingOut()
            case .alreadyIn: break
            }
        case .unsatisfied:
            guard s.outWindow.contains(now) else { return }
            if let p = store.stampOut(source: .geofence, at: now) {
                Notifier.notifyAutoOut(p, delayMinutes: mergeGapMinutes)
            }
        default:
            break
        }
    }

    /// Henter nåværende posisjon én gang (for å sette arbeidssted).
    func currentLocation() async -> CLLocation? {
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if let loc = update.location, loc.horizontalAccuracy < 100 { return loc }
                if update.authorizationDenied { return nil }
            }
        } catch {}
        return nil
    }
}
