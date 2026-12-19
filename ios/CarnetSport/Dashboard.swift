import WebKit
import Charts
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
    struct Template:Codable,Identifiable {let id,name,muscles:String;let count,sets,minutes:Int}
    struct Muscle:Codable {let name:String;let sets,hours:Int}
    struct Advice:Codable {let n,hint:String}
    struct Journal:Codable {let entries:[Entry];let recovery:[Muscle];let review:[Advice]}
    struct Drop:Codable {var kg,r:String}
    struct Training:Codable {let drops:[[Drop]];let hint,note,muscle,guide:String;let tech,techniques:[String];let paired,deload:Bool}
    var models:[Template]?
    var journal:Journal?
    var training:Training?
    struct Item:Codable {
        let name:String
        var detail,icon,route,token,style,value,minus,plus,muscle,exercise:String?
        var selected,disabled:Bool?
        struct Choice:Codable {let name,value:String}
        var choices:[Choice]?
        var points:[Double]?
    }
    struct Block:Codable {let name:String;let rows:[Item];var keywords:String?}
    struct Page:Codable {let title,key,back:String;let search:Bool;let blocks:[Block];var message:String?}
    struct Login:Codable {let error:String;let busy,local:Bool}
    var login:Login?
    var page:Page?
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
            .background(.ultraThinMaterial.opacity(0.55),in:RoundedRectangle(cornerRadius:24))
            .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:24))
            .overlay(RoundedRectangle(cornerRadius:24).stroke(.white.opacity(0.14)))
    }
}
private extension View { func panel() -> some View { modifier(Panel()) } }

struct PhoneRoot: View {
    @ObservedObject var model = PhoneUI.shared
    @AppStorage("finishStyle") private var theme = 0
    @AppStorage("nativeBoard2") private var board=false
    @AppStorage("compactWorkout") private var compact=false
    @State private var choosing = false

