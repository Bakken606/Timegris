import ActivityKit
import Foundation
import TimegrisCore
import WidgetKit

/// Holder widgets, Kontrollsenteret og Live Activity i takt med dataene.
@MainActor
enum ExternalSync {
    static func refresh(store: TimeStore? = nil) {
        let store = store ?? TimeStore.shared
        let now = Date()
        let ledger = store.ledger()
        let open = store.openPeriod()
        let day = open?.day ?? Calendar.oslo.startOfDay(for: now)
        let dayContribution = ledger.result(for: day, now: now).balanceMinutes

        let snapshot = WidgetSnapshot(day: day,
                                      periods: ledger.periods(for: day),
                                      options: ledger.options(for: day),
                                      balanceExcludingDay: ledger.balance(now: now) - dayContribution,
                                      writtenAt: now,
                                      rules: ledger.rules(for: day))
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
        syncLiveActivity(snapshot: snapshot, now: now)
    }

    private static func syncLiveActivity(snapshot: WidgetSnapshot, now: Date) {
        let activities = Activity<StampActivityAttributes>.activities

        guard let since = snapshot.openSince else {
            for activity in activities {
                Task { await activity.end(nil, dismissalPolicy: .immediate) }
            }
            return
        }

        let state = StampActivityAttributes.ContentState(
            since: since,
            reach75: snapshot.reaching(snapshot.lowerNorm, at: now),
            reach8: snapshot.upperNorm > snapshot.lowerNorm ? snapshot.reaching(snapshot.upperNorm, at: now) : nil,
            balanceExcludingDay: snapshot.balanceExcludingDay,
            lowerNorm: snapshot.lowerNorm,
            upperNorm: snapshot.upperNorm)
        let content = ActivityContent(state: state, staleDate: nil)

        if activities.isEmpty {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            // Kan bare startes mens appen er i forgrunnen eller fra en intensjon.
            _ = try? Activity.request(attributes: StampActivityAttributes(), content: content)
        } else {
            for activity in activities {
                Task { await activity.update(content) }
            }
        }
    }
}
