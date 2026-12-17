import SwiftUI
import Combine

struct Dashboard: Codable {
    struct Slot: Codable {
        let sid, name: String
        var pid: String?
        let at: Double
        let today: Bool
    }
    struct Entry: Codable, Identifiable {
        let id, name: String
        let at, km: Double
        let volume: Int
    }
    let view, planned: String
    let week, goal, flame, volume: Int
    let agenda: [Slot]
    let recent: [Entry]
    var bpm, kcal: Int?
    var pr: Bool?
    var tab: String?
    var previous: String?
}

final class PhoneUI: ObservableObject {
    static let shared = PhoneUI()
    @Published var dashboard: Dashboard?
    @Published var session = WorkoutState.idle
    @Published var notice = ""
    @Published var openSettings=false
    var launchPending = false

    func command(_ op: String, _ value: String = "", extra: [String:Any] = [:]) {
        var payload = extra
        payload["op"] = op
        payload["value"] = value
        NativeBridge.shared.invoke("command", payload)
    }

    func launch() {
        guard let d = dashboard, d.view != "auth" else { launchPending = true; return }
        launchPending = false
        if session.active { command("view","workout") }
        else if !d.planned.isEmpty { command("start",d.planned) }
        else { command("view","home") }
    }
}

private struct Panel: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(18).frame(maxWidth:.infinity,alignment:.leading)
            .background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:23))
            .overlay(RoundedRectangle(cornerRadius:23).stroke(.white.opacity(0.09)))
    }
}
private extension View { func panel() -> some View { modifier(Panel()) } }

struct PhoneRoot: View {
    @ObservedObject var model = PhoneUI.shared
    @AppStorage("finishStyle") private var theme = 0
    @AppStorage("compactWorkout") private var compact=false
    @State private var choosing = false

    @State private var routine=false
    @AppStorage("routineSeen") private var seen=false
    private var accent: Color { [Color(red:1,green:0.36,blue:0.13),Color.mint,Color.yellow][theme] }
    private var base: Color { [Color(red:0.11,green:0.075,blue:0.07),Color(red:0.025,green:0.12,blue:0.14),Color(white:0.055)][theme] }
    private var backdrop: LinearGradient { LinearGradient(colors:[base,.black],startPoint:.topLeading,endPoint:.bottomTrailing) }
    var body: some View {
        ZStack {
            WebContainer().ignoresSafeArea()
            if let d = model.dashboard, d.view == "home" || (d.view == "workout" && model.session.current != nil && (compact || model.session.indoor)) {
                ZStack {
                    backdrop.ignoresSafeArea()
                    if d.view == "home" { home(d) }
                    else { TrainingScreen(s:model.session,d:d,accent:accent) }
                }
                .foregroundStyle(.white).environment(\.colorScheme,.dark).tint(accent)
                .sheet(isPresented:$choosing) {
                    NavigationStack {
                        List(model.session.plans ?? [],id:\.sid) { plan in
                            Button { choosing=false; model.command("start",plan.sid) } label: {
                                VStack(alignment:.leading) {
                                    Text(plan.name).font(.headline)
                                    Text("\(plan.ex.count) exercices").foregroundStyle(.secondary)
                                }
                            }
                        }.navigationTitle("Mes séances")
                    }.presentationDetents([.medium,.large])
                }
                .sheet(isPresented:$routine){WeeklyRoutine().preferredColorScheme(.dark)}

            }
        }
        .overlay(alignment:.bottom) {
            if let d = model.dashboard, d.view == "home" || d.tab != nil {
                navigation.environment(\.colorScheme,.dark)
            }
        }
        .sheet(isPresented:$model.openSettings) { Connections(theme:$theme, accent:accent, backdrop:backdrop).preferredColorScheme(.dark) }
        .onChange(of:theme) { _, value in model.command("palette",String(value)) }
        .onChange(of:model.dashboard?.view) { _,v in if v != "home" { choosing=false } }
    }

