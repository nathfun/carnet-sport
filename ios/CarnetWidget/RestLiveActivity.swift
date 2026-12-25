import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct CarnetWidgetBundle: WidgetBundle {
    var body: some Widget { 
        RestLiveActivity()
        TodayWidget()
        WeekWidget()
        if #available(iOS 18.0, *) { StartControl(); ValidateControl() }
    }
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

/// La barre de la séance, la même que dans l'app : une plaque par exercice, qui se remplit série après série.
private struct MiniBar: View {
    let s: RestAttributes.ContentState
    var body: some View {
        let n = min(max(s.exCount ?? 0, 0), 12), cur = (s.exIndex ?? 1) - 1
        let part = Double((s.setIndex ?? 1) - 1) / Double(max(s.setCount ?? 1, 1))
        HStack(spacing: 3) {
            ForEach(0..<n, id: \.self) { i in plate(i, fill: i < cur ? 1 : i == cur ? part : 0, now: i == cur, n: n) }
        }
        .frame(height: 16)
        .background { Capsule().fill(Color.white.opacity(0.35)).frame(height: 2).padding(.horizontal, -5) }.padding(.horizontal, 5)
        .accessibilityElement(children: .ignore).accessibilityLabel("Exercice \(cur + 1) sur \(n)")
    }
    private func plate(_ i: Int, fill: Double, now: Bool, n: Int) -> some View {
        let h: CGFloat = 16 - 7 * CGFloat(i) / CGFloat(max(n - 1, 3))
        return ZStack(alignment: .bottom) {
            Color(white: 0.17)
            LinearGradient(colors: WColor.gradient(s.palette), startPoint: .top, endPoint: .bottom).frame(height: h * min(max(fill, 0), 1))
        }
        .frame(width: 7, height: h).clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 2, style: .continuous).strokeBorder(Color.white.opacity(now ? 0.9 : 0.3), lineWidth: now ? 1.2 : 0.7))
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
                    }.padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if resting, let e = s.restEnd { RestRing(end: e, total: s.restTotal, palette: s.palette, size: 52, line: 5) }
                    else { Text(kgText(s)).font(.system(size: 20, weight: .heavy, design: .rounded)).contentTransition(.numericText()).foregroundStyle(accent).padding(.trailing, 6) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        HStack {
                            MiniBar(s: s)
                            Spacer()
                            Text(resting ? "Ensuite : " + s.detail : s.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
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

/// Écran verrouillé : Apple limite la hauteur (environ 160 points), d'où une mise en page serrée.
private struct LockScreenView: View {
    let s: RestAttributes.ContentState
    let session: String
    let restEnd: Date?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill").font(.caption2).foregroundStyle(LinearGradient(colors: WColor.gradient(s.palette), startPoint: .top, endPoint: .bottom))
                        Text(restEnd != nil ? "\(session), repos" : "\(session), série \(s.setIndex ?? 1) sur \(s.setCount ?? 1)")
                            .font(.caption.weight(.semibold)).foregroundStyle(WColor.gradient(s.palette)[0]).lineLimit(1)
                    }
                    Text(s.exercise).font(.system(size: 17, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
                    if restEnd == nil, !kgText(s).isEmpty {
                        Text(kgText(s)).font(.system(size: 25, weight: .heavy, design: .rounded)).contentTransition(.numericText()).foregroundStyle(.white).lineLimit(1)
                    } else {
                        Text("Ensuite : " + s.detail).font(.caption).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                    }
                    HStack(spacing: 8) {
                        MiniBar(s: s)
                        if let st = s.start { Text(st, style: .timer).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(.white.opacity(0.6)).frame(width: 52, alignment: .leading) }
                    }
                }
                Spacer(minLength: 0)
                if let e = restEnd { RestRing(end: e, total: s.restTotal, palette: s.palette, size: 62, line: 6) }
            }
            Buttons(resting: restEnd != nil, palette: s.palette)
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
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
                Button(intent: CarnetActionIntent(action: "plus15")) { Text("+15 s").frame(maxWidth: .infinity, minHeight: 28) }
                    .tint(Color.white.opacity(0.18))
                Button(intent: CarnetActionIntent(action: "skipRest")) { Text("Passer le repos").frame(maxWidth: .infinity, minHeight: 28) }
                    .tint(Color.white.opacity(0.18))
            } else {
                Button(intent: CarnetActionIntent(action: "validate")) {
                    Label("Série validée", systemImage: "checkmark").frame(maxWidth: .infinity, minHeight: 28)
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