    @State private var routine=false
    @AppStorage("routineSeen") private var seen=false
    // Accueil, Séances et Progrès en SwiftUI : désactivés tant qu'ils ne sont pas refaits d'après les maquettes Verre.
    @AppStorage("nativeScreens") private var natives=false
    @State private var splash=true
    @AppStorage("v3") private var v3=true
    @ObservedObject private var store = V3Store.shared
    private var useV3: Bool { v3 && store.data != nil && model.dashboard?.login == nil }
    private var accent: Color { Color(red:1,green:0.416,blue:0.239) }
    private var base: Color { Color(red:0.29,green:0.13,blue:0.086) }
    private var backdrop: LinearGradient { LinearGradient(colors:[base,Color(red:0.055,green:0.047,blue:0.07),Color(red:0.055,green:0.047,blue:0.07)],startPoint:.topTrailing,endPoint:.bottomLeading) }
    var body: some View {
        ZStack {
            WebContainer().ignoresSafeArea()
            if useV3 { V3Layer() }
            else if let d = model.dashboard, (natives && d.view == "home") || d.login != nil || d.page != nil || (natives && d.view=="program" && d.models != nil) || (natives && d.view=="progress" && d.journal != nil) || (d.view == "workout" && model.session.current != nil && (compact || board || model.session.indoor)) {
                ZStack {
                    backdrop.ignoresSafeArea()
                    if d.view == "home" { home(d) }
                    else if let login=d.login {AccountLogin(status:login)}
                    else if let page=d.page {StudioPage(page:page,accent:accent,active:model.session.active).id(page.key)}
                    else if let plans=d.models {LibraryScreen(plans:plans,planned:d.planned,active:model.session.active,accent:accent)}
                    else if let journal=d.journal {JournalScreen(journal:journal,accent:accent,active:model.session.active)}
                    else { TrainingScreen(s:model.session,d:d,accent:accent,board:board && !compact) }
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
        .overlay {
            if splash {
                SplashView().transition(.opacity.combined(with:.scale(scale:1.08)))
                    .task { try? await Task.sleep(nanoseconds:900_000_000); withAnimation(.spring(response:0.5,dampingFraction:0.85)) { splash=false } }
            }
        }
        .overlay(alignment:.bottom) {
            if !useV3, let d = model.dashboard, d.view == "home" || d.tab != nil {
                navigation.environment(\.colorScheme,.dark)
            }
        }
        .environment(\.locale,Locale(identifier:"fr_FR"))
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
                Text(verbatim:Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier:"fr_FR")))).textCase(.uppercase).tracking(2).font(.caption.bold()).foregroundStyle(.secondary)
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
                    HStack { Label("\(d.volume) kg",systemImage:"dumbbell.fill"); Spacer(); Label("\(d.flame) semaine\(d.flame > 1 ? "s" : "") de suite",systemImage:"flame.fill").foregroundStyle(accent) }.font(.subheadline.bold())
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
                                Text(verbatim:Date(timeIntervalSince1970:item.at/1000).formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier:"fr_FR")))).font(.caption).foregroundStyle(.secondary)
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
                                Text(verbatim:date.formatted(.dateTime.weekday(.abbreviated).day().locale(Locale(identifier:"fr_FR"))))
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
            }.frame(height:60).padding(.horizontal,6)
                .background(.ultraThinMaterial.opacity(0.9),in:Capsule())
                .background(Color.white.opacity(0.05),in:Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.14),lineWidth:1))
                .shadow(color:.black.opacity(0.35),radius:18,y:8)
                .padding(.horizontal,14).padding(.bottom,4)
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
    let board:Bool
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
                    if board,let info=d.training,let plan=s.current,plan.ex.indices.contains(i) {
                        SeriesBoard(state:s,info:info,exercise:plan.ex[i],index:i,accent:accent).id(i)
                    } else if s.exDone == true {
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
                    if !board,let plan=s.current,plan.ex.indices.contains(i) {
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
                    HStack { if !board {Button("Ajouter une série"){act("addset")}}; Spacer(); Button("Passer l’exercice"){act("skip")} }.font(.subheadline)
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

private struct LibraryScreen: View {
    let plans:[Dashboard.Template]
    let planned:String
    let active:Bool
    let accent:Color
    private struct Selection:Identifiable { let id:String }
    @State private var browsing=false
    @State private var editing:Selection?
    @State private var filter=""
    private var phone:PhoneUI { .shared }
    private func action(_ op:String,_ id:String=""){
        if op=="open" || op=="new" {editing=Selection(id:id)}
        else {phone.command("model",id,extra:["action":op])}
    }
    private var results:[Dashboard.Template] {
        let list=plans.filter{filter.isEmpty || ($0.name+" "+$0.muscles).localizedStandardContains(filter)}
        return list.filter{$0.id==planned}+list.filter{$0.id != planned}
    }
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:14) {
                HStack {
                    Text("Séances").font(.largeTitle.bold())
                    Spacer()
                    Button("+ Modèle"){action("new")}
                }
                HStack {
                    Text("Mes modèles").padding(10).background(.white.opacity(0.16),in:Capsule())
                    Spacer()
                    Button("Calendrier"){phone.command("calendar")}
                    Spacer()
                    Button("Exercices"){browsing=true}
                }.font(.subheadline.bold()).minimumScaleFactor(0.75)
                TextField("Modèle ou muscle",text:$filter).textFieldStyle(.roundedBorder)
                if active { Button("Reprendre ma séance"){phone.command("view","workout")}.buttonStyle(.borderedProminent).foregroundStyle(.black) }
                if results.isEmpty { Text("Aucun modèle trouvé").foregroundStyle(.secondary) }
                ForEach(results) { plan in
                    VStack(alignment:.leading,spacing:10) {
                        if planned==plan.id { Text("AUJOURD’HUI").font(.caption.bold()).tracking(1).foregroundStyle(accent) }
                        Button {action("open",plan.id)} label:{
                            HStack(spacing:12) {
                                MusclePicture(groups:plan.muscles).frame(width:78,height:88)
                                VStack(alignment:.leading,spacing:6) {
                                Text(plan.name).font(.title2.bold())
                                Text("\(plan.count) exercices · \(plan.sets) séries · ≈ \(plan.minutes) min").font(.subheadline)
                                if !plan.muscles.isEmpty {Text(plan.muscles).font(.footnote).foregroundStyle(.secondary)}
                                }
                            }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider()
                        HStack {
                            Button("Modifier"){action("open",plan.id)}
                            Spacer()
                            Button("Planifier"){action("schedule",plan.id)}
                            if !active && plan.count>0 {
                                Spacer()
                                Button("Lancer"){phone.command("start",plan.id)}
                                    .buttonStyle(.borderedProminent).foregroundStyle(.black).buttonBorderShape(.capsule)
                            }
                        }.font(.subheadline.bold()).frame(minHeight:44)
                    }.panel().background(planned==plan.id ? accent.opacity(0.11) : .clear,in:RoundedRectangle(cornerRadius:23))
                }
                Button("Créer un programme personnalisé"){action("generate")}
                Button("Ancienne vue et options avancées"){phone.command("classic")}

            }.padding(16).padding(.bottom,84)
        }.scrollDismissesKeyboard(.interactively)
        .sheet(isPresented:$browsing){ ExerciseBrowser().preferredColorScheme(.dark).tint(accent) }
        .sheet(item:$editing){ selection in TemplateEditor(id:selection.id,accent:accent).preferredColorScheme(.dark).tint(accent) }
    }
}

