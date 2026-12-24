import HealthKit
import SwiftUI
import UserNotifications
import WatchKit

@main
struct CarnetWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchDelegate.self) var delegate
    var body: some Scene {
        WindowGroup { ContentView() }
        WKNotificationScene(controller: FuelNotification.self, category: "EAU")
        WKNotificationScene(controller: FuelNotification.self, category: "FUEL")
    }
}

final class WatchDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() {
        UNUserNotificationCenter.current().delegate = self
        WatchModel.shared.activate()
    }
    /// Appelé quand l'iPhone lance l'app de la montre au début d'une séance.
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        WatchModel.shared.activate()
        WorkoutKeeper.shared.start(workoutConfiguration)
    }
}
