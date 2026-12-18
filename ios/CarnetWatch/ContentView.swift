import SwiftUI

// Style A « Verre » : fond noir (OLED), lueur orange, cartes en verre, très gros chiffres.
private let flame = Color(red: 1, green: 0.416, blue: 0.239)
private let surface = Color.white.opacity(0.08)
private let glow = RadialGradient(colors:[Color(red:0.24,green:0.105,blue:0.067),.black],center:.top,startRadius:0,endRadius:230)

private struct PrimaryAction: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline,design:.rounded).weight(.bold))
            .lineLimit(1).minimumScaleFactor(0.78)
            .frame(maxWidth:.infinity,minHeight:48)
            .foregroundStyle(Color(red:0.1,green:0.05,blue:0.03))
            .background(flame.opacity(configuration.isPressed ? 0.75 : 1),in:Capsule())
            .shadow(color:flame.opacity(0.45),radius:8,y:3)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response:0.25,dampingFraction:0.55),value:configuration.isPressed)
    }
}

private struct SecondaryAction: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline,design:.rounded).weight(.semibold))
            .lineLimit(1).minimumScaleFactor(0.78)
            .frame(maxWidth:.infinity,minHeight:42)
            .foregroundStyle(.white)
            .background(Color.white.opacity(configuration.isPressed ? 0.18 : 0.1),in:Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.18)))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response:0.25,dampingFraction:0.55),value:configuration.isPressed)
    }
}

private struct Glass: ViewModifier {
    var hot = false
    func body(content: Content) -> some View {
        content
            .background(hot ? AnyShapeStyle(LinearGradient(colors:[flame.opacity(0.3),Color.white.opacity(0.05)],startPoint:.topLeading,endPoint:.bottomTrailing)) : AnyShapeStyle(surface),in:RoundedRectangle(cornerRadius:20))
            .overlay(RoundedRectangle(cornerRadius:20).stroke(hot ? flame.opacity(0.55) : Color.white.opacity(0.16),lineWidth:hot ? 1.5 : 1))
    }
}
private extension View { func glass(hot: Bool = false) -> some View { modifier(Glass(hot: hot)) } }

struct ContentView: View {
    @ObservedObject private var model = WatchModel.shared
    @ObservedObject private var keeper = WorkoutKeeper.shared

    func indoor(_ id:String,_ name:String) {
        let row=WristSet(kg:"",r:"1",t:"",ok:false)
        let ex=WristExercise(id:id,n:name,reps:"1",rest:0,sets:[row],skipped:false)
        model.begin(WristPlan(sid:id,name:name,ex:[ex],exRest:0))
    }

    var body: some View {
        Group { screen }.background(glow.ignoresSafeArea())
    }

