import SwiftUI

private let flame = Color(red: 1, green: 0.445, blue: 0.216)
private let surface = Color.white.opacity(0.095)

private struct PrimaryAction: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline,design:.rounded).weight(.semibold))
            .lineLimit(1).minimumScaleFactor(0.78)
            .frame(maxWidth:.infinity,minHeight:44)
            .foregroundStyle(.black)
            .background(flame.opacity(configuration.isPressed ? 0.72 : 1),in:Capsule())
    }
}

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
                Label("Carnet",systemImage:"flame.fill")
                    .font(.system(.title3,design:.rounded).bold()).foregroundStyle(flame)
                    .listRowBackground(Color.clear)
                if model.waiting { Label("En attente de synchro",systemImage:"arrow.triangle.2.circlepath").font(.footnote) }
                if let plans = model.state.plans, !plans.isEmpty {
                    Section("Mes modèles") {
                        ForEach(plans, id: \.sid) { plan in
                            Button { model.begin(plan) } label: {
                                VStack(alignment:.leading,spacing:4) {
                                    HStack {
                                        Text(plan.name).font(.system(.headline,design:.rounded))
                                            .fixedSize(horizontal:false,vertical:true)
                                        Spacer(minLength:4)
                                        Image(systemName:"play.fill").font(.caption).foregroundStyle(flame)
                                    }
                                    Text("\(plan.ex.count) exercices · \(plan.ex.flatMap(\.sets).count) séries")
                                        .font(.caption2).foregroundStyle(.secondary)
                                        .fixedSize(horizontal:false,vertical:true)
                                }.padding(.vertical,5)
                            }
                            .accessibilityHint("Lancer cette séance")
                            .listRowBackground(RoundedRectangle(cornerRadius:18).fill(surface))
                        }
                    }
                    Section("Cardio en salle") {
                        Button { indoor("indoor-run","Tapis de course") } label: { Label("Tapis de course",systemImage:"figure.run") }
                        Button { indoor("indoor-bike","Vélo en salle") } label: { Label("Vélo en salle",systemImage:"figure.indoor.cycle") }
                    }
                } else { Text("Ouvre Carnet sur l’iPhone pour importer tes séances.") }
            }
        }
    }
}

private struct WorkoutView: View {
    let s: WorkoutState
    let bpm: Double
    let send: (String) -> Void
    @State private var editing=false
    @State private var options=false
    @State private var optionEdit=false
    @State private var ending=false
    @State private var discard=false

    private var complete:Bool { s.exDone == true || (s.setCount ?? 0)==0 }
    private var repText:String {
        let kg=s.kg?.replacingOccurrences(of:".",with:",") ?? ""
        return (kg.isEmpty ? "" : kg+" kg × ")+(s.reps ?? "—")+(kg.isEmpty ? " rép." : "")
    }
    private var identity:String { "\(s.workoutID ?? "")-\(s.exIndex ?? 0)-\(s.setIndex ?? 0)-\(s.done ?? 0)" }

