import UIKit
import WebKit
import HealthKit
import Network
import SwiftUI

/// Fait le lien entre l'app web (native.js) et l'iPhone : notifications, Live Activity, montre.
final class NativeBridge: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    static let shared = NativeBridge()

    #if CARNET_EMBED
    static let appURL = Bundle.main.url(forResource: "index", withExtension: "html")!
    #else
    static let appURL = URL(string: "https://nathfun.github.io/carnet-sport/")!
    #endif
    /// Strava n'y est pas : sa page remplacerait le moteur de l'app, derrière l'interface. Voir StravaLink.
    static let boundHosts: Set<String> = ["nathfun.github.io", "carnet-sport-sync.nathanbouvier45.workers.dev"]

    let webView: WKWebView
    private(set) var state = WorkoutState.idle
    private var pending: [(id: String, action: String)] = []
    private var inbox: String?
    func receiveWatch(_ json: String) {
        inbox = json
        guard pageReady, let url = webView.url, url.scheme == Self.appURL.scheme,
              url.host == Self.appURL.host, url.path == Self.appURL.path else { return }
        guard let data = try? JSONEncoder().encode(json),
              let quoted = String(data: data, encoding: .utf8) else { return }
        webView.evaluateJavaScript("window.CARNET_NATIVE?.receive?.(JSON.parse(\(quoted)))")
        inbox = nil
    }
    private var pageReady = false
    private let health = HKHealthStore()

    override init() {
        let cfg = WKWebViewConfiguration()
        cfg.limitsNavigationsToAppBoundDomains = true   // indispensable pour le service worker (hors ligne)
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.websiteDataStore = .default()
        let ucc = WKUserContentController()
        ucc.addUserScript(WKUserScript(source: "window.CARNET_APP = { platform: 'ios', native: 1, solo: \(AppMode.solo) };",
                                       injectionTime: .atDocumentStart, forMainFrameOnly: true))
        cfg.userContentController = ucc
        webView = WKWebView(frame: .zero, configuration: cfg)
        super.init()
        ucc.add(self, name: "carnet")
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true }   // Safari → Développement → ton iPhone
        #endif
        // Interface native : connexion, etc. (dans les deux apps)
        ucc.addUserScript(WKUserScript(source: "document.addEventListener('DOMContentLoaded',()=>document.documentElement.classList.add('swift-tabs'));", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        #if CARNET_EMBED
        ucc.addScriptMessageHandler(CarnetAPI(), contentWorld: .page, name: "carnetAPI")
        webView.loadFileURL(Self.appURL, allowingReadAccessTo: Self.appURL.deletingLastPathComponent())
        #else
        webView.load(URLRequest(url: Self.appURL))
        #endif
    }

    /// Questions posées avant que la page soit prête. Au lancement, elle envoie l'écran d'accueil un peu avant de dire « ready » :
    /// sans cette attente, les demandes de l'accueil (coach, récupération, fil) étaient perdues jusqu'au prochain changement d'onglet.
    private var early: [(at: Date, function: String, payload: [String: Any])] = []
    private func askEarly() {
        let list = early.filter { Date().timeIntervalSince($0.at) < 8 } // au-delà, l'écran a cessé d'attendre
        early = []
        for x in list { invoke(x.function, x.payload) }
    }
    func invoke(_ function: String, _ payload: [String:Any]) {
        if !pageReady, let op = payload["op"] as? String, op == "nut" || op == "soc" { early.append((Date(), function, payload)); return }
        guard pageReady, let url = webView.url, url.scheme == Self.appURL.scheme, url.host == Self.appURL.host,
              url.path == Self.appURL.path, let data = try? JSONSerialization.data(withJSONObject:payload),
              let json = String(data:data,encoding:.utf8) else { return }
        webView.evaluateJavaScript("window.CARNET_NATIVE?.\(function)?.(\(json))")
    }

    /// Image d'un exercice pour la montre : ta photo si tu en as une, sinon le mannequin. Réduite pour passer en Bluetooth.
    func watchImage(_ id: String, _ done: @escaping (Data?, Bool) -> Void) {
        guard pageReady else { return done(nil, false) }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        UIColor(V3C.palette.accent).getRed(&r, green: &g, blue: &b, alpha: nil)
        let c = { (v: CGFloat) in Int((min(1, max(0, v)) * 255).rounded()) }
        let hex = String(format: "#%02x%02x%02x", c(r), c(g), c(b))
        webView.callAsyncJavaScript("return await window.CARNET_NATIVE.watchImage(id, color)", arguments: ["id": id, "color": hex], in: nil, in: .page) { res in
            guard case .success(let v) = res, let o = v as? [String: Any], let s = o["d"] as? String, let raw = Data(base64Encoded: s), let img = UIImage(data: raw) else { return done(nil, false) }
            let photo = o["photo"] as? Bool ?? false, k = min(1, 200 / max(img.size.width, img.size.height))
            let size = CGSize(width: img.size.width * k, height: img.size.height * k), f = UIGraphicsImageRendererFormat()
            f.scale = 1; f.opaque = photo
            let small = UIGraphicsImageRenderer(size: size, format: f).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
            done(photo ? small.jpegData(compressionQuality: 0.7) : small.pngData(), photo)
        }
    }

    // MARK: messages venant de native.js

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        guard message.frameInfo.isMainFrame, let origin = message.frameInfo.request.url,
              origin.scheme == Self.appURL.scheme, origin.host == Self.appURL.host,
              origin.path == Self.appURL.path else { return }
        switch type {
        case "media":
            V3Store.shared.receiveMedia(body)
        case "photos":
            V3Store.shared.receivePhotos(body)
        case "workoutSaved":
            let s = (body["start"] as? Double) ?? 0, e = (body["end"] as? Double) ?? 0, kg = (body["kg"] as? Double) ?? 70
            Task { @MainActor in await HealthImport.shared.saveStrength(start: Date(timeIntervalSince1970: s / 1000), end: Date(timeIntervalSince1970: e / 1000), kg: kg) }
        case "gres":
            Task { @MainActor in SignIn.shared.receive(body) }
        case "soc":
            Task { @MainActor in Social.shared.receive(body) }
        case "ended":
            Task { @MainActor in CoachUI.shared.finished(body["id"] as? String ?? "") }
        case "nut":
            Task { @MainActor in Nut.shared.receive(body) }
        case "backupchunk":
            V3Store.shared.receiveBackup(body)
        case "analysis", "history", "nsearch", "route", "noroute", "exo", "exinfo", "medialist", "acct", "calc", "coach", "coachprompt", "tplnew", "gendef", "genout", "genapplied", "restored", "acctres", "recap":
            V3Store.shared.receiveJSON(type, body)
        case "screen":
            V3Store.shared.receive((body["screen"] as? [String:Any])?["v3"])
            guard let raw=body["screen"], let data=try? JSONSerialization.data(withJSONObject:raw),
                  let d=try? JSONDecoder().decode(Dashboard.self,from:data) else { return }
            PhoneUI.shared.dashboard=d
            if PhoneUI.shared.launchPending { PhoneUI.shared.launch() }
        case "preferences":
            PhoneUI.shared.openSettings=true
        case "importResult":
            if let m = body["message"] as? String, !m.isEmpty { PhoneUI.shared.notice = m }
            if let owner = body["owner"] as? String, let ids = body["done"] as? [String] { Task { @MainActor in HealthImport.shared.imported(ids, owner) } }
        case "feedback":
            // La validation vibre déjà sous le doigt : ici, seulement le record.
            if body["record"] as? Bool == true { Haptic.record() }
        case "ready":
            pageReady = true
            PhoneUI.shared.command("palette",String(UserDefaults.standard.integer(forKey:"finishStyle")))
            if let json = inbox { receiveWatch(json) }
            flush(); askEarly()
        case "state":
            guard let raw = body["state"],
                  let data = try? JSONSerialization.data(withJSONObject: raw),
                  let s = WorkoutState.decode(data) else { return }
            apply(s)
        case "reminders":
            let items = (body["items"] as? [[String: Any]]) ?? []
            Notifier.setReminders(items)
        case "ack":
            if let id = body["id"] as? String { pending.removeAll { $0.id == id }; fuelDone(id) }
        case "test":
            Notifier.test()
        default: break
        }
    }

    private func apply(_ s: WorkoutState) {
        let old = state
        state = s
        let first = PhoneUI.shared.session.owner != s.owner
        PhoneUI.shared.session = s
        Brief.publish(s.brief.map { var b = $0; b.palette = UserDefaults.standard.string(forKey: "v3Accent") ?? "orange"; return b })
        if first && s.owner != nil { Task { @MainActor in await HealthImport.shared.sync(request:false) } }
        if s.restEnd != old.restEnd || s.restMsg != old.restMsg {
            if let end = s.restEndDate, end.timeIntervalSinceNow > 3 { Notifier.scheduleRest(at: end, body: s.restMsg ?? "C'est reparti !") }
            else { Notifier.cancelRest() }
        }
        LiveSession.shared.update(s)
        PhoneWatchLink.shared.send(s)
        if s.active && !old.active && !s.indoor { UserDefaults.standard.set(false, forKey: "watchUsed"); launchWatchApp() }
        if !s.active { Notifier.cancelRest() }
    }

    /// Ouvre l'app Carnet sur la montre au début d'une séance.
    private func launchWatchApp() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let c = HKWorkoutConfiguration()
        c.activityType = .traditionalStrengthTraining
        c.locationType = .indoor
        health.startWatchApp(with: c) { _, _ in }
    }

    // MARK: actions venant de la montre ou de la Live Activity

    func perform(action: String) {
        guard ["validate","plus15","skipRest"].contains(action),!state.indoor else { return }
        let id = UUID().uuidString
        pending.append((id, action))
        // on applique tout de suite pour la montre / la Live Activity, l'app web confirmera
        var s = state; s.applyLocally(action); apply(s)
        run(id: id, action: action)
    }

    func flush() {
        guard pageReady else { return }
        for p in pending { run(id: p.id, action: p.action) }
        for a in fuelQueue { invoke("fuel", a) }
    }

    // MARK: réponses aux notifications (collation, eau)

    /// Gardées sur l'iPhone jusqu'à l'accusé de réception : une app fermée ou sans réseau ne perd rien.
    private var fuelQueue: [[String: Any]] {
        get { UserDefaults.standard.array(forKey: "fuelQueue") as? [[String: Any]] ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "fuelQueue") }
    }
    private var fuelTasks: [String: UIBackgroundTaskIdentifier] = [:]

    func fuel(_ action: [String: Any]) {
        let id = UUID().uuidString
        var a = action
        a["id"] = id
        a["at"] = Date().timeIntervalSince1970 * 1000
        fuelQueue = Array((fuelQueue + [a]).suffix(30))
        // Du temps en arrière-plan : si iOS vient de lancer l'app, la page doit d'abord se charger.
        fuelTasks[id] = UIApplication.shared.beginBackgroundTask { [weak self] in self?.fuelEnd(id) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.fuelEnd(id) }
        invoke("fuel", a)
    }
    private func fuelDone(_ id: String) {
        guard fuelQueue.contains(where: { $0["id"] as? String == id }) else { return }
        fuelQueue.removeAll { $0["id"] as? String == id }
        Task { @MainActor in Nut.shared.rev += 1; await Fuel.shared.load() }
        // Une seconde de plus, pour que l'app web finisse d'enregistrer.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.fuelEnd(id) }
    }
    private func fuelEnd(_ id: String) {
        guard let t = fuelTasks.removeValue(forKey: id) else { return }
        UIApplication.shared.endBackgroundTask(t)
    }

    private func run(id: String, action: String) {
        guard pageReady else { return }
        // un peu de temps en arrière-plan pour que l'app web traite l'action (iPhone verrouillé)
        let app = UIApplication.shared, box = TaskBox()
        box.id = app.beginBackgroundTask { app.endBackgroundTask(box.id) }
        webView.evaluateJavaScript("window.CARNET_NATIVE && CARNET_NATIVE.action('\(id)','\(action)')") { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { app.endBackgroundTask(box.id) }
        }
    }

    // MARK: navigation (liens externes → Safari, téléchargements → feuille de partage)

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        if navigationAction.shouldPerformDownload { decisionHandler(.download); return }
        guard let url = navigationAction.request.url else { decisionHandler(.allow); return }
        if url == Self.appURL { decisionHandler(.allow); return }
        let scheme = url.scheme ?? ""
        if ["blob", "data", "about"].contains(scheme) { decisionHandler(.allow); return }
        if let f = navigationAction.targetFrame, !f.isMainFrame { decisionHandler(.allow); return }   // vidéos intégrées
        if let host = url.host, Self.boundHosts.contains(host) {
            if navigationAction.targetFrame == nil { webView.load(navigationAction.request); decisionHandler(.cancel); return }
            decisionHandler(.allow); return
        }
        UIApplication.shared.open(url)   // Maps, Spotify, YouTube, sites externes…
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }

    private var downloadURL: URL?
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String,
                  completionHandler: @escaping @MainActor @Sendable (URL?) -> Void) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(suggestedFilename)
        try? FileManager.default.removeItem(at: url)
        downloadURL = url
        completionHandler(url)
    }
    func downloadDidFinish(_ download: WKDownload) {
        guard let url = downloadURL else { return }
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController {
            vc.popoverPresentationController?.sourceView = root.view
            root.present(vc, animated: true)
        }
    }

    // Recharge si le processus web a été tué par iOS (mémoire)
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { pageReady = false; webView.reload() }
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { pageReady = false }
    /// Première ouverture sans réseau (pas encore de copie sur le téléphone) : écran natif « hors ligne », nouvel essai dès que le réseau revient.
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { loadFailed() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { if (error as NSError).code != NSURLErrorCancelled && !pageReady { loadFailed() } }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { if PhoneUI.shared.loadFailed { PhoneUI.shared.loadFailed = false } }
    private func loadFailed() {
        guard (webView.url == nil || webView.url?.host == Self.appURL.host) else { return }
        PhoneUI.shared.loadFailed = true
        if monitor == nil {
            let m = NWPathMonitor(); monitor = m
            m.pathUpdateHandler = { [weak self] p in
                guard p.status == .satisfied else { return }
                DispatchQueue.main.async { if PhoneUI.shared.loadFailed { self?.retry() } }
            }
            m.start(queue: .global(qos: .utility))
        }
    }
    func retry() { webView.load(URLRequest(url: Self.appURL)) }
    private var monitor: NWPathMonitor?

    // window.open / confirm / alert
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url { UIApplication.shared.open(url) }
        return nil
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor @Sendable (Bool) -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Annuler", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(a, or: { completionHandler(false) })
    }
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor @Sendable () -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(a, or: completionHandler)
    }
    private func present(_ vc: UIViewController, or fallback: () -> Void) {
        guard let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController else { fallback(); return }
        root.present(vc, animated: true)
    }
}