private struct JournalScreen:View {
    let journal:Dashboard.Journal
    let accent:Color
    let active:Bool
    @State private var query=""
    @State private var weeks=4
    @State private var metric=0
    private var phone:PhoneUI { .shared }
    private var rows:[Dashboard.Entry] { journal.entries.filter{query.isEmpty || $0.name.localizedStandardContains(query)} }
    private struct Bucket:Identifiable { let id:Date;let value:Double }
    private var buckets:[Bucket] {
        var calendar=Calendar.current
        calendar.firstWeekday=2
        let now=Date.now
        let monday=calendar.dateInterval(of:.weekOfYear,for:now)?.start ?? now
        return (0..<weeks).reversed().map { index in
            let start=calendar.date(byAdding:.weekOfYear,value: -index,to:monday) ?? monday
            let end=calendar.date(byAdding:.weekOfYear,value:1,to:start) ?? now
            let value=journal.entries.reduce(0.0){ result,item in
                let t=Date(timeIntervalSince1970:item.at/1000)
                guard t>=start && t<end else{return result}
                return result + (metric==0 ? Double(item.volume) : metric==1 ? 1 : item.km)
            }
            return Bucket(id:start,value:value)
        }
    }
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:16) {
                HStack {
                    Text("Progrès").font(.largeTitle.bold())
                    Spacer()
                    Button("Historique"){phone.command("section","history")}
                }
                if active {Button("Reprendre ma séance"){phone.command("view","workout")}}
                HStack {
                    Text("Journal").padding(10).background(.white.opacity(0.16),in:Capsule())
                    Spacer()
                    Button("Performances"){phone.command("section","chiffres")}
                    Spacer()
                    Button("Corps"){phone.command("section","body")}
                }.font(.subheadline.bold())
                chart
                HStack {
                    Button("Calendrier"){phone.command("section","cal")}
                    Spacer()
                    Button("Bilan du mois"){phone.command("section","month")}
                }
                Button("Journal détaillé, défis et records"){phone.command("classic")}
                if !journal.recovery.isEmpty {
                    VStack(alignment:.leading,spacing:10){
                        Text("Muscles sollicités · 72 h").font(.headline)
                        ForEach(journal.recovery,id:\.name){ item in
                            HStack {
                                Text(item.name); Spacer()
                                Text("\(item.sets) sér. · "+(item.hours==0 ? "moins de 1 h" : "il y a \(item.hours) h")).foregroundStyle(.secondary)
                            }.font(.subheadline)
                        }
                        Text("Temps écoulé depuis le dernier effort enregistré. La récupération dépend aussi de tes sensations.").font(.caption).foregroundStyle(.secondary)
                    }.panel()
                }
                if !journal.review.isEmpty {
                    DisclosureGroup("Bilan de la dernière séance de muscu") {
                        ForEach(journal.review.indices,id:\.self) { i in
                            let item=journal.review[i]
                            VStack(alignment:.leading){ Text(item.n).bold();Text(item.hint).font(.subheadline).foregroundStyle(.secondary) }
                                .frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,6)
                        }
                    }.panel()
                }
                TextField("Rechercher par nom",text:$query).textFieldStyle(.roundedBorder)
                if rows.isEmpty {Text("Aucune séance à afficher").foregroundStyle(.secondary)}
                ForEach(rows,id:\.id){ item in
                    Button {phone.command("detail",item.id)} label:{
                        HStack {
                            VStack(alignment:.leading){
                                Text(item.name).bold()
                                Text(verbatim:Date(timeIntervalSince1970:item.at/1000).formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier:"fr_FR")))).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(item.km>0 ? item.km.formatted()+" km" : "\(item.volume) kg")
                            Image(systemName:"chevron.right").foregroundStyle(accent)
                        }.panel()
                    }.buttonStyle(.plain)
                }
            }.padding(16).padding(.bottom,84)
        }.scrollDismissesKeyboard(.interactively)
    }
    private var chart:some View {
        let values=buckets
        let unit=["kg","séances","km"][metric]
        return VStack(alignment:.leading,spacing:14) {
            Picker("Indicateur",selection:$metric){Text("Volume").tag(0);Text("Séances").tag(1);Text("Distance").tag(2)}.pickerStyle(.segmented)
            HStack {
                Text(values.reduce(0){$0+$1.value}.formatted(.number.precision(.fractionLength(0...1)))+" "+unit).font(.title2.bold())
                Spacer()
                Picker("Période",selection:$weeks){ForEach([4,8,12],id:\.self){Text("\($0) sem.").tag($0)}}
            }
            Chart(values){ item in
                BarMark(x:.value("Semaine",item.id,unit:.day),y:.value(unit,item.value))
                    .foregroundStyle(accent).cornerRadius(4)
            }.chartXAxis{AxisMarks(values:values.enumerated().compactMap{$0.offset % max(1,weeks/4)==0 ? $0.element.id : nil}){_ in AxisValueLabel(format:.dateTime.day().month())}}
            .frame(height:145)
        }.panel()
    }
}

private struct SeriesBoard:View {
    let state:WorkoutState
    let info:Dashboard.Training
    let exercise:WristExercise
    let index:Int
    let accent:Color
    @State private var note=""
    private func send(_ op:String,_ value:String="",row:Int=0){
        PhoneUI.shared.command(op,value,extra:["id":state.workoutID ?? "","index":index,"row":row,"name":exercise.n])
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            MusclePicture(groups:info.muscle,exercise:exercise.id).frame(height:104).frame(maxWidth:.infinity)
            Text("\(info.muscle) · \(exercise.sets.count) × \(exercise.reps) · repos \(Int(exercise.rest)) s")
                .font(.subheadline).foregroundStyle(.secondary)
            if info.deload {Text("Semaine de décharge").foregroundStyle(accent)}
            if !info.hint.isEmpty { Text(info.hint).font(.subheadline).panel() }
            if !info.guide.isEmpty {DisclosureGroup("Consignes"){Text(info.guide).font(.subheadline)}}
            Button("Démonstration, guide et aide aux charges"){send("classic")}.font(.subheadline)
            ForEach(exercise.sets.indices,id:\.self) { j in
                let row=exercise.sets[j]
                SeriesLine(state:state,index:index,j:j,row:row,exercise:exercise.n,accent:accent,drops:info.drops.indices.contains(j) ? info.drops[j] : [])
                    .id("\(state.workoutID ?? "")-\(index)-\(exercise.n)-\(j)-\(row.ok)-\(row.ok ? row.kg : "")-\(row.ok ? row.r : "")-\(row.t)")
            }
            HStack {
                Button("+ Série"){send("addset")}
                Spacer()
                Button("+ Exercice"){send("addex")}
            }.frame(minHeight:44)
            DisclosureGroup("Techniques et superset") {
                ForEach(info.techniques,id:\.self){ method in
                    Button {send("tech",method)} label:{
                        HStack {Text(method);Spacer();if info.tech.contains(method){Image(systemName:"checkmark")}}.frame(minHeight:40)
                    }
                }
                if info.techniques.count<10 {Button("Toutes les techniques"){send("techmore")}}
                if index+1<(state.exCount ?? 0) {
                    Button(info.paired ? "Modifier le superset":"Superset avec le suivant"){send("superset")}
                }
            }.panel()
            TextField("Notes de séance",text:$note,axis:.vertical).textFieldStyle(.roundedBorder)
                .onAppear{note=info.note}.onChange(of:note){_,text in if text != info.note {send("note",text)}}
        }
    }
}

