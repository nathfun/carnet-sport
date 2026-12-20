import ActivityKit
import UIKit

/// Gère la Live Activity : créée au début de la séance (app à l'écran), mise à jour ensuite, même en arrière-plan.
final class LiveSession {
    static let shared = LiveSession()
    private var activity: Activity<RestAttributes>?

    func update(_ s: WorkoutState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        guard s.active else { end(); return }
        let content = ActivityContent(
            state: RestAttributes.ContentState(
                exercise: s.exercise ?? "Séance",
                detail: s.detail,
                restEnd: s.isResting ? s.restEndDate : nil,
                restTotal: s.restTotal ?? 0,
                progress: (s.total ?? 0) > 0 ? Double(s.done ?? 0) / Double(s.total ?? 1) : 0,
                next: s.next ?? "",
                kg: s.kg, reps: s.reps, setIndex: s.setIndex, setCount: s.setCount, exIndex: s.exIndex, exCount: s.exCount,
                start: s.start.map { Date(timeIntervalSince1970: $0 / 1000) },
                palette: UserDefaults.standard.string(forKey: "v3Accent") ?? "orange"),
            staleDate: s.isResting ? s.restEndDate : nil)   // à la fin du repos, l'affichage repasse en « À toi ! »
        if activity == nil { activity = Activity<RestAttributes>.activities.first }
        if let a = activity {
            Task { await a.update(content) }
        } else if UIApplication.shared.applicationState == .active {
            activity = try? Activity.request(attributes: RestAttributes(session: s.session ?? "Séance"), content: content, pushType: nil)
        }
    }

    func end() {
        for a in Activity<RestAttributes>.activities { Task { await a.end(nil, dismissalPolicy: .immediate) } }
        activity = nil
    }
}
