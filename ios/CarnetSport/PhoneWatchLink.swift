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

    func send(_ s: WorkoutState) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isWatchAppInstalled, let data = s.encoded() else { return }
        last = s
        let msg: [String: Any] = ["state": data]
        try? WCSession.default.updateApplicationContext(msg)           // la montre l'aura au prochain réveil
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(msg, replyHandler: nil, errorHandler: nil)   // tout de suite si elle est allumée
        }
    }

    private func handle(_ m: [String: Any]) {
        if let a = m["action"] as? String {
            DispatchQueue.main.async { NativeBridge.shared.perform(action: a) }
        }
        if m["hello"] != nil, let s = last { DispatchQueue.main.async { self.send(s) } }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { handle(message) }
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { handle(userInfo) }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if activationState == .activated, let s = last { send(s) }
    }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
}