private struct SeriesLine:View {
    let state:WorkoutState
    let index,j:Int
    let row:WristSet
    let exercise:String
    let accent:Color
    @State private var kg=""
    @State private var reps=""
    let drops:[Dashboard.Drop]
    @State private var editingDrops=false
    @State private var removing=false
    private var load:String {kg.replacingOccurrences(of:",",with:".")}
    private var valid:Bool {(0...5000).contains(Double(load.isEmpty ? "0" : load) ?? -1) && (1...9999).contains(Int(reps) ?? 0)}
    private func send(_ op:String){
        PhoneUI.shared.command(op,extra:["id":state.workoutID ?? "","index":index,"name":exercise,"row":j,"kg":load,"reps":reps])
    }
    var body:some View {
        let changed=load != row.kg.replacingOccurrences(of:",",with:".") || reps != row.r
        HStack(spacing:6){
            Menu {
                Button("Changer le type de série"){send("stype")}
                if row.ok { Button("Annuler la validation"){send("undo")} }
                Button("Retirer la série",role:.destructive){removing=true}
            } label:{Text("\(j+1)"+row.t.uppercased()).frame(minWidth:32,minHeight:44)}
            HStack(spacing:2){
                TextField("—",text:Binding(get:{kg},set:{kg=$0; if !row.ok {send("draftField")}})).keyboardType(.decimalPad).accessibilityLabel("Charge série \(j+1)")
                Text("kg").font(.caption2)
            }.padding(9).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
            HStack(spacing:2){
                TextField("—",text:Binding(get:{reps},set:{reps=$0; if !row.ok {send("draftField")}})).keyboardType(.numberPad).accessibilityLabel("Répétitions série \(j+1)")
                Text("rép.").font(.caption2)
            }.padding(9).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
            Button { send(row.ok ? "edit":"validate") } label:{
                Image(systemName:row.ok && changed ? "square.and.arrow.down":"checkmark")
                    .frame(width:44,height:44).foregroundStyle(.black)
                    .background(row.ok && !changed ? Color.mint:accent,in:Circle())
            }.disabled(!valid || (row.ok && !changed))
                .accessibilityLabel(row.ok ? "Enregistrer la correction":"Valider la série")
        }.monospacedDigit().font(.headline)
        .background((state.setIndex==j+1 && !row.ok ? accent.opacity(0.12):Color.clear),in:RoundedRectangle(cornerRadius:16))
        .onAppear{kg=row.kg;reps=row.r}
        .confirmationDialog("Retirer cette série ?",isPresented:$removing,titleVisibility:.visible){
            Button("Retirer",role:.destructive){send("delset")}
        }
        if row.t=="d" {
            Button("Paliers · "+drops.map{$0.kg+" kg × "+$0.r}.joined(separator:" / ")){editingDrops=true}
                .font(.footnote)
                .sheet(isPresented:$editingDrops){
                    DropEditor(values:drops){ values in
                        PhoneUI.shared.command("drops",extra:["id":state.workoutID ?? "","index":index,"row":j,"name":exercise,"drops":values])
                    }
                }
        }
    }
}

private struct TemplateDraft:Codable {
    struct Row:Codable {
        var key:String
        let muscle,equipment:String
        let source:Int
        let id,name:String
        var sets:Int
        var reps:String
        var rest:Int
    }
    let revision:String
    var name,sub:String
    var rows:[Row]
    var library:[Row]
    var action:String?
}

private struct TemplateEditor:View {
    let id:String
    let accent:Color
    @Environment(\.dismiss) private var dismiss
    @State private var draft=TemplateDraft(revision:"",name:"",sub:"",rows:[],library:[])
    @State private var busy=false
    @State private var error=""

