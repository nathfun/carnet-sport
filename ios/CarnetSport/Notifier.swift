import Foundation
import UserNotifications

/// Notifications locales : programmées sur l'iPhone, elles arrivent même sans réseau et app fermée.
enum Notifier {
    static let restId = "rest"
    private static let center = UNUserNotificationCenter.current()

    static func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func scheduleRest(at date: Date, body: String) {
        let c = UNMutableNotificationContent()
        c.title = "⏱️ Repos terminé"
        c.body = body
        c.sound = .default
        c.interruptionLevel = .active
        let t = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
        center.removePendingNotificationRequests(withIdentifiers: [restId])
        center.add(UNNotificationRequest(identifier: restId, content: c, trigger: t))
    }

    static func cancelRest() {
        center.removePendingNotificationRequests(withIdentifiers: [restId])
        center.removeDeliveredNotifications(withIdentifiers: [restId])
    }

    /// Remplace tous les rappels de séances prévues (14 jours) et de flamme.
    static func setReminders(_ items: [[String: Any]]) {
        center.getPendingNotificationRequests { reqs in
            let old = reqs.map(\.identifier).filter { $0.hasPrefix("plan-") || $0.hasPrefix("eve-") || ["flame", "flame2", "idle", "weigh"].contains($0) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for it in items.prefix(50) {
                guard let id = it["id"] as? String, let at = it["at"] as? Double else { continue }
                let date = Date(timeIntervalSince1970: at / 1000)
                guard date > Date() else { continue }
                let c = UNMutableNotificationContent()
                c.title = it["title"] as? String ?? "Carnet"
                c.body = it["body"] as? String ?? ""
                c.sound = .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
                center.add(UNNotificationRequest(identifier: id, content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
        }
    }

    static func test() {
        let c = UNMutableNotificationContent()
        c.title = "🔔 Test réussi"
        c.body = "Tu seras prévenu à la fin de tes repos, même sans réseau."
        c.sound = .default
        center.add(UNNotificationRequest(identifier: "test", content: c,
                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)))
    }
}
