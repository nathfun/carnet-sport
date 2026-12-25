import SwiftUI
import EventKit
import MediaPlayer
import UserNotifications
import AppIntents

struct LaunchWorkout: AppIntent {
    static var title: LocalizedStringResource = "Lancer ma séance"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        PhoneUI.shared.launch()
        return .result()
    }
}
/// Attend que l'app (et sa page web) soit prête, au plus 10 s.
@MainActor func waitForApp() async -> Bool {
    for _ in 0..<50 {
        if let d = PhoneUI.shared.dashboard, d.view != "auth" { return true }
        try? await Task.sleep(nanoseconds: 200_000_000)
    }
    return false
}

struct AddWeight: AppIntent {
    static var title: LocalizedStringResource = "Ajouter une pesée"
    static var description = IntentDescription("Note ton poids du jour dans l'app.")
    static var openAppWhenRun = true
    @Parameter(title: "Poids (kg)", inclusiveRange: (30, 250), requestValueDialog: "Combien pèses-tu, en kilos ?")
    var kg: Double
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard await waitForApp() else { return .result(dialog: "L'app n'est pas prête, réessaie dans un instant.") }
        PhoneUI.shared.command("meas", "", extra: ["t": Date().timeIntervalSince1970 * 1000, "kg": (kg * 10).rounded() / 10])
        return .result(dialog: "C'est noté : \(Fmt.num(kg)) kg.")
    }
}

struct TodaySession: AppIntent {
    static var title: LocalizedStringResource = "Ma séance du jour"
    static var description = IntentDescription("Te dit ce qui est prévu aujourd'hui.")
    static var openAppWhenRun = false
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let ud = UserDefaults.standard
        let p = (ud.string(forKey: "siri.planned") ?? "").split(separator: "|").map(String.init)
        if p.count == 3 { return .result(dialog: "Aujourd'hui : \(p[0]), \(p[1]) exercices, environ \(p[2]) minutes. Dis « Lance ma séance » avec le nom de l'app pour commencer.") }
        let s = ud.integer(forKey: "siri.sessions"), g = max(1, ud.integer(forKey: "siri.goal"))
        return .result(dialog: "Rien de prévu aujourd'hui : jour de repos. Tu en es à \(s) séance\(s > 1 ? "s" : "") sur \(g) cette semaine.")
    }
}

struct MyStreak: AppIntent {
    static var title: LocalizedStringResource = "Ma flamme"
    static var description = IntentDescription("Combien de semaines de suite tu tiens ton objectif.")
    static var openAppWhenRun = false
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let ud = UserDefaults.standard, n = ud.integer(forKey: "siri.flame"), s = ud.integer(forKey: "siri.sessions"), g = max(1, ud.integer(forKey: "siri.goal"))
        let left = max(0, g - s)
        let week = left == 0 ? "Cette semaine est déjà validée" : "Encore \(left) séance\(left > 1 ? "s" : "") cette semaine pour la garder."
        return .result(dialog: n > 0 ? "\(n) semaine\(n > 1 ? "s" : "") de suite. \(week)" : "Ta flamme n'est pas encore allumée. \(week)")
    }
}

/// Valide la série en cours sans ouvrir l'app : le repos part, l'écran verrouillé suit.
struct ValidateSet: AppIntent {
    static var title: LocalizedStringResource = "Valider la série"
    static var description = IntentDescription("Coche la série en cours et lance le repos, sans ouvrir l'app.")
    static var openAppWhenRun = false
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard PhoneUI.shared.session.active else { return .result(dialog: "Aucune séance en cours.") }
        NativeBridge.shared.perform(action: "validate")
        return .result(dialog: "Série validée.")
    }
}