    @State private var deleting=false
    private var valid:Bool {
        !busy && !draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        draft.rows.allSatisfy{!$0.reps.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
    }
    @MainActor private func request(_ action:String?) async {
        busy=true
        defer{busy=false}
        do {
            let web=NativeBridge.shared.webView
            if let action {
                var copy=draft
                copy.library=[]
                copy.action=action
                if action=="copy" {copy.name+=" (copie)"}
                let json=String(decoding:try JSONEncoder().encode(copy),as:UTF8.self)
                let ok=try await web.callAsyncJavaScript("return window.CARNET_NATIVE.templateEditor(id,JSON.parse(json))",arguments:["id":id,"json":json],in:nil,contentWorld:.page)
                guard ok as? Bool == true else {error="Le modèle a changé. Ferme cette fiche puis rouvre-la avant de modifier.";return}
                dismiss()
            } else {
                let raw=try await web.callAsyncJavaScript("return window.CARNET_NATIVE.templateEditor(id)",arguments:["id":id],in:nil,contentWorld:.page)
                guard let text=raw as? String else {error="Modèle indisponible.";return}
                draft=try JSONDecoder().decode(TemplateDraft.self,from:Data(text.utf8))
            }
        } catch { self.error="Impossible de charger ou d’enregistrer ce modèle." }
    }
    var body:some View {
        NavigationStack {
            List {
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
                if draft.revision.isEmpty { if error.isEmpty {ProgressView()} }
                else {
                    Section {
                        HStack(spacing:14){
                            MusclePicture(groups:groups).frame(width:93,height:106)
                            VStack(alignment:.leading,spacing:8){
                                TextField("Nom du modèle",text:$draft.name).font(.title2.bold())
                                TextField("Description",text:$draft.sub,axis:.vertical).font(.subheadline)
                                Text("\(draft.rows.count) exercices · \(total) séries").font(.footnote.bold()).foregroundStyle(accent)
                            }
                        }.padding(.vertical,8)
                        if !groups.isEmpty {Text(groups).font(.footnote).foregroundStyle(.secondary)}
                    }.listRowBackground(accent.opacity(0.10))
                    Section {
                        NavigationLink(destination:library){Label("Ajouter un exercice",systemImage:"plus.circle.fill").foregroundStyle(accent).font(.headline)}
                    }.listRowBackground(Color.white.opacity(0.075))
                    Section("Exercices"){
                        ForEach($draft.rows,id:\.key){ $item in
                            DisclosureGroup {
                                Stepper("\(item.sets) séries",value:$item.sets,in:1...max(12,item.sets))
                                TextField("Répétitions",text:$item.reps).accessibilityLabel("Répétitions")
                                Stepper("Repos · \(item.rest) s",value:$item.rest,in:0...max(600,item.rest),step:15)
                            } label:{
                                HStack(spacing:12) {
                                    MusclePicture(groups:item.muscle,exercise:item.id).frame(width:60,height:72)
                                    VStack(alignment:.leading,spacing:5){
                                        Text(item.muscle+" · "+item.equipment).font(.caption).foregroundStyle(accent)
                                        Text(item.name).foregroundStyle(.white).font(.headline)
                                        Text("\(item.sets) × \(item.reps) · \(item.rest) s de repos").font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }.padding(.vertical,5)
                            }.listRowBackground(Color.white.opacity(0.065))
                        }.onDelete{draft.rows.remove(atOffsets:$0)}.onMove{draft.rows.move(fromOffsets:$0,toOffset:$1)}

                    }
                    if !id.isEmpty {
                        Button("Dupliquer"){Task{await request("copy")}}.disabled(!valid)
                        Button("Supprimer le modèle",role:.destructive){deleting=true}
                    }
                }
            }.scrollContentBackground(.hidden).background(studioBackground).navigationTitle(id.isEmpty ? "Nouveau modèle":"Modifier").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Annuler"){dismiss()}.disabled(busy)}
                ToolbarItem(placement:.primaryAction){EditButton()}
                ToolbarItem(placement:.confirmationAction){Button("Enregistrer"){Task{await request("save")}}.disabled(!valid)}
            }.task{await request(nil)}
            .confirmationDialog("Supprimer aussi ses créneaux planifiés ?",isPresented:$deleting,titleVisibility:.visible){
                Button("Supprimer",role:.destructive){Task{await request("delete")}}
            }
        }.interactiveDismissDisabled(busy)
    }
    private var groups:String { Set(draft.rows.map(\.muscle).filter{!$0.isEmpty}).sorted().joined(separator:" · ") }
    private var total:Int { draft.rows.reduce(0){$0+$1.sets} }
    private var library:some View {
        ExerciseGrid(items:draft.library,selected:draft.rows.map(\.id),adding:true){ item in
            var row=item
            row.key=UUID().uuidString
            withAnimation {draft.rows.append(row)}
        }
    }
}

private struct DropEditor:View {
    @State var values:[Dashboard.Drop]
    let save:([[String:String]])->Void
    @Environment(\.dismiss) private var dismiss
    private var valid:Bool {
        values.allSatisfy{ item in
            (0...5000).contains(Double(item.kg.replacingOccurrences(of:",",with:".")) ?? -1)
            && (1...9999).contains(Int(item.r) ?? 0)
        }
    }
    var body:some View {
        NavigationStack {
            List {
                ForEach(values.indices,id:\.self) { i in
                    HStack {
                        Text("\(i+1)")
                        TextField("kg",text:$values[i].kg).keyboardType(.decimalPad)
                        TextField("Rép.",text:$values[i].r).keyboardType(.numberPad)
                    }
                }.onDelete{values.remove(atOffsets:$0)}
                Button("Ajouter un palier"){values.append(.init(kg:"",r:""))}
            }.navigationTitle("Paliers dégressifs").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Annuler"){dismiss()}}
                ToolbarItem(placement:.confirmationAction){
                    Button("Enregistrer"){
                        save(values.map{["kg":$0.kg.replacingOccurrences(of:",",with:"."),"r":$0.r]})
                        dismiss()
                    }.disabled(!valid)
                }
            }
        }
    }
}

