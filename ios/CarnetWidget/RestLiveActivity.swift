import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct CarnetWidgetBundle: WidgetBundle {
    var body: some Widget { RestLiveActivity(); TodayWidget(); WeekWidget() }
}

/// Compte à rebours qui ne plante pas si la fin est déjà passée.
private struct Countdown: View {
    let end: Date
    var body: some View {
        Text(timerInterval: Date()...max(end, Date()), countsDown: true)
            .monospacedDigit()
    }
}

/// Anneau du repos qui se vide tout seul (le système l'anime, même app fermée).
private struct RestRing: View {
    let end: Date
    let total: Double
    let palette: String?
    var size: CGFloat = 64
    var line: CGFloat = 6
    var label = true
    var body: some View {
        let start = end.addingTimeInterval(-max(1, total))
        ProgressView(timerInterval: min(start, Date())...max(end, Date().addingTimeInterval(1)), countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            if label { Countdown(end: end).font(.system(size: size * 0.27, weight: .heavy, design: .rounded)).foregroundStyle(.white) }
        }
        .progressViewStyle(.circular)
        .tint(WColor.accent(palette))
        .frame(width: size, height: size)
    }
}

private func kgText(_ s: RestAttributes.ContentState) -> String {
    let kg = (s.kg ?? "").replacingOccurrences(of: ".", with: ",")
    return [kg.isEmpty ? nil : kg + " kg", (s.reps ?? "").isEmpty ? nil : "× " + (s.reps ?? "")].compactMap { $0 }.joined(separator: " ")
}

/// Une pastille par série de l'exercice.
private struct SetDots: View {
    let s: RestAttributes.ContentState
    var body: some View {
        let n = min(s.setCount ?? 0, 10), cur = (s.setIndex ?? 1) - 1
        HStack(spacing: 4) {
            ForEach(0..<max(n, 0), id: \.self) { i in
                Capsule().fill(i < cur ? AnyShapeStyle(LinearGradient(colors: WColor.gradient(s.palette), startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(Color.white.opacity(i == cur ? 0.6 : 0.2)))
                    .frame(width: i == cur ? 18 : 10, height: 5)
            }
        }
    }
}

struct RestLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestAttributes.self) { ctx in
            LockScreenView(s: ctx.state, session: ctx.attributes.session, restEnd: ctx.isStale ? nil : ctx.state.restEnd)
                .activityBackgroundTint(Color(red: 0.05, green: 0.045, blue: 0.06).opacity(0.92))
                .activitySystemActionForegroundColor(WColor.accent(ctx.state.palette))
        } dynamicIsland: { ctx in
            let s = ctx.state, accent = WColor.accent(s.palette), resting = !ctx.isStale && s.restEnd != nil
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Série \(s.setIndex ?? 1)/\(s.setCount ?? 1)").font(.caption2.weight(.bold)).foregroundStyle(accent)
                        Text(s.exercise).font(.headline).lineLimit(1)
                    }.padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if resting, let e = s.restEnd { RestRing(end: e, total: s.restTotal, palette: s.palette, size: 52, line: 5) }
                    else { Text(kgText(s)).font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(accent).padding(.trailing, 4) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        HStack {
                            SetDots(s: s)
                            Spacer()
                            Text(resting ? "Ensuite · " + s.detail : s.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Buttons(resting: resting, palette: s.palette)
                    }
                }
            } compactLeading: {
                HStack(spacing: 3) {
                    Image(systemName: "flame.fill").foregroundStyle(LinearGradient(colors: WColor.gradient(s.palette), startPoint: .top, endPoint: .bottom))
                    Text("\(s.setIndex ?? 1)/\(s.setCount ?? 1)").font(.caption2.weight(.bold)).monospacedDigit()
                }
            } compactTrailing: {
                if resting, let e = s.restEnd { Countdown(end: e).frame(width: 44).font(.caption.weight(.bold)).foregroundStyle(accent) }
                else { Text((s.kg ?? "").isEmpty ? "À toi" : (s.kg ?? "") + " kg").font(.caption2.weight(.bold)).foregroundStyle(accent) }
            } minimal: {
                if resting, let e = s.restEnd { RestRing(end: e, total: s.restTotal, palette: s.palette, size: 22, line: 3, label: false) }
                else { Image(systemName: "flame.fill").foregroundStyle(accent) }
            }
            .keylineTint(accent)
        }
    }
}

private struct LockScreenView: View {
    let s: RestAttributes.ContentState
    let session: String
    let restEnd: Date?
    var body: some View {
        let accent = WColor.accent(s.palette)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "flame.fill").foregroundStyle(LinearGradient(colors: WColor.gradient(s.palette), startPoint: .top, endPoint: .bottom))
                Text(session).font(.caption.weight(.bold)).foregroundStyle(accent).lineLimit(1)
                Spacer()
                if let st = s.start { Text(st, style: .timer).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.trailing).frame(width: 60, alignment: .trailing) }
            }
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(restEnd != nil ? "REPOS · ENSUITE" : "SÉRIE \(s.setIndex ?? 1)/\(s.setCount ?? 1) · EXO \(s.exIndex ?? 1)/\(s.exCount ?? 1)")
                        .font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.6))
                    Text(s.exercise).font(.system(size: 20, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
                    if restEnd == nil, !kgText(s).isEmpty {
                        Text(kgText(s)).font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundStyle(accent)
                    } else {
                        Text(s.detail).font(.subheadline).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                    }
                    SetDots(s: s).padding(.top, 2)
                }
                Spacer(minLength: 0)
                if let e = restEnd { RestRing(end: e, total: s.restTotal, palette: s.palette, size: 74, line: 7) }
            }
            Buttons(resting: restEnd != nil, palette: s.palette)
        }
        .padding(16)
        .foregroundStyle(.white)
        .background {
            ZStack {
                Color(red: 0.05, green: 0.045, blue: 0.06)
                RadialGradient(colors: [WColor.glow(s.palette), .clear], center: .topTrailing, startRadius: 0, endRadius: 260)
            }
        }
    }
}

private struct Buttons: View {
    let resting: Bool
    let palette: String?
    var body: some View {
        HStack(spacing: 8) {
            if resting {
                Button(intent: CarnetActionIntent(action: "plus15")) { Text("+15 s").frame(maxWidth: .infinity, minHeight: 36) }
                    .tint(Color.white.opacity(0.18))
                Button(intent: CarnetActionIntent(action: "skipRest")) { Text("Passer le repos").frame(maxWidth: .infinity, minHeight: 36) }
                    .tint(Color.white.opacity(0.18))
            } else {
                Button(intent: CarnetActionIntent(action: "validate")) {
                    Label("Série validée", systemImage: "checkmark").frame(maxWidth: .infinity, minHeight: 36)
                }
                .tint(WColor.accent(palette))
            }
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .font(.subheadline.bold())
        .foregroundStyle(.white)
    }
}
