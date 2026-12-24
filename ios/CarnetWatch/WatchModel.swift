import Foundation
import WatchConnectivity
import WatchKit

/// Côté montre : reçoit l'état de la séance, envoie les boutons, fait vibrer à la fin du repos.
final class WatchModel: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchModel()
    @Published private(set) var state = WorkoutState.idle
    private var activated = false
    private var timers: [Timer] = []

    private struct Storage: Codable {
        var state: WorkoutState
        var events: [WristEvent]
        var stamp: Double
    }
    private var queue: [WristEvent] = []
    private var stamp = 0.0
    private var lastPulse = 0.0
    @Published var waiting = false
    /// L'écran ouvert par-dessus : l'eau ou une prise.
    @Published var open: FuelScreen?

    func activate() {
        guard !activated else { return }
        activated = true
        if let data = UserDefaults.standard.data(forKey: "wrist2"),
           let saved = try? JSONDecoder().decode(Storage.self, from: data) {
            queue = saved.events
            stamp = saved.stamp
            apply(saved.state)
        }
        WCSession.default.delegate = self
        WCSession.default.activate()
        Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { _ in
            DispatchQueue.main.async { WatchModel.shared.flush() }
        }
    }

    func begin(_ plan: WristPlan) {
        guard !state.active, !plan.ex.isEmpty else { return }
        enqueue(WristEvent(owner: state.owner ?? "", id: UUID().uuidString, action: "start", plan: plan))
    }

    func send(_ action: String, kg: String? = nil, reps: String? = nil) {
        guard let id = state.workoutID else { return }
        var i = (state.exIndex ?? 1) - 1
        if action == "next" { i += 1 }
        if action == "previous" { i -= 1 }
        let move = action == "next" || action == "previous"
        let since = state.restEnd.map { $0 - (state.restTotal ?? 0) * 1000 }
        enqueue(WristEvent(owner: state.owner ?? "", id: id, action: move ? "move" : action,
                           index: i, row: (state.setIndex ?? 1) - 1, exercise: state.exercise,
                           kg: kg ?? state.kg, reps: reps ?? state.reps, since: since))
        WKInterfaceDevice.current().play(.click)
    }

    /// Aller directement à un exercice.
    func go(to i: Int) {
        guard let id = state.workoutID else { return }
        enqueue(WristEvent(owner: state.owner ?? "", id: id, action: "move", index: i))
        WKInterfaceDevice.current().play(.click)
    }

    /// Demande à l'iPhone l'image d'un exercice. Sans iPhone à portée, la montre garde ce qu'elle a.
    func askImage(_ id: String, _ done: @escaping (Data, Bool) -> Void) {
        guard WCSession.default.activationState == .activated, WCSession.default.isReachable else { return }
        WCSession.default.sendMessage(["image": id], replyHandler: { r in
            guard let d = r["data"] as? Data else { return }
            DispatchQueue.main.async { done(d, r["photo"] as? Bool ?? false) }
        }, errorHandler: nil)
    }

    func pulse(_ value: Double,kcal:Double?) {
        let now = Date().timeIntervalSince1970
        guard let id = state.workoutID, value > 0, now - lastPulse >= 5 else { return }
        lastPulse = now
        enqueue(WristEvent(owner: state.owner ?? "", id: id, action: "pulse",
                           index: (state.exIndex ?? 1) - 1, bpm: Int(value.rounded()), kcal:kcal.map { Int($0.rounded()) }))
    }

    /// Eau et collations. Compté tout de suite ici, envoyé à l'iPhone dès qu'il répond.
    func fuel(_ what: String, k: String? = nil, n: Int? = nil) {
        guard let f = state.fuel else { return }
        enqueue(WristEvent(owner: state.owner ?? "", id: "fuel", action: "fuel", what: what, k: k, day: f.on(Date()).day, n: n))
    }

    /// Depuis le cadran ou une notification : « eau », ou une prise encore à confirmer.
    func show(_ k: String) {
        guard let f = state.fuel?.on(Date()) else { return }
        open = f.takes.contains { $0.k == k && $0.st == 0 } ? .take(k) : k == "eau" ? .water : nil
    }

    private func enqueue(_ event: WristEvent) {
        queue.append(event)
        var s = state
        s.record(event)
        apply(s)
        flush()
    }

    private func flush() {
        let wc = WCSession.default
        guard !queue.isEmpty, wc.activationState == .activated,
              let data = try? JSONEncoder().encode(Array(queue.prefix(40))) else { return }
        let packet = ["events": data]
        if wc.isReachable { wc.sendMessage(packet, replyHandler: nil, errorHandler: nil) }
        if wc.applicationContext["events"] as? Data != data { try? wc.updateApplicationContext(packet) }
    }

    private func apply(_ s: WorkoutState) {
        let old = state
        if let p = s.palette, p != UserDefaults.standard.string(forKey: "palette") { UserDefaults.standard.set(p, forKey: "palette") }
        state = s
        waiting = !queue.isEmpty
        WristFuel.publish(s.fuel)
        if let data = try? JSONEncoder().encode(Storage(state: s, events: queue, stamp: stamp)) {
            UserDefaults.standard.set(data, forKey: "wrist2")
        }
        if s.restEnd != old.restEnd { scheduleHaptics(s) }
        let keeper = WorkoutKeeper.shared
        if s.active && !keeper.running && WKApplication.shared().applicationState == .active { keeper.start(nil) }
        if !s.active && old.active { keeper.stop(save: s.discarded != old.workoutID) }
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
        var data=m["state"] as? Data
        if let packed=m["compressed"] as? NSData {data=(try? packed.decompressed(using:.lzfse)) as Data?}
        guard let d=data,let s=WorkoutState.decode(d) else{return}
        DispatchQueue.main.async {
            guard let sent = s.sentAt, sent > self.stamp else { return }
            self.stamp = sent
            Brief.publish(s.brief)
            let ack = Set(s.confirmed ?? [])
            self.queue.removeAll { ack.contains($0.key) }
            // Autre compte sur l'iPhone : un verre de l'ancien compte ne doit ni être ajouté au nouveau, ni bloquer la suite.
            if let who = s.owner, !who.isEmpty { self.queue.removeAll { $0.action == "fuel" && $0.owner != who } }
            if self.queue.isEmpty {
                self.apply(s)
                if WCSession.default.applicationContext["events"] != nil {
                    try? WCSession.default.updateApplicationContext(["empty": true])
                }
            } else {
                self.apply(self.state)
                if !ack.isEmpty { self.flush() }
            }
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        receive(session.receivedApplicationContext)
        DispatchQueue.main.async { self.flush() }
        if session.isReachable { session.sendMessage(["hello": 1], replyHandler: nil, errorHandler: nil) }
    }
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { receive(message) }
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) { receive(applicationContext) }
    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.flush() }
        if session.isReachable { session.sendMessage(["hello": 1], replyHandler: nil, errorHandler: nil) }
    }
}