private struct MusclePicture:View {
    let groups:String
    var exercise=""
    @AppStorage("finishStyle") private var theme=0
    @State private var image:UIImage?
    private static let cache=NSCache<NSString,UIImage>()
    private var key:String {"\(theme)-\(groups)-\(exercise)"}
    var body:some View {
        ZStack {
            if let image { Image(uiImage:image).resizable().scaledToFit() }
            else {Image(systemName:"dumbbell.fill").foregroundStyle(.secondary)}
        }.clipShape(RoundedRectangle(cornerRadius:12)).accessibilityHidden(true)
        .task(id:key){
            let name=key as NSString
            image=Self.cache.object(forKey:name)
            if image != nil {return}
            let colors=["#ff7137","#62e1c9","#ffd54a"]
            let args:[String:Any]=["id":exercise,"groups":groups.components(separatedBy:" · "),"color":colors[theme]]
            let raw=try? await NativeBridge.shared.webView.callAsyncJavaScript("return await window.CARNET_NATIVE.thumbnail(id,groups,color)",arguments:args,in:nil,contentWorld:.page)
            guard !Task.isCancelled,let string=raw as? String,let data=Data(base64Encoded:string),let result=UIImage(data:data) else{return}
            if exercise.isEmpty {Self.cache.setObject(result,forKey:name)}
            image=result
        }
    }
}

private struct ExerciseGrid:View {
    let items:[TemplateDraft.Row]
    let selected:[String]
    let adding:Bool
    let choose:(TemplateDraft.Row)->Void
    @State private var query=""
    @State private var muscle=""
    @State private var gear=""
    private var results:[TemplateDraft.Row] {
        items.filter { row in
            (muscle.isEmpty || muscle==row.muscle) && (gear.isEmpty || gear==row.equipment) &&
            (query.isEmpty || (row.name+" "+row.muscle+" "+row.equipment).localizedStandardContains(query))
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14){
                TextField("Nom, muscle ou matériel",text:$query).textFieldStyle(.roundedBorder)
                ScrollView(.horizontal,showsIndicators:false){
                    HStack {
                        ForEach([""]+Set(items.map(\.muscle).filter{!$0.isEmpty}).sorted(),id:\.self){ group in
                            Button {withAnimation{muscle=group}} label:{
                                VStack {
                                    MusclePicture(groups:group).frame(width:58,height:62)
                                    Text(group.isEmpty ? "Tous":group).font(.caption.bold())
                                }.padding(9).background(muscle==group ? studioColor.opacity(0.18):Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:16))
                            }.foregroundStyle(muscle==group ? studioColor:Color.white)
                        }
                    }
                }
                HStack{
                    Text("\(results.count) exercices").font(.headline)
                    Spacer()
                    Picker("Matériel",selection:$gear){
                        Text("Tout matériel").tag("")
                        ForEach(Set(items.map(\.equipment)).sorted(),id:\.self){Text($0).tag($0)}
                    }
                }
                if results.isEmpty {Button("Effacer les filtres"){gear="";muscle="";query=""}}
                LazyVGrid(columns:[GridItem(.adaptive(minimum:148),spacing:12)],spacing:12){
                    ForEach(results,id:\.id){ item in
                        Button {choose(item)} label:{
                            VStack(alignment:.leading,spacing:8){
                                MusclePicture(groups:item.muscle,exercise:item.id).frame(height:110).frame(maxWidth:.infinity)
                                    .overlay(alignment:.topTrailing){
                                        Image(systemName:adding ? (selected.contains(item.id) ? "checkmark.circle.fill":"plus.circle.fill"):"arrow.up.right.circle")
                                            .foregroundStyle(studioColor).font(.title2)
                                    }
                                Text(item.name).font(.subheadline.bold()).fixedSize(horizontal:false,vertical:true)
                                Text(item.muscle+" · "+item.equipment).font(.caption).foregroundStyle(.secondary)
                            }.frame(maxWidth:.infinity,alignment:.leading).padding(12)
                                .background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:19))
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(16)
        }.scrollDismissesKeyboard(.interactively)
        .navigationTitle(adding ? "Exercices · \(selected.count)":"Exercices")
        .navigationBarTitleDisplayMode(.inline)
        .background(studioBackground)
    }
}

private var studioColor:Color {
    [Color(red:1,green:0.44,blue:0.21),.mint,.yellow][UserDefaults.standard.integer(forKey:"finishStyle")]
}
private var studioBackground:some View {
    LinearGradient(colors:[studioColor.opacity(0.12),.black],startPoint:.topLeading,endPoint:.bottomTrailing)
        .background(.black).ignoresSafeArea()
}

private struct ExerciseBrowser:View {
    @Environment(\.dismiss) private var dismiss
    @State private var rows:[TemplateDraft.Row]?
    @State private var failed=false
    var body:some View {
        NavigationStack {
            Group {
                if let rows {
                    ExerciseGrid(items:rows,selected:[],adding:false){row in
                        dismiss()
                        PhoneUI.shared.command("exercise",row.id)
                    }
                } else if failed {Text("Bibliothèque indisponible")}
                else {ProgressView()}
            }.toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Fermer"){dismiss()}}
                ToolbarItem(placement:.primaryAction){Button("Vue complète"){
                    dismiss()
                    PhoneUI.shared.command("section","exos")
                }}
            }.task {
                do {
                    let raw=try await NativeBridge.shared.webView.callAsyncJavaScript("return window.CARNET_NATIVE.templateEditor('')",arguments:[:],in:nil,contentWorld:.page)
                    guard let text=raw as? String else {failed=true;return}
                    rows=try JSONDecoder().decode(TemplateDraft.self,from:Data(text.utf8)).library
                } catch {failed=true}
            }
        }
    }
}

