import HealthKit
import SwiftUI
import WatchKit

@main
struct CarnetWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchDelegate.self) var delegate
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

final class WatchDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() { WatchModel.shared.activate() }
    /// Appelé quand l'iPhone lance l'app de la montre au début d'une séance.
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        WatchModel.shared.activate()
        WorkoutKeeper.shared.start(workoutConfiguration)
    }
}