    func home(_ d: Dashboard) -> some View {
        let plans = model.session.plans ?? []
        let suggested = plans.first { $0.sid == d.planned } ?? plans.first
        let live = model.session.active
        return ScrollView {
            VStack(alignment:.leading,spacing:22) {
                HStack {
                    Label("Carnet",systemImage:"flame.fill").font(.title2.bold()).foregroundStyle(accent)
                    Spacer()
                    Button { model.openSettings=true } label: { Image(systemName:"slider.horizontal.3").padding(12).background(.thinMaterial,in:Circle()) }.accessibilityLabel("Réglages et connexions")
                }
                if !seen && !live && d.agenda.isEmpty && !plans.isEmpty {
                    HStack {
                        Button("Configurer ma semaine") {routine=true}
                        Spacer()
                        Button("Plus tard"){seen=true}.font(.caption)
                    }.panel()
                }
                Text(Date.now,format:.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier:"fr_FR"))).textCase(.uppercase).tracking(2).font(.caption.bold()).foregroundStyle(.secondary)
                VStack(alignment:.leading,spacing:16) {
                    Text(live ? "EN COURS" : d.planned.isEmpty ? "SUGGESTION" : "AUJOURD’HUI").font(.caption.bold()).tracking(1.7).foregroundStyle(accent)
                    Text(live ? model.session.session ?? "Séance" : suggested?.name ?? "Ma séance")
                        .font(.system(size:34,weight:.bold)).minimumScaleFactor(0.65)
                    if live { Text(model.session.exercise ?? "").font(.headline) }
                    else if let p=suggested {
                        Text("\(p.ex.count) exercices  ·  \(p.ex.flatMap(\.sets).count) séries").font(.subheadline.bold())
                        Text(p.ex.prefix(3).map(\.n).joined(separator:"   /   ")).font(.footnote).lineLimit(2)
                    }
                    Button {
                        if live { model.command("view","workout") }
                        else if let p=suggested { model.command("start",p.sid) }
                        else { model.command("view","program") }
                    } label: {
                        Label(live ? "Reprendre" : "Lancer ma séance",systemImage:"play.fill").font(.headline)
                            .frame(maxWidth:.infinity).padding().foregroundStyle(.black).background(accent,in:Capsule())
                    }
                }.padding(20)
                    .background(LinearGradient(colors:[accent.opacity(0.19),.white.opacity(0.055)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:23))
                    .overlay(RoundedRectangle(cornerRadius:23).stroke(accent.opacity(0.31)))
                if !live { Button("Choisir une autre séance") { choosing=true }.frame(maxWidth:.infinity).disabled(plans.isEmpty) }
                VStack(alignment:.leading,spacing:14) {
                    HStack { Text("Cette semaine").font(.headline); Spacer(); Text("\(d.week) / \(d.goal)").bold().monospacedDigit() }
                    ProgressView(value:min(1,Double(d.week)/Double(max(d.goal,1)))).tint(accent)
                    HStack { Label("\(d.volume) kg",systemImage:"dumbbell.fill"); Spacer(); Label("\(d.flame) sem.",systemImage:"flame.fill") }.font(.subheadline.bold())
                }.panel()
                HStack {
                    Button("Nutrition") { model.command("nutrition") }
                    Spacer()
                    Button("Mes mesures") { model.command("body") }
                }.font(.subheadline.bold()).panel()
                if !d.agenda.isEmpty || seen || plans.isEmpty || live { upcoming(d) }
                if !d.recent.isEmpty { Text("Dernières séances").font(.title2.bold()) }
                ForEach(d.recent) { item in
                    Button { model.command("detail",item.id) } label: {
                        HStack {
                            VStack(alignment:.leading) {
                                Text(item.name).bold()
                                Text(Date(timeIntervalSince1970:item.at/1000),style:.date).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(item.km > 0 ? "\(item.km) km" : "\(item.volume) kg").monospacedDigit()
                            Image(systemName:"chevron.right").font(.caption)
                        }.panel()
                    }.buttonStyle(.plain)
                }
                Button("Accueil détaillé et conseils") { model.command("classic") }.frame(maxWidth:.infinity)
            }.padding(.horizontal,16).padding(.top,12).padding(.bottom,84)
        }
    }

    private func upcoming(_ d:Dashboard) -> some View {
        let slots = Array(d.agenda.filter { !$0.today }.sorted { $0.at < $1.at }.prefix(3))
        return VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("À venir").font(.title2.bold())
                Spacer()
                Button("Calendrier") { model.command("calendar") }
            }
            if slots.isEmpty {
                Button("Planifier ma semaine") { routine=true }.panel()
            } else {
                VStack(spacing:0) {
                    ForEach(slots.indices,id:\.self) { i in
                        let slot = slots[i]
                        let date = Date(timeIntervalSince1970:slot.at/1000)
                        if i > 0 { Divider() }
                        Button { model.command("calendar",slot.pid ?? "",extra:["at":slot.at]) } label: {
                            HStack {
                                Text(date,format:.dateTime.weekday(.abbreviated).day().locale(Locale(identifier:"fr_FR")))
                                    .foregroundStyle(accent).frame(minWidth:62,alignment:.leading)
                                Text(slot.name).fontWeight(.semibold)
                                Spacer()
                                Text(date,style:.time).foregroundStyle(.secondary)
                                Image(systemName:"chevron.right").font(.caption).foregroundStyle(.secondary)
                            }.frame(minHeight:46).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }.panel()
            }
        }
    }