private struct StudioPage:View {
    let page:Dashboard.Page
    let accent:Color
    let active:Bool
    @State private var query=""
    private var phone:PhoneUI { .shared }
    private func tap(_ token:String){phone.command("pageTap",token)}
    private func run(_ row:Dashboard.Item){
        if let route=row.route {
            if route.hasPrefix("start:"){phone.command("start",String(route.dropFirst(6)))}
            else if route=="preferences" {phone.openSettings=true}
            else {phone.command("settings",route)}
        } else if let token=row.token {tap(token)}
    }
    private var visible:[Int]{
        page.blocks.indices.filter{query.isEmpty || (page.blocks[$0].keywords ?? "").localizedStandardContains(query)}
    }
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:16){
                HStack {
                    if !page.back.isEmpty {
                        Button {if page.back=="close"{phone.command("closeForm")}else{phone.command("view",page.back)}} label:{
                            Label(["close":"Annuler","me":"Moi","tools":"Outils","progress":"Progrès","program":"Séances"][page.back] ?? "Retour",systemImage:"chevron.left")
                        }
                    }
                    Spacer()
                    Button("Vue complète"){phone.command("classic")}
                }.font(.subheadline.bold()).frame(minHeight:40)
                Text(page.title).font(.largeTitle.bold()).fixedSize(horizontal:false,vertical:true)
                if let message=page.message,!message.isEmpty {Text(message).foregroundStyle(accent)}
                if active && page.back != "close" {Button("Reprendre ma séance"){phone.command("view","workout")}.buttonStyle(.bordered)}
                if page.key=="monthly" || page.key=="planningMonth" {Text("Les points signalent les jours d’entraînement.").font(.caption).foregroundStyle(.secondary)}
                if page.search {
                    TextField("Séance, exercice ou date",text:$query).textFieldStyle(.roundedBorder)
                    Text("\(visible.count) résultat(s)").font(.caption).foregroundStyle(.secondary)
                }
                ForEach(visible,id:\.self){ i in
                    section(page.blocks[i])
                }
            }.padding(.horizontal,16).padding(.bottom,94)
        }.scrollDismissesKeyboard(.interactively)
    }
    private func section(_ block:Dashboard.Block)->some View {
        VStack(alignment:.leading,spacing:10) {
            if !block.name.isEmpty {Text(block.name).font(.headline).foregroundStyle(.secondary)}
            VStack(alignment:.leading,spacing:0) {
                if block.rows.first?.style=="day" {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:7),spacing:5){
                        ForEach(0..<7,id:\.self){i in Text(["L","M","M","J","V","S","D"][i]).font(.caption.bold()).foregroundStyle(.secondary)}
                        ForEach(block.rows.indices,id:\.self){j in
                            let day=block.rows[j]
                            Button {run(day)} label:{
                                VStack(spacing:3){
                                    Text(day.name).font(.subheadline.monospacedDigit())
                                    Circle().fill(day.icon=="circle.fill" ? accent:Color.clear).frame(width:5,height:5)
                                }.frame(maxWidth:.infinity,minHeight:39)
                                    .background(day.selected==true ? accent.opacity(0.25):Color.clear,in:RoundedRectangle(cornerRadius:10))
                            }.buttonStyle(.plain)
                        }
                    }
                } else {
                ForEach(block.rows.indices,id:\.self){ j in
                    if j>0 {Divider().padding(.vertical,4)}
                    line(block.rows[j])
                }
                }
            }.panel()
        }
    }
    @ViewBuilder private func line(_ row:Dashboard.Item)->some View {
        if row.style=="step",let minus=row.minus,let plus=row.plus {
            HStack {
                Button {tap(minus)} label:{Image(systemName:"minus").frame(width:44,height:44)}.accessibilityLabel("Diminuer "+row.name)
                Spacer()
                VStack { Text(row.name).font(.caption).foregroundStyle(.secondary)
                    Text(row.detail ?? "").font(.title2.bold()).monospacedDigit() }
                Spacer()
                Button {tap(plus)} label:{Image(systemName:"plus").frame(width:44,height:44)}.accessibilityLabel("Augmenter "+row.name)
            }
        } else if row.style=="timer" {
            VStack {
                Text(row.name).font(.system(size:52,weight:.bold,design:.rounded)).foregroundStyle(accent).monospacedDigit()
                Text(row.detail ?? "").font(.subheadline)
            }.frame(maxWidth:.infinity)
        } else if let choices=row.choices,let token=row.token {
            Picker(row.name,selection:Binding(get:{row.value ?? ""},set:{phone.command("pageInput",token,extra:["text":$0])})){
                ForEach(choices.indices,id:\.self){i in Text(choices[i].name).tag(choices[i].value)}
            }
        } else if let token=row.token,row.style=="date" || row.style=="datetime-local" {
            LocalDateField(token:token,label:row.name,initial:row.value ?? "",time:row.style=="datetime-local")
        } else if row.style=="input",let token=row.token {
            StudioTextField(token:token,label:row.name,initial:row.value ?? "").id(token)
        } else if row.route != nil || row.token != nil {
            Button {run(row)} label:{
                HStack(spacing:12) {
                    if let image=row.icon,!image.isEmpty {Image(systemName:image).foregroundStyle(accent).frame(width:26)}
                    caption(row)
                    Spacer(minLength:4)
                    Image(systemName:row.selected==true ? "checkmark.circle.fill":"chevron.right")
                        .foregroundStyle(row.selected==true ? accent:Color.secondary).font(.footnote)
                }.frame(minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.plain).foregroundStyle(row.style=="danger" ? Color.red:row.selected==true ? accent:.white).disabled(row.disabled==true)
        } else {
            if let id=row.exercise {MusclePicture(groups:row.muscle ?? "",exercise:id).frame(height:175).frame(maxWidth:.infinity)}
            HStack {
                if let icon=row.icon,!icon.isEmpty { Image(systemName:icon).foregroundStyle(accent) }
                caption(row)
            }.padding(.vertical,5)
            if let points=row.points,points.count>1 {
                Chart(points.indices,id:\.self){ i in
                    LineMark(x:.value("Relevé",i),y:.value(row.name,points[i])).foregroundStyle(accent)
                }.chartXAxis(.hidden).chartYScale(domain:.automatic(includesZero:false)).frame(height:140)
            }
        }
    }
    private func caption(_ row:Dashboard.Item)->some View {
        VStack(alignment:.leading,spacing:5){
            Text(row.name).font(.headline)
            if let detail=row.detail,!detail.isEmpty { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
        }.fixedSize(horizontal:false,vertical:true)
    }
}

private struct StudioTextField:View {
    let token,label,initial:String
    @State private var value=""
    @FocusState private var focus:Bool
    var body:some View {
        VStack(alignment:.leading){
            Text(label).font(.subheadline.bold())
            TextField(label,text:$value,axis:.vertical).focused($focus).lineLimit(2...8).textFieldStyle(.roundedBorder)
                .onChange(of:value){_,v in if focus {PhoneUI.shared.command("pageInput",token,extra:["text":v])}}
                .onAppear{value=initial}
                .onChange(of:initial){_,v in if !focus {value=v}}
        }
    }
}

private struct AccountLogin:View {
    let status:Dashboard.Login
    @State private var username=""
    @State private var password=""
    @State private var failure=false
    @State private var sending=false
    private func submit(){
        guard !sending && !status.busy else{return}
        sending=true
        failure=false
        Task { @MainActor in
            defer {sending=false}
            do {
                let script="""
                const login=document.querySelector('[data-au=login]');
                if (!login || login.disabled) return false;
                document.getElementById('au-u').value=username;
                document.getElementById('au-p').value=password;
                login.click();
                return true;
                """
                let ok=try await NativeBridge.shared.webView.callAsyncJavaScript(script,arguments:["username":username,"password":password],in:nil,contentWorld:.page)
                failure=ok as? Bool != true
                password=""
            } catch { failure=true }
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:22){
                Label("Carnet",systemImage:"flame.fill").font(.title2.bold()).foregroundStyle(studioColor)
                Text("Connexion").font(.largeTitle.bold())
                VStack(alignment:.leading,spacing:16){
                    TextField("Pseudo",text:$username).textContentType(.username).autocorrectionDisabled().textInputAutocapitalization(.never)
                    Divider()
                    SecureField("Mot de passe",text:$password).textContentType(.password).onSubmit{submit()}
                }.panel()
                if !status.error.isEmpty {Text(status.error).foregroundStyle(.red)}
                if failure {Text("Connexion indisponible. Réessaie dans la vue complète.")}
                Button {submit()} label:{
                    Text(status.busy || sending ? "Connexion…":"Me connecter").font(.headline).frame(maxWidth:.infinity).padding(.vertical,8)
                }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).foregroundStyle(.black)
                    .disabled(status.busy || sending || username.isEmpty || password.isEmpty)
                Button("Inscription et aide à la connexion"){PhoneUI.shared.command("loginView","classic")}.disabled(status.busy)
                if status.local {Button("Continuer sans compte"){PhoneUI.shared.command("loginView","local")}.disabled(status.busy)}
            }.padding(20)
        }
    }
}

