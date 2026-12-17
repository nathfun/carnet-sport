import SwiftUI

private let flame = Color(red: 1, green: 0.30, blue: 0.18)

struct ContentView: View {
    @ObservedObject private var model = WatchModel.shared
    @ObservedObject private var keeper = WorkoutKeeper.shared

    func indoor(_ id:String,_ name:String) {
        let row=WristSet(kg:"",r:"1",t:"",ok:false)
        let ex=WristExercise(id:id,n:name,reps:"1",rest:0,sets:[row],skipped:false)
        model.begin(WristPlan(sid:id,name:name,ex:[ex],exRest:0))
    }

    var body: some View {
        if model.state.active {
            if model.state.indoor {
                IndoorView(state:model.state,bpm:keeper.heartRate)
            } else {
            WorkoutView(s: model.state, bpm: keeper.heartRate, send: { model.send($0) })
            }
        } else {
            List {
                Text("Carnet").font(.headline).foregroundStyle(flame)
                if model.waiting { Text("En attente de synchro").font(.footnote) }
                if let plans = model.state.plans, !plans.isEmpty {
                    ForEach(plans, id: \.sid) { plan in
                        Button { model.begin(plan) } label: {
                            VStack(alignment: .leading) {
                                Text(plan.name).bold()
                                Text("\(plan.ex.count) exercices").font(.caption2)
                            }
                        }
                    }
                    Section("Cardio en salle") {
                        Button("Tapis de course") { indoor("indoor-run","Tapis de course") }
                        Button("Vélo en salle") { indoor("indoor-bike","Vélo en salle") }
                    }
                } else { Text("Ouvre Carnet sur l’iPhone pour importer tes séances.") }
            }
        }
    }
}

private struct WorkoutView: View {
    let s: WorkoutState
    @State private var editing = false
    @State private var ending = false
    @State private var load = 0.0
    @State private var count = 10.0
    @State private var counting = false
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

                if s.exDone != true && (s.setCount ?? 0) > 0 {
                Button("Modifier kg / reps") {
                    load = Double((s.kg ?? "").replacingOccurrences(of: ",", with: ".")) ?? 0
                    count = Double(s.reps ?? "") ?? 10; counting=false
                    editing = true
                }
                .sheet(isPresented: $editing) {
                    ScrollView {
                        if counting {
                            Text("\(Int(count)) reps").font(.title2).focusable()
                                .digitalCrownRotation($count,from:1,through:999,by:1,sensitivity:.low)
                        } else {
                            Text("\(load,specifier:"%.2f") kg").font(.title2).focusable()
                                .digitalCrownRotation($load,from:0,through:1500,by:0.25,sensitivity:.medium)
                        }
                        Button(counting ? "Changer la charge" : "Changer les reps") { counting.toggle() }
                        Button("Valider la série") {
                            editing = false
                            WatchModel.shared.send("validate", kg: String(load), reps: String(Int(count)))
                        }.tint(flame)
                    }
                }
                .onChange(of: [s.exIndex, s.setIndex]) { editing = false }
                Button { send("validate") } label: {
                    Label("Série validée", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity)
                }
                .tint(flame)
                .buttonStyle(.borderedProminent)

                }
                HStack {
                    Button("Préc.") { send("previous") }.disabled((s.exIndex ?? 0) <= 1)
                    Button("Suiv.") { send("next") }.disabled((s.exIndex ?? 0) >= (s.exCount ?? 0))
                }
                Button("Terminer") { ending = true }
                    .disabled((s.done ?? 0) == 0)
                    .confirmationDialog("Terminer la séance ?", isPresented: $ending) {
                        Button("Enregistrer") { send("finish") }
                    }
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

private struct IndoorView:View {
    let state:WorkoutState
    let bpm:Double
    @State private var distance=0.0
    @State private var confirm=false
    var body:some View {
        ScrollView {
            Text(state.session ?? "Cardio").font(.headline).foregroundStyle(flame)
            if let t=state.start {
                Text(Date(timeIntervalSince1970:t/1000),style:.timer).font(.title).monospacedDigit()
            }
            if bpm>0 { Label("\(Int(bpm)) bpm",systemImage:"heart.fill").foregroundStyle(.red) }
            Text("\(distance,specifier:"%.1f") km").font(.title3).focusable()
                .digitalCrownRotation($distance,from:0,through:300,by:0.1,sensitivity:.medium)
            Text("Distance à la couronne").font(.caption2)
            Button("Terminer"){confirm=true}.tint(flame)
                .confirmationDialog("Terminer ?",isPresented:$confirm) {
                    Button("Enregistrer"){WatchModel.shared.send("finish",kg:String((distance*10).rounded()/10))}
                }
        }
    }
}
