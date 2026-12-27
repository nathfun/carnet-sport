import Foundation
import UserNotifications

/// Notifications locales : programmées sur l'iPhone, elles arrivent même sans réseau et app fermée.
enum Notifier {
    static let restId = "rest"
    private static let center = UNUserNotificationCenter.current()

    static func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in if ok { Task { await PushPhone.start() } } }
    }

    /// Demande l'autorisation si iOS ne l'a pas encore posée, et dit si les notifications passent.
    static func ask() async -> Bool { (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false }

    /// Fin de l'essai Premium : une seule notification, avant le premier paiement. Sans date, elle est retirée.
    static func trial(_ at: Date?, body: String = "") {
        center.removePendingNotificationRequests(withIdentifiers: ["premium-essai"])
        guard let at, at > Date() else { return }
        let c = UNMutableNotificationContent()
        c.title = "Ton essai Premium se termine dans 2 jours"; c.body = body; c.sound = .default
        center.add(UNNotificationRequest(identifier: "premium-essai", content: c, trigger: UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: at), repeats: false)))
    }

    static func scheduleRest(at date: Date, body: String) {
        let c = UNMutableNotificationContent()
        c.title = "Repos terminé"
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
            let old = reqs.map(\.identifier).filter { $0.hasPrefix("plan-") || $0.hasPrefix("eve-") || $0.hasPrefix("nut-") || $0.hasPrefix("eau-") || ["flame", "flame2", "idle", "weigh"].contains($0) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            // iOS ne garde qu'un nombre limité de rappels : les plus proches d'abord, le reste est reprogrammé à la prochaine ouverture.
            let soon = items.sorted { ($0["at"] as? Double ?? 0) < ($1["at"] as? Double ?? 0) }
            for it in soon.prefix(50) {
                guard let id = it["id"] as? String, let at = it["at"] as? Double else { continue }
                let date = Date(timeIntervalSince1970: at / 1000)
                guard date > Date() else { continue }
                let c = UNMutableNotificationContent()
                c.title = it["title"] as? String ?? "Braize"
                c.body = it["body"] as? String ?? ""
                c.sound = .default
                if let cat = it["cat"] as? String {
                    c.categoryIdentifier = cat
                    c.threadIdentifier = cat
                    c.userInfo = ["k": it["k"] as? String ?? "", "day": it["day"] as? String ?? ""]
                }
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
                center.add(UNNotificationRequest(identifier: id, content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
        }
    }

    // MARK: Collations et eau : répondre sans ouvrir l'app

    /// Les boutons des notifications. Ils marchent aussi depuis l'Apple Watch.
    static func registerActions() {
        func b(_ id: String, _ title: String, _ icon: String) -> UNNotificationAction {
            UNNotificationAction(identifier: id, title: title, options: [], icon: UNNotificationActionIcon(systemImageName: icon))
        }
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "FUEL", actions: [b("take", "C'est pris", "checkmark"), b("later", "Dans 30 min", "clock"), b("skip", "Pas aujourd'hui", "xmark")], intentIdentifiers: []),
            UNNotificationCategory(identifier: "EAU", actions: [b("sip1", "J'ai bu 25 cl", "drop"), b("sip2", "J'ai bu 50 cl", "drop.fill")], intentIdentifiers: []),
        ])
    }

    /// Le même rappel dans 30 minutes. L'app web le remplacera par le sien dès qu'elle aura lu la réponse.
    static func snooze(_ old: UNNotificationContent) {
        guard let c = old.mutableCopy() as? UNMutableNotificationContent else { return }
        center.add(UNNotificationRequest(identifier: "nut-later", content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 30 * 60, repeats: false)))
    }

    /// Retire du Centre de notifications celles auxquelles on vient de répondre dans l'app.
    static func clearFuel(_ prefix: String) {
        center.getDeliveredNotifications { list in
            center.removeDeliveredNotifications(withIdentifiers: list.map(\.request.identifier).filter { $0.hasPrefix(prefix) })
        }
    }

    static func test() {
        let c = UNMutableNotificationContent()
        c.title = "Test réussi"
        c.body = "Tu seras prévenu à la fin de tes repos, même sans réseau."
        c.sound = .default
        center.add(UNNotificationRequest(identifier: "test", content: c,
                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)))
    }
}
