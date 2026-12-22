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
            if p == .active { NativeBridge.shared.flush(); Task { await HealthImport.shared.sync(request:false) } }
            if p == .background { WidgetCenter.shared.reloadAllTimelines() }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifier.requestPermission()
        PhoneWatchLink.shared.activate()
        _ = NativeBridge.shared   // crée la vue web tout de suite (utile si la montre réveille l'app)
        return true
    }

    // App à l'écran : la fin de repos sonne déjà dans l'app, pas besoin de bannière.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        notification.request.identifier == Notifier.restId ? [] : [.banner, .sound]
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
