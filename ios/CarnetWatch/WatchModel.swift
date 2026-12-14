import Foundation
import WatchConnectivity
import WatchKit

/// Côté montre : reçoit l'état de la séance, envoie les boutons, fait vibrer à la fin du repos.
final class WatchModel: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchModel()
    @Published private(set) var state = WorkoutState.idle
    private var activated = false
    private var timers: [Timer] = []

    func activate() {
        guard !activated else { return }
        activated = true
        if let d = UserDefaults.standard.data(forKey: "state"), let s = WorkoutState.decode(d) { state = s }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Bouton touché sur la montre.
    func send(_ action: String) {
        var s = state
        s.applyLocally(action)
        apply(s)
        WKInterfaceDevice.current().play(.click)
        let session = WCSession.default
        let msg: [String: Any] = ["action": action]
        if session.isReachable {
            session.sendMessage(msg, replyHandler: nil) { _ in session.transferUserInfo(msg) }
        } else {
            session.transferUserInfo(msg)   // livré dès que l'iPhone est joignable
        }
    }

    private func apply(_ s: WorkoutState) {
        let old = state
        state = s
        if let d = s.encoded() { UserDefaults.standard.set(d, forKey: "state") }
        if s.restEnd != old.restEnd { scheduleHaptics(s) }
        let keeper = WorkoutKeeper.shared
        if s.active && !keeper.running && WKApplication.shared().applicationState == .active { keeper.start(nil) }
        if !s.active && old.active { keeper.stop(save: true) }
    }

    /// 10 s avant : petit tapotement. À la fin : grosse vibration.
    private func scheduleHaptics(_ s: WorkoutState) {
        timers.forEach { $0.invalidate() }
        timers = []
        guard let end = s.restEndDate, end > Date() else { return }
        let dev = WKInterfaceDevice.current()
        if end.timeIntervalSinceNow > 12 {
            timers.append(Timer(fire: end.addingTimeInterval(-10), interval: 0, repeats: false) { _ in dev.play(.directionUp) })
        }
        timers.append(Timer(fire: end, interval: 0, repeats: false) { _ in
            dev.play(.notification)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { dev.play(.start) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { dev.play(.notification) }
        })
        timers.forEach { RunLoop.main.add($0, forMode: .common) }
    }

    private func receive(_ m: [String: Any]) {
        guard let d = m["state"] as? Data, let s = WorkoutState.decode(d) else { return }
        DispatchQueue.main.async { if s != self.state { self.apply(s) } }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        receive(session.receivedApplicationContext)
        if session.isReachable { session.sendMessage(["hello": 1], replyHandler: nil, errorHandler: nil) }
    }
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { receive(message) }
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) { receive(applicationContext) }
    func sessionReachabilityDidChange(_ session: WCSession) {
        if session.isReachable { session.sendMessage(["hello": 1], replyHandler: nil, errorHandler: nil) }
    }
}