    var body: some View {
        GeometryReader { bounds in
            let wide=bounds.size.width>=182
            ViewThatFits(in:.vertical) {
                main(wide:wide).fixedSize(horizontal:false,vertical:true)
                main(wide:false).fixedSize(horizontal:false,vertical:true)
                ScrollView { main(wide:wide) }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.center)
        }
        .sheet(isPresented:$editing) { CrownEditor(s:s) }
        .onChange(of:identity) { editing=false; optionEdit=false }
        .sheet(isPresented:$options) {
            ScrollView {
                VStack(spacing:9) {
                    Text(s.session ?? "Séance").font(.headline)
                    if let start=s.start { Text(Date(timeIntervalSince1970:start/1000),style:.timer).font(.title3).monospacedDigit() }
                    Text(s.exercise ?? "").font(.subheadline.bold()).multilineTextAlignment(.center)
                    Text(s.detail).font(.caption).foregroundStyle(.secondary)
                    if !complete {
                        Button("Modifier kg / reps") {optionEdit=true}.sheet(isPresented:$optionEdit){CrownEditor(s:s)}
                        Button("Valider la série"){options=false;send("validate")}.buttonStyle(PrimaryAction())
                    }
                    HStack {
                        Button {options=false;send("previous")} label:{Image(systemName:"chevron.left")}
                            .disabled((s.exIndex ?? 1)<=1).accessibilityLabel("Exercice précédent")
                        Text("\(s.exIndex ?? 1)/\(s.exCount ?? 1)").font(.caption).fixedSize()
                        Button {options=false;send("next")} label:{Image(systemName:"chevron.right")}
                            .disabled((s.exIndex ?? 1)>=(s.exCount ?? 1)).accessibilityLabel("Exercice suivant")
                    }
                    if let n=s.next,!n.isEmpty {Text("Ensuite · "+n).font(.footnote).foregroundStyle(.secondary)}
                    ProgressView(value:min(1,Double(s.done ?? 0)/Double(max(1,s.total ?? 1)))).tint(flame)
                    Text("\(s.done ?? 0) / \(s.total ?? 0) séries").font(.footnote)
                    Button("Terminer"){ending=true}
                        .confirmationDialog("Terminer la séance ?",isPresented:$ending) {
                            if (s.done ?? 0)>0 { Button("Enregistrer"){options=false;send("finish")} }
                            Button("Abandonner",role:.destructive){discard=true}
                            Button("Continuer",role:.cancel){}
                        }
                        .alert("Abandonner sans enregistrer ?",isPresented:$discard) {
                            Button("Annuler",role:.cancel){}
                            Button("Abandonner",role:.destructive){options=false;send("discard")}
                        }
                }
            }
        }
    }