    private var navigation:some View {
            HStack(spacing:0) {
                nav("Accueil","house.fill","home"); nav("Séances","dumbbell","program")
                nav("Progrès","chart.line.uptrend.xyaxis","progress"); nav("Outils","square.grid.2x2","tools"); nav("Moi","person","me")
            }.frame(height:60).background(.ultraThinMaterial)
                .overlay(alignment:.top){ Divider() }
    }

    func nav(_ text:String,_ icon:String,_ view:String) -> some View {
        let selected = (model.dashboard?.tab ?? "home") == view
        return Button { model.command("view",view) } label: {
            VStack(spacing:6) { Image(systemName:icon); Text(text).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.72) }
                .frame(maxWidth:.infinity,minHeight:56).contentShape(Rectangle())
        }.foregroundStyle(selected ? accent : Color.secondary)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct TrainingScreen: View {
    let s: WorkoutState
    let d: Dashboard
    let accent: Color
    @State private var kg = ""
    @State private var reps = ""
    @State private var ending = false
    @State private var discard=false
    @State private var correction: EditRow?
    @FocusState private var typing: String?
    private var i: Int { (s.exIndex ?? 1)-1 }
    private var j: Int { (s.setIndex ?? 1)-1 }
    private var key: String { "\(s.workoutID ?? "")-\(i)-\(j)-\(s.done ?? 0)" }
    private var weight: Double? { kg.isEmpty ? 0 : Double(kg.replacingOccurrences(of:",",with:".")) }
    private func act(_ op:String) {
        typing=nil
        PhoneUI.shared.command(op,extra:["id":s.workoutID ?? "","index":i,"row":j,"name":s.exercise ?? "","kg":kg.replacingOccurrences(of:",",with:"."),"reps":reps])
    }
    var body: some View {
        VStack(spacing:10) {
            HStack {
                Button { PhoneUI.shared.command("view","home") } label: { Image(systemName:"chevron.down").padding(8) }.accessibilityLabel("Réduire")
                Spacer()
                if let t=s.start { Text(Date(timeIntervalSince1970:t/1000),style:.timer).monospacedDigit().fixedSize() }
                Spacer()
                Button("Terminer") { ending=true }
            }.font(.subheadline.bold())
            ProgressView(value:Double(s.done ?? 0),total:Double(max(1,s.total ?? 1))).tint(accent)
            ScrollView {
                VStack(spacing:18) {
                    HStack {
                        Button {act("gprev")} label:{Image(systemName:"chevron.left").padding()}.disabled(i==0)
                        Spacer()
                        Text("EXERCICE  \(i+1) / \(s.exCount ?? 0)").font(.caption.bold()).tracking(1.6)
                        Spacer()
                        Button {act("gnext")} label:{Image(systemName:"chevron.right").padding()}.disabled(i+1 >= (s.exCount ?? 0))
                    }
                    Text(s.exercise ?? "").font(.system(size:31,weight:.heavy,design:.rounded)).multilineTextAlignment(.center)
                    if let bpm=d.bpm, bpm>0 { Label("\(bpm) bpm",systemImage:"heart.fill").foregroundStyle(.pink).bold() }
                    if let kcal=d.kcal,kcal>0 { Text("\(kcal) kcal actives").font(.caption) }
                    if s.indoor {
                        field("Distance en km (facultatif)",$kg,.decimalPad)
                        Button("Enregistrer la sortie"){ ending=true }.buttonStyle(.borderedProminent).foregroundStyle(.black)
                    } else {
                    if let end=s.restEndDate {
                        TimelineView(.periodic(from:.now,by:1)) { context in
                            if end > context.date {
                                VStack {
                                    Text("REPOS").tracking(2).font(.caption.bold())
                                    Text(timerInterval:context.date...end,countsDown:true).font(.system(size:56,weight:.bold,design:.rounded)).monospacedDigit().multilineTextAlignment(.center)
                                    HStack { Button("+15 s"){act("plus15")}; Button("Passer"){act("stoprest")} }.buttonStyle(.bordered)
                                }.foregroundStyle(accent).frame(maxWidth:.infinity)
                            }
                        }
                    }
                    if s.exDone == true {
                        Label("Exercice terminé",systemImage:"checkmark.circle.fill").foregroundStyle(accent).font(.title2.bold())
                    } else {
                        Text("Série \(j+1) sur \(s.setCount ?? 0)").font(.headline)
                        HStack {
                            field("kg",$kg,.decimalPad)
                            field("répétitions",$reps,.numberPad)
                        }
                        Button {act("validate")} label:{
                            Label("Valider la série",systemImage:"checkmark").font(.headline).frame(maxWidth:.infinity).padding(.vertical,12)
                        }.buttonStyle(.borderedProminent).foregroundStyle(.black).buttonBorderShape(.capsule)
                            .disabled(!(0...5000).contains(weight ?? -1) || !(1...9999).contains(Int(reps) ?? 0))
                    }
                    if let previous=d.previous,!previous.isEmpty {
                        VStack(alignment:.leading,spacing:4) {
                            Text("DERNIÈRE SÉANCE").font(.caption2.bold()).tracking(1).foregroundStyle(.secondary)
                            Text(previous).font(.footnote).monospacedDigit()
                        }.panel()
                    }
                    if let plan=s.current,plan.ex.indices.contains(i) {
                        let exercise=plan.ex[i]
                        ForEach(exercise.sets.indices,id:\.self) { row in
                            let set=exercise.sets[row]
                            if set.ok {
                                Button {
                                    correction=EditRow(id:row,set:set,session:s.workoutID ?? "",exercise:exercise.n,index:i)
                                } label: {
                                    HStack {
                                        Image(systemName:"checkmark.circle.fill")
                                        Text("Série \(row+1)")
                                        Spacer()
                                        Text("\(set.kg.isEmpty ? "0" : set.kg) kg × \(set.r)").monospacedDigit()
                                        Image(systemName:"pencil")
                                    }.font(.subheadline)
                                }
                            }
                        }
                    }
                    if d.pr == true { Label("Record battu",systemImage:"medal.fill").foregroundStyle(accent) }
                    HStack { Button("Ajouter une série"){act("addset")}; Spacer(); Button("Passer l’exercice"){act("skip")} }.font(.subheadline)
                    Button("Démonstrations et options avancées") { PhoneUI.shared.command("classic") }.font(.footnote)
                    }
                    if let next=s.next,!next.isEmpty { Text("Ensuite · "+next).font(.footnote).foregroundStyle(.secondary) }
                }.padding(.vertical)
            }.scrollDismissesKeyboard(.interactively)
            .simultaneousGesture(DragGesture(minimumDistance:45).onEnded { v in
                if abs(v.translation.width)>2*abs(v.translation.height) {act(v.translation.width<0 ? "gnext":"gprev")}
            })
        }.padding(.horizontal,20)
        .onChange(of:key,initial:true) { _,_ in
            kg=s.kg ?? ""
            if let p=s.current,p.ex.indices.contains(i),p.ex[i].sets.indices.contains(j) {
                reps=p.ex[i].sets[j].r
            } else { reps="10" }
        }
        .sheet(item:$correction) { row in
            CorrectSet(row:row).presentationDetents([.medium])
        }
        .onChange(of:i) { correction=nil }
        .sensoryFeedback(.success, trigger:d.pr) { old,new in old != true && new == true }
        .confirmationDialog("Que faire de cette séance ?",isPresented:$ending,titleVisibility:.visible) {
            if s.indoor || (s.done ?? 0)>0 { Button("Terminer et enregistrer") { act("finish") } }
            Button("Reprendre plus tard") { PhoneUI.shared.command("view","home") }
            Button("Abandonner la séance",role:.destructive) {discard=true}
            Button("Continuer",role:.cancel){}
        }
        .alert("Abandonner sans enregistrer ?",isPresented:$discard) {
            Button("Annuler",role:.cancel){}
            Button("Abandonner",role:.destructive){act("abort")}
        }
        .toolbar { ToolbarItemGroup(placement:.keyboard) { Spacer(); Button("OK"){ typing=nil } } }
    }
    func field(_ label:String,_ value:Binding<String>,_ keyboard:UIKeyboardType) -> some View {
        VStack {
            TextField("0",text:value).keyboardType(keyboard).multilineTextAlignment(.center)
                .font(.system(size:36,weight:.bold,design:.rounded)).focused($typing,equals:label).accessibilityLabel(label)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }.panel()
    }
}

private struct EditRow:Identifiable {
    let id:Int
    let set:WristSet
    let session,exercise:String
    let index:Int
}

private struct CorrectSet:View {
    let row:EditRow
    @Environment(\.dismiss) private var dismiss
    @State private var load=""
    @State private var reps=""
    var body:some View {
        NavigationStack {
            Form {
                TextField("Charge en kg",text:$load).keyboardType(.decimalPad)
                TextField("Répétitions",text:$reps).keyboardType(.numberPad)
                let value=load.replacingOccurrences(of:",",with:".")
                Button("Enregistrer") {
                    PhoneUI.shared.command("edit",extra:["name":row.exercise,"id":row.session,"row":row.id,"index":row.index,"kg":value,"reps":reps])
                    dismiss()
                }.disabled(!(0...5000).contains(Double(value) ?? -1) || !(1...9999).contains(Int(reps) ?? 0))
            }.navigationTitle("Série \(row.id+1)")
            .onAppear {load=row.set.kg.isEmpty ? "0":row.set.kg;reps=row.set.r}
        }
    }
}
