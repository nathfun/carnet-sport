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
struct TrainingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent:LaunchWorkout(),phrases:["Lance ma séance avec \(.applicationName)"],shortTitle:"Lancer ma séance",systemImageName:"dumbbell")
    }
}

struct Connections: View {
    @Binding var theme: Int
    let accent: Color
    let backdrop: LinearGradient
    @Environment(\.dismiss) var dismiss
    @ObservedObject var model = PhoneUI.shared
    @AppStorage("nativeBoard2") var board=false
    @AppStorage("compactWorkout") var compact=false
    @AppStorage("healthGPS") var gps=false
    @AppStorage("healthAuto") var automatic=false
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
                    Button { dismiss(); model.command("settings") } label: { Label("Profil sportif, repos et objectifs",systemImage:"figure.strengthtraining.traditional") }
                    Toggle("Mode salle simplifié",isOn:$compact)
                    if !compact { Toggle("Tableau SwiftUI",isOn:$board) }
                } header: { Text("Entraînement") } footer: {
                    Text(compact ? "Une série à la fois. Désactive cette option pour retrouver le tableau complet." : board ? "Valide chaque ligne pour enregistrer les valeurs. Les médias ouvrent le mode complet." : "Tableau complet, démonstrations, historique, techniques et supersets.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Ambiance") {
                    Picker("Ambiance",selection:$theme) {
                        Text("Verre").tag(0); Text("Lagune").tag(1); Text("Graphite").tag(2)
                    }.pickerStyle(.segmented)
                    Button { dismiss();model.command("appearance") } label:{Label("Thèmes et mode nuit",systemImage:"paintpalette")}
                }
                Section {
                    Toggle("Inclure le tracé GPS",isOn:$gps)
                    Toggle("Actualiser à l’ouverture",isOn:$automatic)
                    Button("Autoriser et importer les 30 derniers jours") { Task { await HealthImport.shared.sync(request:true) } }
                    if !model.notice.isEmpty { Text(model.notice).font(.footnote) }
                } header: { Text("Apple Santé") } footer: {
                    Text("Course, vélo, fréquence cardiaque et poids. Les données importées peuvent être synchronisées avec ton compte Carnet si tu le connectes. Les sorties Garmin doivent déjà être présentes dans Santé. Relance l’autorisation après avoir activé le GPS.")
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
                    Link("Ouvrir Spotify",destination:URL(string:"https://open.spotify.com/")!)
                }
                Section("Rappels privés") {
                    Toggle("Hydratation à 15 h",isOn:$water).onChange(of:water){ _,v in reminder("water",v ? 1:0,"Pense à boire un peu d’eau.") }
                    Picker("Photo de progrès",selection:$weeks) {
                        Text("Désactivé").tag(0); Text("2 semaines").tag(2); Text("4 semaines").tag(4)
                    }.onChange(of:weeks){ _,v in reminder("photo",v*7,"Prendre ta photo de progrès") }
                }
                Section("Compte et données") {
                    Button { dismiss();model.command("settings","") } label:{Label("Tous les réglages de l’app",systemImage:"gearshape")}
                    Button { dismiss();model.command("settings","account") } label:{Label("Compte, synchronisation et Strava",systemImage:"person.crop.circle")}
                    Button { dismiss();model.command("settings","backup") } label:{Label("Sauvegarde et import",systemImage:"externaldrive")}
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(backdrop.ignoresSafeArea())
            .environment(\.defaultMinListRowHeight, 48)
            .sheet(isPresented:$routine){ WeeklyRoutine() }.navigationTitle("Réglages").toolbar { Button("OK"){dismiss()} }
        }.tint(accent)
    }
    private func reminder(_ id:String,_ days:Int,_ text:String) {
        let center=UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers:[id])
        guard days>0 else {return}
        let content=UNMutableNotificationContent()
        content.title="Carnet"; content.body=text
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