/// Une seule liste de raccourcis par app (bouton Action, Siri, Spotlight) : Apple refuse d'en compiler deux.
struct TrainingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LaunchWorkout(), phrases: ["Lance ma séance avec \(.applicationName)", "Commence ma séance sur \(.applicationName)"], shortTitle: "Lancer ma séance", systemImageName: "dumbbell")
        AppShortcut(intent: ValidateSet(), phrases: ["Valide ma série avec \(.applicationName)", "Série finie sur \(.applicationName)"], shortTitle: "Valider la série", systemImageName: "checkmark.circle")
        AppShortcut(intent: TodaySession(), phrases: ["Ma séance du jour sur \(.applicationName)", "Qu'est-ce que j'ai aujourd'hui sur \(.applicationName)"], shortTitle: "Séance du jour", systemImageName: "calendar")
        AppShortcut(intent: AddWeight(), phrases: ["Ajoute une pesée dans \(.applicationName)", "Note mon poids dans \(.applicationName)"], shortTitle: "Ajouter une pesée", systemImageName: "scalemass")
        AppShortcut(intent: MyStreak(), phrases: ["Ma flamme sur \(.applicationName)", "Combien de semaines de suite sur \(.applicationName)"], shortTitle: "Ma flamme", systemImageName: "flame")
    }
}

struct Connections: View {
    @AppStorage("v3") private var v3=true
    @Binding var theme: Int
    let accent: Color
    let backdrop: LinearGradient
    @Environment(\.dismiss) var dismiss
    @ObservedObject var model = PhoneUI.shared
    @AppStorage("healthAuto") var automatic=false
    @AppStorage("healthWrite") var write=true
    @AppStorage("healthShare") var share=false
    @AppStorage("waterRemind") var water=false
    @AppStorage("photoWeeks") var weeks=0
    @State private var playlists:[MPMediaPlaylist]=[]
    @State private var musicMessage=""
    @State private var message=""
    @State private var routine=false
    private let player=MPMusicPlayerController.systemMusicPlayer

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { routine=true } label: { Label("Configurer ma semaine",systemImage:"calendar") }
                } header: { Text("Entraînement") }
                Section {
                    Button("Autoriser Apple Santé") { Task { await HealthImport.shared.sync(request:true) } }
                    Toggle("Importer automatiquement (sorties et pesées)",isOn:$automatic)
                    if !AppMode.solo { Toggle("Montrer mes nouvelles sorties à mes amis",isOn:$share) }
                    Toggle("Enregistrer mes séances de muscu",isOn:$write)
                    if !model.notice.isEmpty { Text(model.notice).font(.footnote) }
                } header: { Text("Apple Santé") } footer: {
                    Text("Pas besoin d'Apple Watch : tout marche depuis l'iPhone seul. L'app importe tes courses et sorties vélo (avec la carte et le cardio) enregistrées par ta montre ou ton app de sport : Apple Watch, Garmin, Polar, Coros… Elle lit aussi ton poids et ta composition (balance Renpho…) et ajoute tes séances de muscu à tes anneaux.")
                }
                Section("Calendrier · 14 jours") {
                    Button("Ajouter les séances à venir") { Task { await calendar() } }
                    if !message.isEmpty { Text(message).font(.footnote) }
                }
                Section("Musique") {
                    Button("Ouvrir mes playlists Apple Music") {
                        MPMediaLibrary.requestAuthorization { status in DispatchQueue.main.async {
                            if status == .authorized { playlists=MPMediaQuery.playlists().collections as? [MPMediaPlaylist] ?? []; musicMessage=playlists.isEmpty ? "Aucune playlist dans ta bibliothèque." : "" }
                            else { musicMessage="Accès à la musique refusé." }
                        }}
                    }
                    if !musicMessage.isEmpty { Text(musicMessage).font(.footnote) }
                    ForEach(playlists,id:\.persistentID) { p in
                        Button(p.name ?? "Playlist") { player.setQueue(with:p); player.play() }
                    }
                    HStack { Button("Lecture"){player.play()}; Spacer(); Button("Pause"){player.pause()} }.buttonStyle(.borderless)
                }
                Section("Rappels privés") {
                    Toggle("Hydratation à 15 h",isOn:$water).onChange(of:water){ _,v in reminder("water",v ? 1:0,"Pense à boire un peu d’eau.") }
                    Picker("Photo de progrès",selection:$weeks) {
                        Text("Désactivé").tag(0); Text("2 semaines").tag(2); Text("4 semaines").tag(4)
                    }.onChange(of:weeks){ _,v in reminder("photo",v*7,"Prendre ta photo de progrès") }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(backdrop.ignoresSafeArea())
            .environment(\.defaultMinListRowHeight, 48)
            .sheet(isPresented:$routine){ WeeklyRoutine() }.navigationTitle("Apple Santé").navigationBarTitleDisplayMode(.inline).toolbar { Button("OK"){dismiss()} }
        }.tint(accent)
    }
    private func reminder(_ id:String,_ days:Int,_ text:String) {
        let center=UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers:[id])
        guard days>0 else {return}
        let content=UNMutableNotificationContent()
        content.title="Braize"; content.body=text
        let trigger:UNNotificationTrigger = days==1 ? UNCalendarNotificationTrigger(dateMatching:DateComponents(hour:15,minute:0),repeats:true) : UNTimeIntervalNotificationTrigger(timeInterval:Double(days*86400),repeats:true)
        center.add(UNNotificationRequest(identifier:id,content:content,trigger:trigger))
    }
    @MainActor private func calendar() async {
        let store=EKEventStore()
        let slots=(model.dashboard?.agenda ?? []).filter{$0.at>Date().timeIntervalSince1970*1000}
        guard !slots.isEmpty else { message="Aucune séance planifiée à venir."; return }
        do {
            guard try await store.requestWriteOnlyAccessToEvents(),let cal=store.defaultCalendarForNewEvents else {message="Accès au calendrier indisponible.";return}
            var count=0
            for slot in slots {
                let key="scheduled.\(slot.sid).\(slot.at)"
                if UserDefaults.standard.bool(forKey:key) {continue}
                let event=EKEvent(eventStore:store)
                event.title=slot.name; event.calendar=cal
                event.startDate=Date(timeIntervalSince1970:slot.at/1000)
                event.endDate=event.startDate.addingTimeInterval(3600)
                try store.save(event,span:.thisEvent)
                UserDefaults.standard.set(true,forKey:key)
                count+=1
            }
            message="\(count) séance(s) ajoutée(s) · 1 h par séance."
        } catch { message=error.localizedDescription }
    }
}

