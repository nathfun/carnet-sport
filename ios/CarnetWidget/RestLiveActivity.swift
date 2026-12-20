import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct CarnetWidgetBundle: WidgetBundle {
    var body: some Widget { RestLiveActivity(); TodayWidget(); WeekWidget() }
}

private let flame = Color(red: 1, green: 0.30, blue: 0.18)

/// Compte à rebours qui ne plante pas si la fin est déjà passée.
private struct Countdown: View {
    let end: Date
    var body: some View {
        Text(timerInterval: Date()...max(end, Date()), countsDown: true)
            .monospacedDigit()
    }
}

struct RestLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestAttributes.self) { ctx in
            LockScreenView(s: ctx.state, session: ctx.attributes.session, restEnd: ctx.isStale ? nil : ctx.state.restEnd)
                .activityBackgroundTint(Color.black.opacity(0.82))
                .activitySystemActionForegroundColor(flame)
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label { Text(ctx.state.exercise).font(.headline).lineLimit(1) } icon: { Image(systemName: "flame.fill").foregroundStyle(flame) }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if !ctx.isStale, let e = ctx.state.restEnd { Countdown(end: e).font(.title2.bold()).foregroundStyle(flame).frame(width: 70) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        Text(ctx.state.detail).font(.subheadline).foregroundStyle(.secondary)
                        Buttons(resting: !ctx.isStale && ctx.state.restEnd != nil)
                    }
                }
            } compactLeading: {
                Image(systemName: "flame.fill").foregroundStyle(flame)
            } compactTrailing: {
                if !ctx.isStale, let e = ctx.state.restEnd { Countdown(end: e).frame(width: 44).foregroundStyle(flame) }
                else { Image(systemName: "dumbbell.fill") }
            } minimal: {
                Image(systemName: ctx.isStale || ctx.state.restEnd == nil ? "dumbbell.fill" : "timer").foregroundStyle(flame)
            }
            .keylineTint(flame)
        }
    }
}

private struct LockScreenView: View {
    let s: RestAttributes.ContentState
    let session: String
    let restEnd: Date?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.uppercased()).font(.caption2.bold()).foregroundStyle(flame)
                    Text(s.exercise).font(.headline).lineLimit(1)
                    Text(s.detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if let e = restEnd {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Repos").font(.caption2).foregroundStyle(.secondary)
                        Countdown(end: e).font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(flame)
                    }
                } else {
                    Text("À toi !").font(.title3.bold()).foregroundStyle(flame)
                }
            }
            ProgressView(value: s.progress).tint(flame)
            Buttons(resting: restEnd != nil)
        }
        .padding(14)
        .foregroundStyle(.white)
    }
}

private struct Buttons: View {
    let resting: Bool
    var body: some View {
        HStack(spacing: 8) {
            if resting {
                Button(intent: CarnetActionIntent(action: "plus15")) { Text("+15 s").frame(maxWidth: .infinity) }
                    .tint(.gray)
                Button(intent: CarnetActionIntent(action: "skipRest")) { Text("Passer").frame(maxWidth: .infinity) }
                    .tint(.gray)
            } else {
                Button(intent: CarnetActionIntent(action: "validate")) {
                    Label("Série validée", systemImage: "checkmark").frame(maxWidth: .infinity)
                }
                .tint(flame)
            }
        }
        .buttonStyle(.borderedProminent)
        .font(.subheadline.bold())
    }
}
