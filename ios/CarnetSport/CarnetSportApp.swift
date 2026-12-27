import SwiftUI
import UserNotifications
import WidgetKit

@main
struct CarnetSportApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var phase

    init() {
        // Aurore et Magma étaient réservés à Premium : ils sont devenus deux thèmes pour tous.
        let d = UserDefaults.standard
        if let k = d.string(forKey: "v3Accent"), let now = ["aurore": "bleu", "magma": "orange"][k] { d.set(now, forKey: "v3Accent") }
    }

    var body: some Scene {
        WindowGroup {
            PhoneRoot()
                .background(Color.black)
                .onOpenURL { url in   // widgets : antares://start, antares://week
                    guard url.scheme == "antares" else { return }
                    if url.host == "start" { PhoneUI.shared.launch() }
                    if url.host == "ami", let u = Social.handle(from: url.absoluteString) { Social.shared.openProfile = u }
                }
        }
        .onChange(of: phase) { _, p in
            if p == .active { NativeBridge.shared.flush(); Task { await HealthImport.shared.sync(request:false) }; Task { await Social.shared.pulse(); await PushPhone.start() } }
            if p == .background { WidgetCenter.shared.reloadAllTimelines() }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifier.registerActions()
        PhoneWatchLink.shared.activate()
        _ = NativeBridge.shared   // crée la vue web tout de suite (utile si la montre réveille l'app)
        return true
    }

    // App à l'écran : la fin de repos sonne déjà dans l'app, pas besoin de bannière.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        // Un ami vient d'accepter ou de demander : les écrans ouverts se mettent à jour en même temps que la bannière.
        if notification.request.content.userInfo["k"] as? String == "ami" { Task { @MainActor in await Social.shared.pulse() } }
        return notification.request.identifier == Notifier.restId ? [] : [.banner, .sound]
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let t = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task { @MainActor in await PushPhone.send(t) }
    }

    // Un bouton de notification, ou la notification elle-même. iOS peut lancer l'app en arrière-plan pour ça : l'action est gardée jusqu'à ce que le moteur l'ait appliquée.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let content = response.notification.request.content, k = content.userInfo["k"] as? String ?? "", day = content.userInfo["day"] as? String ?? ""
        if ["FUEL", "EAU"].contains(content.categoryIdentifier) {
            switch response.actionIdentifier {
            case "take", "skip": NativeBridge.shared.fuel(["a": response.actionIdentifier, "k": k, "day": day])
            case "later": Notifier.snooze(content); NativeBridge.shared.fuel(["a": "later", "k": k, "day": day])
            case "sip1": NativeBridge.shared.fuel(["a": "drink", "n": 1])
            case "sip2": NativeBridge.shared.fuel(["a": "drink", "n": 2])
            case UNNotificationDefaultActionIdentifier: Fuel.shared.open(k)
            default: break
            }
        }
        // Demande d'ami reçue ou acceptée : ouvre le profil de la personne.
        if k == "ami", response.actionIdentifier == UNNotificationDefaultActionIdentifier, let u = content.userInfo["u"] as? String {
            Task { @MainActor in Social.shared.openProfile = u; await Social.shared.pulse() }
        }
        completionHandler()
    }
}

/// Notifications envoyées par le serveur (amis), même app fermée. Pas dans Braize Solo, qui n'a pas la communauté.
enum PushPhone {
    /// Demande à Apple l'adresse de cet iPhone, si la personne a accepté les notifications.
    @MainActor static func start() async {
        guard !AppMode.solo, AppMode.proches else { return }
        let s = await UNUserNotificationCenter.current().notificationSettings()
        guard s.authorizationStatus == .authorized || s.authorizationStatus == .provisional else { return }
        UIApplication.shared.registerForRemoteNotifications()
    }
    /// La donne au serveur. À refaire à chaque ouverture : le compte ou l'adresse ont pu changer.
    @MainActor static func send(_ token: String) async {
        guard !AppMode.solo, let app = Bundle.main.bundleIdentifier else { return }
        for wait in [0, 5, 20] {   // au lancement, le moteur n'est pas encore prêt ou la personne pas encore connectée
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait) * 1_000_000_000) }
            if (try? await Social.shared.call("/notifs/device", "POST", ["token": token, "app": app])) != nil { return }
        }
    }
}

/// La vue web qui affiche l'app (la même que sur nathfun.github.io/carnet-sport).
struct WebContainer: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let host = UIView()
        host.backgroundColor = .black
        let web = NativeBridge.shared.webView
        web.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: host.topAnchor),
            web.bottomAnchor.constraint(equalTo: host.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: host.trailingAnchor),
        ])
        return host
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}
