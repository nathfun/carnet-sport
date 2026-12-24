import SwiftUI
import UserNotifications
import WatchKit

/// La notification d'eau ou de collation, avec la gourde ou le shaker. Le système ajoute les boutons en dessous.
final class FuelNotification: WKUserNotificationHostingController<FuelNotificationView> {
    private var title = "", text = "", k = ""
    override class var isInteractive: Bool { false }
    override var body: FuelNotificationView { FuelNotificationView(title: title, text: text, k: k) }
    override func didReceive(_ notification: UNNotification) {
        WatchModel.shared.activate()
        let c = notification.request.content
        title = c.title
        text = c.body
        k = c.userInfo["k"] as? String ?? (c.categoryIdentifier == "EAU" ? "eau" : "")
    }
}

struct FuelNotificationView: View {
    let title: String
    let text: String
    let k: String
    @ObservedObject private var model = WatchModel.shared
    @State private var drop: Double = 0
    @State private var moving = true

    private var fuel: WristFuel? { model.state.fuel?.on(Date()) }
    private var take: WristTake? { fuel?.takes.first { $0.k == k } }

    var body: some View {
        VStack(spacing: 6) {
            picture
            Text(title).font(.system(.headline, design: .rounded).weight(.bold))
            Text(text).font(.footnote).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 4)
        .task {
            // Une goutte tombe, puis l'eau se pose.
            try? await Task.sleep(nanoseconds: 500_000_000)
            drop = Date().timeIntervalSinceReferenceDate
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            moving = false
        }
    }

    @ViewBuilder private var picture: some View {
        if k == "eau" {
            WristVessel(level: max(fuel?.part ?? 0.4, 0.12), width: 44, drop: drop, alive: moving)
        } else if take?.shake == true {
            WristVessel(level: 0.86, width: 56, shaker: true, alive: moving)
        } else {
            Text(take?.e ?? "🍽️").font(.system(size: 50))
        }
    }
}

/// Toucher la notification ouvre le bon écran. Les boutons des rappels de l'iPhone sont traités par l'iPhone ;
/// ceux qui arriveraient quand même ici sont notés par la montre.
extension WatchDelegate: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list, .sound])
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping () -> Void) {
        let c = response.notification.request.content, k = c.userInfo["k"] as? String ?? "", action = response.actionIdentifier
        DispatchQueue.main.async {
            let model = WatchModel.shared
            model.activate()
            if c.categoryIdentifier == "EAU" || c.categoryIdentifier == "FUEL" {
                switch action {
                case "sip1": model.fuel("drink", n: 1)
                case "sip2": model.fuel("drink", n: 2)
                case "take", "later", "skip": model.fuel(action, k: k)
                case UNNotificationDefaultActionIdentifier: model.show(c.categoryIdentifier == "EAU" ? "eau" : k)
                default: break
                }
            }
            done()
        }
    }
}
