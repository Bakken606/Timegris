import ActivityKit
import AppIntents
import SwiftUI
import TimegrisCore
import WidgetKit

struct StampLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StampActivityAttributes.self) { context in
            LockScreenView(state: context.state)
                .padding()
                .activityBackgroundTint(Color.black.opacity(0.6))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Inne", systemImage: "briefcase.fill")
                        .font(.caption)
                        .foregroundStyle(.pink)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(s.since, style: .timer)
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 80)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        ReachLabels(state: s)
                        Spacer()
                        StampOutButton()
                    }
                }
            } compactLeading: {
                Image(systemName: "briefcase.fill")
                    .foregroundStyle(.pink)
            } compactTrailing: {
                Text(s.since, style: .timer)
                    .monospacedDigit()
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "briefcase.fill")
                    .foregroundStyle(.pink)
            }
        }
    }
}

private struct LockScreenView: View {
    let state: StampActivityAttributes.ContentState

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Inne siden \(clock(state.since))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(state.since, style: .timer)
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .monospacedDigit()
                ReachLabels(state: state)
            }
            Spacer()
            StampOutButton()
        }
    }
}

private struct ReachLabels: View {
    let state: StampActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 10) {
            if let r = state.reach75 { Text("7,5 t \(clock(r))") }
            if let r = state.reach8 { Text("8 t \(clock(r))") }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

private struct StampOutButton: View {
    var body: some View {
        Button(intent: StampOutIntent()) {
            Label("Stemple ut", systemImage: "arrow.left.to.line")
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.borderedProminent)
        .tint(.orange)
    }
}

private func clock(_ d: Date) -> String {
    d.formatted(Date.FormatStyle(date: .omitted, time: .shortened)
        .locale(Locale(identifier: "nb_NO"))
        .timeZone(Calendar.oslo.timeZone))
}