struct WeeklyRoutine:View {
    @Environment(\.dismiss) private var dismiss
    @State private var days=Set<Int>()
    @State private var hour=18
    @State private var goal="maintien"
    @AppStorage("routineSeen") private var seen=false
    private let names=["Dimanche","Lundi","Mardi","Mercredi","Jeudi","Vendredi","Samedi"]
    var body:some View {
        NavigationStack {
            Form {
                Section("Objectif nutrition") {
                    Picker("Objectif",selection:$goal) {
                        Text("Maintien").tag("maintien"); Text("Prise de masse").tag("prise"); Text("Sèche").tag("perte")
                    }.pickerStyle(.segmented)
                }
                Section("Jours d’entraînement") {
                    ForEach([1,2,3,4,5,6,0],id:\.self) { i in
                        Button {
                            if days.contains(i){days.remove(i)} else {days.insert(i)}
                        } label:{
                            HStack {
                                Text(names[i]); Spacer()
                                if days.contains(i){Image(systemName:"checkmark.circle.fill")}
                            }
                        }
                    }
                    Stepper("Séance à \(hour) h",value:$hour,in:1...23)
                    Text("Rappel à \(hour-1) h · objectif de \(days.count) séance(s) par semaine").font(.footnote)
                }
                Section {
                    Button("Créer ma semaine") {
                        PhoneUI.shared.command("setup",goal,extra:["hour":hour,"days":[1,2,3,4,5,6,0].filter{days.contains($0)}])
                        seen=true;dismiss()
                    }.disabled(days.isEmpty)
                } footer: {
                    Text("Les modèles sont répartis dans leur ordre actuel. Seule la routine créée avec cet assistant est remplacée. Tes autres séances planifiées restent en place.")
                }
            }.navigationTitle("Ma semaine")
                .toolbar { Button("Plus tard") {seen=true;dismiss()} }
        }
    }
}