    @ViewBuilder private var screen: some View {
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
                    Section("Mes séances") {
                        ForEach(Array(plans.enumerated()), id: \.element.sid) { index, plan in
                            Button { model.begin(plan) } label: {
                                VStack(alignment:.leading,spacing:4) {
                                    HStack {
                                        Text(plan.name).font(.system(index == 0 ? .title3 : .headline,design:.rounded).weight(.bold))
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
                            .listRowBackground(Color.clear.glass(hot: index == 0))
                        }
                    }
                    Section("Cardio en salle · sans l’iPhone") {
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
                    Text(s.session ?? "Séance").font(.system(.title3,design:.rounded).bold()).foregroundStyle(flame)
                    HStack(spacing:6) {
                        VStack(spacing:0) {
                            if let start=s.start { Text(Date(timeIntervalSince1970:start/1000),style:.timer).font(.system(.headline,design:.rounded).bold()).monospacedDigit() }
                            Text("durée").font(.caption2).foregroundStyle(.secondary)
                        }.frame(maxWidth:.infinity,minHeight:48).glass()
                        VStack(spacing:0) {
                            Text("\(s.done ?? 0)/\(s.total ?? 0)").font(.system(.headline,design:.rounded).bold()).monospacedDigit()
                            Text("séries").font(.caption2).foregroundStyle(.secondary)
                        }.frame(maxWidth:.infinity,minHeight:48).glass()
                    }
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
                    Button("Terminer la séance"){ending=true}.buttonStyle(SecondaryAction())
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

    private var kgText: String {
        let kg = s.kg?.replacingOccurrences(of:".",with:",") ?? ""
        return kg.isEmpty ? "—" : kg
    }

    private func main(wide:Bool)->some View {
        VStack(spacing:wide ? 7:5) {
            HStack(spacing:5) {
                Text("\(s.setIndex ?? 1)/\(s.setCount ?? 1)").foregroundStyle(flame)
                Spacer()
                if bpm>0 {
                    Label("\(Int(bpm))",systemImage:"heart.fill").foregroundStyle(Color(red:1,green:0.42,blue:0.5))
                        .accessibilityLabel("\(Int(bpm)) battements par minute")
                } else if let start=s.start {
                    Text(Date(timeIntervalSince1970:start/1000),style:.timer).fixedSize().foregroundStyle(.secondary)
                }
                Button {options=true} label:{
                    Image(systemName:"ellipsis").frame(width:wide ? 44:38,height:wide ? 34:30).background(surface,in:Capsule())
                }.buttonStyle(.plain).accessibilityLabel("Exercices et fin de séance")
            }.font(.system(size:wide ? 15:13,weight:.semibold,design:.rounded)).monospacedDigit()
            Text(s.exercise ?? "Séance").font(.system(size:wide ? 20:17,weight:.bold,design:.rounded))
                .lineLimit(2).minimumScaleFactor(0.76).frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
            TimelineView(.periodic(from:.now,by:1)) { context in
                if let end=s.restEndDate,end>context.date {
                    let left=end.timeIntervalSince(context.date), total=max(1,s.restTotal ?? 1)
                    VStack(spacing:7) {
                        HStack(spacing:8) {
                            ZStack {
                                Circle().stroke(Color.white.opacity(0.14),lineWidth:wide ? 9:7)
                                Circle().trim(from:0,to:min(1,left/total))
                                    .stroke(flame,style:StrokeStyle(lineWidth:wide ? 9:7,lineCap:.round))
                                    .rotationEffect(.degrees(-90))
                                    .animation(.linear(duration:1),value:left)
                                VStack(spacing:0) {
                                    Text("REPOS").font(.system(size:9,weight:.semibold)).foregroundStyle(.secondary)
                                    Text(timerInterval:context.date...end,countsDown:true)
                                        .font(.system(size:wide ? 27:22,weight:.bold,design:.rounded)).monospacedDigit()
                                        .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.6)
                                }.padding(.horizontal,8)
                            }.frame(width:wide ? 94:78,height:wide ? 94:78)
                            VStack(alignment:.leading,spacing:3) {
                                Text("Puis").font(.caption2).foregroundStyle(.secondary)
                                Text(s.detail).font(.system(size:wide ? 14:12,weight:.semibold,design:.rounded))
                                    .lineLimit(3).minimumScaleFactor(0.75)
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }
                        HStack(spacing:6) {
                            Button("+15 s"){send("plus15")}.buttonStyle(SecondaryAction()).accessibilityLabel("Ajouter quinze secondes")
                            Button("Passer"){send("skipRest")}.buttonStyle(SecondaryAction())
                        }
                    }
                } else if complete {
                    VStack(spacing:8) {
                        Label("Exercice terminé",systemImage:"checkmark.circle.fill").font(.footnote.bold()).foregroundStyle(flame)
                        Button((s.exIndex ?? 1)<(s.exCount ?? 1) ? "Exercice suivant":"Bilan de la séance") {
                            if (s.exIndex ?? 1)<(s.exCount ?? 1){send("next")}else{options=true}
                        }.buttonStyle(PrimaryAction())
                    }
                } else {
                    VStack(spacing:7) {
                        Button {editing=true} label:{
                            HStack(spacing:6) {
                                VStack(spacing:0) {
                                    Text(kgText).font(.system(size:wide ? 30:25,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.55)
                                    Text("kg · couronne").font(.system(size:10,weight:.medium)).foregroundStyle(flame)
                                }.frame(maxWidth:.infinity,minHeight:wide ? 60:52).glass(hot:true)
                                VStack(spacing:0) {
                                    Text(s.reps ?? "—").font(.system(size:wide ? 30:25,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.55)
                                    Text("rép.").font(.system(size:10,weight:.medium)).foregroundStyle(.secondary)
                                }.frame(maxWidth:.infinity,minHeight:wide ? 60:52).glass()
                            }
                        }.buttonStyle(.plain).accessibilityLabel("Charge \(kgText) kilos, \(s.reps ?? "") répétitions").accessibilityHint("Modifier avec la couronne")
                        Button {send("validate")} label:{
                            Label("Série validée",systemImage:"checkmark")
                        }.buttonStyle(PrimaryAction())
                    }
                }
            }
        }.padding(.horizontal,4).monospacedDigit()
    }
}

private struct CrownEditor:View {
    let s:WorkoutState
    @State private var onReps=false
    @State private var load:Double
    @State private var count:Double
    @AppStorage("kgStep") private var step=2.5
    init(s:WorkoutState){
        self.s=s
        _load=State(initialValue:Double((s.kg ?? "").replacingOccurrences(of:",",with:".")) ?? 0)
        _count=State(initialValue:Double(s.reps ?? "") ?? 10)
    }
    private func kg(_ v:Double)->String { v.truncatingRemainder(dividingBy:1)==0 ? String(Int(v)) : String(format:"%.1f",v).replacingOccurrences(of:".",with:",") }
    private func tile(_ value:String,_ unit:String,_ sel:Bool,_ tap:@escaping()->Void)->some View {
        Button(action:tap){
            VStack(spacing:0){
                Text(value).font(.system(size:30,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.6)
                Text(unit).font(.caption2).foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity).padding(.vertical,6)
            .background(RoundedRectangle(cornerRadius:14).fill(sel ? flame.opacity(0.22):Color.white.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius:14).stroke(sel ? flame:Color.clear,lineWidth:2))
        }.buttonStyle(.plain)
    }
    var body:some View {
        VStack(spacing:6){
            HStack(spacing:6){
                tile(kg(load),"kg",!onReps){ onReps=false }
                tile("\(Int(count))","rép.",onReps){ onReps=true }
            }
            .focusable()
            .digitalCrownRotation(onReps ? $count : $load,
                                  from:onReps ? 1 : 0, through:onReps ? 50 : 400,
                                  by:onReps ? 1 : step, sensitivity:.low,
                                  isContinuous:false, isHapticFeedbackEnabled:true)
            HStack(spacing:6){
                Button{ if onReps { count=max(1,count-1) } else { load=max(0,load-step) } } label:{ Image(systemName:"minus").frame(maxWidth:.infinity) }.buttonStyle(SecondaryAction())
                Button{ if onReps { count=min(50,count+1) } else { load=min(400,load+step) } } label:{ Image(systemName:"plus").frame(maxWidth:.infinity) }.buttonStyle(SecondaryAction())
            }
            if !onReps {
                Button(step==2.5 ? "Pas : 2,5 kg" : "Pas : 5 kg"){ step = step==2.5 ? 5 : 2.5 }.font(.caption2).buttonStyle(.plain).foregroundStyle(.secondary)
            }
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
