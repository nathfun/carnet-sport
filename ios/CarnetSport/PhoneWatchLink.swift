import Foundation
import WatchConnectivity

/// Côté iPhone : envoie l'état de la séance à la montre et reçoit ses boutons.
final class PhoneWatchLink: NSObject, WCSessionDelegate {
    static let shared = PhoneWatchLink()
    private var last: WorkoutState?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Renvoie le dernier état (par exemple après un changement de couleur).
    func resend() { if let l = last { send(l) } }

    func send(_ state: WorkoutState) {
        var s = state
        s.palette = UserDefaults.standard.string(forKey: "v3Accent") ?? "orange"
        last = s
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isWatchAppInstalled, let data = s.encoded() else { return }
        let msg: [String: Any]
        if data.count > 24000, let packed=try? (data as NSData).compressed(using:.lzfse) {
            msg=["compressed":packed as Data]
        } else {msg=["state":data]}
        try? WCSession.default.updateApplicationContext(msg)           // la montre l'aura au prochain réveil
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(msg, replyHandler: nil, errorHandler: nil)   // tout de suite si elle est allumée
        }
    }

    private func handle(_ m: [String: Any]) {
        // la montre a servi pendant la séance : c'est elle qui l'enregistre dans Santé
        let events = (m["events"] as? Data).flatMap { try? JSONDecoder().decode([WristEvent].self, from: $0) }
        // un verre d'eau noté sur la montre ne compte pas : seule une séance compte
        let trained = m["events"] != nil && events?.allSatisfy { $0.action == "fuel" } != true
        if trained || m["action"] != nil { DispatchQueue.main.async { UserDefaults.standard.set(true, forKey: "watchUsed") } }
        if let data = m["events"] as? Data, let json = String(data: data, encoding: .utf8) {
            DispatchQueue.main.async { NativeBridge.shared.receiveWatch(json) }
        }
        if let a = m["action"] as? String {
            DispatchQueue.main.async { NativeBridge.shared.perform(action: a) }
        }
        if m["hello"] != nil { DispatchQueue.main.async { if let s=self.last { self.send(s) } } }
    }

    func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) { handle(context) }
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { handle(message) }
    /// La montre demande l'image d'un exercice.
    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        guard let id = message["image"] as? String else { handle(message); replyHandler([:]); return }
        DispatchQueue.main.async { NativeBridge.shared.watchImage(id) { data, photo in replyHandler(data.map { ["data": $0, "photo": photo] } ?? [:]) } }
    }
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { handle(userInfo) }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if activationState == .activated {
            handle(session.receivedApplicationContext)
            DispatchQueue.main.async { if let s = self.last { self.send(s) } }
        }
    }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
}