private final class TaskBox { var id: UIBackgroundTaskIdentifier = .invalid }

#if CARNET_EMBED
// L'interface embarquée n'a pas l'origine HTTPS du site. Seul index.html
// peut appeler cette API fixe, sans cookies, cache ni redirection.
private final class CarnetAPI: NSObject, WKScriptMessageHandlerWithReply, URLSessionTaskDelegate {
    /// L'app de test parle au serveur de TEST (données séparées des vraies), l'app principale au vrai serveur.
    private static let server = AntaresServer.base
    private let session = URLSession(configuration: .ephemeral)

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    @MainActor func userContentController(_ controller: WKUserContentController,
        didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        guard message.frameInfo.isMainFrame,
              let origin = message.frameInfo.request.url, origin.isFileURL,
              origin.standardizedFileURL.path == NativeBridge.appURL.standardizedFileURL.path,
              let packet = message.body as? [String:Any],
              let path = packet["path"] as? String, path.hasPrefix("/"), !path.hasPrefix("//"),
              let url = URL(string: Self.server + path), url.host == URL(string:Self.server)?.host,
              let method = packet["method"] as? String, ["GET","POST","PUT","DELETE"].contains(method)
        else { replyHandler(nil,"Requête refusée."); return }
        var request = URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:45)
        request.httpMethod = method
        request.httpShouldHandleCookies = false
        for (key,value) in packet["headers"] as? [String:String] ?? [:] {
            guard ["authorization","content-type","x-ex","x-t","x-base"].contains(key.lowercased()),
                  !value.contains("\r"), !value.contains("\n") else { continue }
            request.setValue(value,forHTTPHeaderField:key)
        }
        if let text = packet["body"] as? String {
            request.httpBody = packet["binary"] as? Bool == true ? Data(base64Encoded:text) : Data(text.utf8)
            guard request.httpBody != nil else { replyHandler(nil,"Média illisible."); return }
        }
        Task {
            do {
                let (data,reply) = try await session.data(for:request,delegate:self)
                guard let response = reply as? HTTPURLResponse, !(300..<400).contains(response.statusCode)
                else { replyHandler(nil,"Réponse inattendue du serveur."); return }
                let mime = response.value(forHTTPHeaderField:"Content-Type") ?? "application/octet-stream"
                let binary = !mime.lowercased().contains("json")
                let body = binary ? data.base64EncodedString() : String(decoding:data,as:UTF8.self)
                replyHandler(["status":response.statusCode,"type":mime,"binary":binary,"body":body],nil)
            } catch { replyHandler(nil,"Serveur Braize inaccessible. Vérifie ta connexion internet.") }
        }
    }
}
#endif