    private func main(wide:Bool)->some View {
        VStack(spacing:wide ? 5:3) {
            HStack(spacing:5) {
                if bpm>0 {
                    Label("\(Int(bpm))",systemImage:"heart.fill").foregroundStyle(.pink)
                        .accessibilityLabel("\(Int(bpm)) battements par minute")
                } else if let start=s.start {
                    Text(Date(timeIntervalSince1970:start/1000),style:.timer).fixedSize()
                }
                Spacer()
                Text("\(s.exIndex ?? 1)/\(s.exCount ?? 1)").foregroundStyle(.secondary)
                Button {options=true} label:{
                    Image(systemName:"ellipsis").frame(width:wide ? 46:40,height:wide ? 38:34).background(surface,in:Capsule())
                }.buttonStyle(.plain).accessibilityLabel("Exercices et fin de séance")
            }.font(.system(size:wide ? 15:13,weight:.semibold,design:.rounded)).monospacedDigit()
            Text(s.exercise ?? "Séance").font(.system(size:wide ? 19:16,weight:.semibold,design:.rounded))
                .lineLimit(2).minimumScaleFactor(0.76).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            TimelineView(.periodic(from:.now,by:1)) { context in
                if let end=s.restEndDate,end>context.date {
                    VStack(spacing:4) {
                        Text("Repos · \(s.detail)").font(.system(size:wide ? 13:12,weight:.medium)).lineLimit(2).minimumScaleFactor(0.82).multilineTextAlignment(.center)
                        Text(timerInterval:context.date...end,countsDown:true)
                            .font(.system(size:wide ? 42:35,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(flame)
                            .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.72)
                        ProgressView(value:min(1,end.timeIntervalSince(context.date)/max(1,s.restTotal ?? 1))).tint(flame)
                        HStack(spacing:6) {
                            Button("+15 s"){send("plus15")}.accessibilityLabel("Ajouter quinze secondes")
                            Button("Passer"){send("skipRest")}.buttonStyle(PrimaryAction())
                        }.font(.system(size:wide ? 15:13,weight:.bold))
                    }
                } else if complete {
                    Label("Exercice terminé",systemImage:"checkmark.circle.fill").font(.footnote).foregroundStyle(flame)
                    Button((s.exIndex ?? 1)<(s.exCount ?? 1) ? "Suivant":"Bilan") {
                        if (s.exIndex ?? 1)<(s.exCount ?? 1){send("next")}else{options=true}
                    }.buttonStyle(PrimaryAction())
                } else {
                    VStack(spacing:5) {
                        Text("Série \(s.setIndex ?? 1) sur \(s.setCount ?? 1)")
                            .font(.system(size:wide ? 15:13,weight:.medium)).foregroundStyle(.secondary)
                        Button {editing=true} label:{
                            HStack(spacing:5) {
                                Text(repText).font(.system(size:wide ? 24:20,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.65)
                                Image(systemName:"pencil").font(.caption).foregroundStyle(flame)
                            }.padding(.horizontal,6).frame(maxWidth:.infinity,minHeight:wide ? 44:38)
                                .background(flame.opacity(0.12),in:RoundedRectangle(cornerRadius:16))
                        }.buttonStyle(.plain).accessibilityHint("Modifier avec la couronne")
                        Button {send("validate")} label:{
                            Label("Valider",systemImage:"checkmark")
                        }.buttonStyle(PrimaryAction())
                    }
                }
            }
        }.padding(.horizontal,4)
    }
}

private struct CrownEditor:View {
    let s:WorkoutState
    @State private var counting=false
    @State private var load:Double
    @State private var count:Double
    init(s:WorkoutState){
        self.s=s
        _load=State(initialValue:Double((s.kg ?? "").replacingOccurrences(of:",",with:".")) ?? 0)
        _count=State(initialValue:Double(s.reps ?? "") ?? 10)
    }
    var body:some View {
        VStack(spacing:7){
            if counting {
                Text("\(Int(count)) rép.").font(.system(.title2,design:.rounded).bold()).foregroundStyle(flame).lineLimit(1).minimumScaleFactor(0.72).focusable()
                    .digitalCrownRotation($count,from:1,through:999,by:1,sensitivity:.low)
            } else {
                Text("\(load,specifier:"%.2f") kg").font(.system(.title2,design:.rounded).bold()).foregroundStyle(flame).lineLimit(1).minimumScaleFactor(0.72).focusable()
                    .digitalCrownRotation($load,from:0,through:1500,by:0.25,sensitivity:.medium)
            }
            Button(counting ? "Charge · \(load.formatted()) kg":"Répétitions · \(Int(count))") { counting.toggle() }.font(.footnote)
            Button("Valider la série") {
                guard let now=WatchModel.shared.state.workoutID,now==s.workoutID,
                      WatchModel.shared.state.exIndex==s.exIndex,WatchModel.shared.state.setIndex==s.setIndex else{return}
                WatchModel.shared.send("validate",kg:String(load),reps:String(Int(count)))
            }.buttonStyle(PrimaryAction())
        }.monospacedDigit()
    }
}

private struct IndoorView:View {
    let state:WorkoutState
    let bpm:Double
    @State private var distance=0.0
    @State private var confirm=false
    @State private var discard=false
    var body:some View {
        ScrollView {
            Text(state.session ?? "Cardio").font(.headline).foregroundStyle(flame)
            if let t=state.start {
                Text(Date(timeIntervalSince1970:t/1000),style:.timer).font(.title).monospacedDigit()
            }
            if bpm>0 { Label("\(Int(bpm)) bpm",systemImage:"heart.fill").foregroundStyle(.red) }
            Text("\(distance,specifier:"%.1f") km").font(.title3).focusable()
                .digitalCrownRotation($distance,from:0,through:300,by:0.1,sensitivity:.medium)
            Text("Distance à la couronne").font(.caption2).foregroundStyle(.secondary)
            Button("Terminer"){confirm=true}.buttonStyle(PrimaryAction())
                .confirmationDialog("Terminer ?",isPresented:$confirm) {
                    Button("Enregistrer"){WatchModel.shared.send("finish",kg:String((distance*10).rounded()/10))}
                    Button("Abandonner",role:.destructive){discard=true}
                }
                .alert("Abandonner sans enregistrer ?",isPresented:$discard) {
                    Button("Annuler",role:.cancel){}
                    Button("Abandonner",role:.destructive){WatchModel.shared.send("discard")}
                }
        }
    }
}
