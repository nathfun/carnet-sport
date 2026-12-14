import SwiftUI

private let flame = Color(red: 1, green: 0.30, blue: 0.18)

struct ContentView: View {
    @ObservedObject private var model = WatchModel.shared
    @ObservedObject private var keeper = WorkoutKeeper.shared

    var body: some View {
        if model.state.active {
            WorkoutView(s: model.state, bpm: keeper.heartRate, send: model.send)
        } else {
            VStack(spacing: 10) {
                Image(systemName: "flame.fill").font(.system(size: 40)).foregroundStyle(flame)
                Text("Carnet").font(.headline)
                Text("Lance ta séance sur l'iPhone : le chrono s'affichera ici.")
                    .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}

private struct WorkoutView: View {
    let s: WorkoutState
    let bpm: Double
    let send: (String) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.exercise ?? "Séance").font(.headline).foregroundStyle(flame).lineLimit(2)
                        Text(s.detail).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    if bpm > 0 {
                        Label("\(Int(bpm))", systemImage: "heart.fill").font(.caption2.bold()).foregroundStyle(.red).labelStyle(.titleAndIcon)
                    }
                }

                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    if let end = s.restEndDate, end > ctx.date {
                        let total = max(1, s.restTotal ?? 1), left = end.timeIntervalSince(ctx.date)
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().stroke(Color.gray.opacity(0.3), lineWidth: 6)
                                Circle().trim(from: 0, to: left / total)
                                    .stroke(flame, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                    .animation(.linear(duration: 1), value: left)
                                VStack(spacing: 0) {
                                    Text("Repos").font(.caption2).foregroundStyle(.secondary)
                                    Text(timerInterval: ctx.date...end, countsDown: true)
                                        .font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                                }
                            }
                            .frame(height: 96)
                            HStack(spacing: 6) {
                                Button("+15 s") { send("plus15") }
                                Button("Passer") { send("skipRest") }
                            }
                            .font(.footnote.bold())
                        }
                    } else {
                        Text(s.exDone == true ? "Exercice fini 💪" : "À toi !")
                            .font(.title3.bold()).padding(.vertical, 10)
                    }
                }

                Button { send("validate") } label: {
                    Label("Série validée", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity)
                }
                .tint(flame)
                .buttonStyle(.borderedProminent)

                if let n = s.next, !n.isEmpty {
                    Text("Ensuite : \(n)").font(.caption2).foregroundStyle(.secondary)
                }
                if let d = s.done, let t = s.total, t > 0 {
                    ProgressView(value: Double(d), total: Double(t)).tint(flame)
                    Text("\(d)/\(t) séries").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 2)
        }
    }
}
