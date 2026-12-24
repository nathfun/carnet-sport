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
    struct Login:Codable {
        let error:String;let busy,local:Bool
        var mode,title,lead,name,u,email,by,h,w:String?
        var sports:[String]?
        var progs,run:Bool?
        var links:[LoginLink]?
    }
    struct LoginLink:Codable,Hashable {let v,t:String}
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
    @Published var loadFailed=false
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

/// Racine de l'app : la page web (cachée, elle garde les données et la logique), et par-dessus l'interface native V3.
/// Si la V3 est coupée (Réglages › Apple Watch et Santé), la version web reste utilisable telle quelle.
struct PhoneRoot: View {
    @ObservedObject var model = PhoneUI.shared
    @AppStorage("finishStyle") private var theme = 0
    @AppStorage("v3") private var v3 = true
    @AppStorage("v3Accent") private var accentKey = "orange"
    @ObservedObject private var store = V3Store.shared
    @State private var splash = true
    private var useV3: Bool { store.data != nil && model.dashboard?.login == nil }
    /// Connexion et création de compte : la première ouverture animée. Les autres cas (premiers réglages, invitation) restent dans V3Auth.
    private func welcoming(_ l: Dashboard.Login) -> Bool { ["login", "register", "forgot"].contains(l.mode ?? "login") }
    private var signedIn: Bool { useV3 && model.dashboard != nil }
    private var ready: Bool { model.dashboard != nil || store.data != nil || model.loadFailed }
    private var backdrop: LinearGradient { LinearGradient(colors: [V3C.palette.glow, Color(red: 0.055, green: 0.047, blue: 0.07), Color(red: 0.055, green: 0.047, blue: 0.07)], startPoint: .topTrailing, endPoint: .bottomLeading) }
    var body: some View {
        ZStack {
            WebContainer().ignoresSafeArea()
            if let l = model.dashboard?.login {
                if welcoming(l) { V3Welcome(status: l, start: !splash).transition(.opacity) }
                else { V3Auth(status: l).transition(.opacity) }
            }
            else if useV3 { V3Layer() }
            if model.loadFailed && store.data == nil { V3Offline().transition(.opacity) }
        }
        .overlay {
            if splash {
                SplashView().transition(model.dashboard?.login == nil ? AnyTransition.opacity.combined(with: .scale(scale: 1.08)) : AnyTransition.iris)
                    .task {
                        try? await Task.sleep(nanoseconds: 900_000_000)
                        for _ in 0..<40 where !ready { try? await Task.sleep(nanoseconds: 100_000_000) }
                        withAnimation(V3Motion.pass) { splash = false }
                    }
            }
        }
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .onChange(of: signedIn, initial: true) { _, on in
            // Demandé une fois connecté, pour ne pas couvrir la première ouverture.
            if on { UserDefaults.standard.set(true, forKey: "introSeen"); Notifier.requestPermission() }
        }
        .sheet(isPresented: $model.openSettings) { Connections(theme: $theme, accent: V3C.accent, backdrop: backdrop).preferredColorScheme(.dark) }
        .onChange(of: theme) { _, value in model.command("palette", String(value)) }
    }
}

/// Écran d'ouverture : même fond et même logo que l'écran de lancement d'iOS, puis le logo « respire » avant de s'effacer.
struct SplashView: View {
    @State private var beat=false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack {
            LinearGradient(colors:V3C.gradient,startPoint:.topLeading,endPoint:.bottomTrailing)
            Image("LaunchLogo").scaleEffect(beat ? 1.06 : 1)
                .animation(.easeInOut(duration:0.45).repeatForever(autoreverses:true),value:beat)
        }.ignoresSafeArea().onAppear { beat = !reduce }
    }
}


/// Tout premier lancement sans réseau : rien n'est encore copié sur le téléphone.
struct V3Offline: View {
    var body: some View {
        ZStack {
            V3Background()
            VStack(spacing: 18) {
                Image(systemName: "wifi.slash").font(.system(size: 46, weight: .semibold)).foregroundStyle(V3C.accent)
                Text("Pas de réseau").font(.title.weight(.heavy))
                Text("Au tout premier lancement, l'app a besoin d'internet une fois pour se copier sur ton iPhone. Ensuite, elle marche partout, même sans réseau.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button { Haptic.hit(.light); NativeBridge.shared.retry() } label: { Label("Réessayer", systemImage: "arrow.clockwise") }
                    .buttonStyle(V3PrimaryStyle(height: 50)).frame(maxWidth: 260)
                Text("Je réessaie tout seul dès que le réseau revient.").font(.caption).foregroundStyle(.secondary)
            }.padding(32).foregroundStyle(V3C.ink)
        }.preferredColorScheme(V3C.scheme)
    }
}