private struct LocalDateField:View {
    let token,label,initial:String
    let time:Bool
    private var formatter:DateFormatter {
        let f=DateFormatter()
        f.locale=Locale(identifier:"en_US_POSIX")
        f.dateFormat=time ? (initial.count>16 ? "yyyy-MM-dd'T'HH:mm:ss":"yyyy-MM-dd'T'HH:mm"):"yyyy-MM-dd"
        return f
    }
    var body:some View {
        DatePicker(label,selection:Binding(get:{formatter.date(from:initial) ?? Date()},set:{
            PhoneUI.shared.command("pageInput",token,extra:["text":formatter.string(from:$0)])
        }),displayedComponents:time ? [.date,.hourAndMinute]:[.date])
    }
}


/// Écran d'ouverture : même fond et même logo que l'écran de lancement d'iOS, puis le logo « respire » avant de s'effacer.
struct SplashView: View {
    @State private var beat=false
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(red:1,green:0.62,blue:0.33),Color(red:1,green:0.4,blue:0.22),Color(red:0.86,green:0.12,blue:0.24)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Image("LaunchLogo").scaleEffect(beat ? 1.06 : 1)
                .animation(.easeInOut(duration:0.45).repeatForever(autoreverses:true),value:beat)
        }.ignoresSafeArea().onAppear { beat=true }
    }
}
