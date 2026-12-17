import Foundation
import HealthKit

/// Séance « Musculation » côté montre : garde l'app active pendant la séance, donne le cardio,
/// et enregistre la séance dans l'app Forme à la fin.
final class WorkoutKeeper: NSObject, ObservableObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    static let shared = WorkoutKeeper()
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    @Published private(set) var running = false
    @Published private(set) var heartRate: Double = 0

    private static var strength: HKWorkoutConfiguration {
        let c = HKWorkoutConfiguration()
        c.activityType = .traditionalStrengthTraining
        c.locationType = .indoor
        return c
    }

    func start(_ cfg: HKWorkoutConfiguration?) {
        guard session == nil, HKHealthStore.isHealthDataAvailable() else { return }
        let c = cfg ?? Self.strength
        if let sid=WatchModel.shared.state.current?.sid {
            if sid=="indoor-run" { c.activityType = .running }
            if sid=="indoor-bike" { c.activityType = .cycling }
        }
        Task { @MainActor in
            let share: Set<HKSampleType> = [HKObjectType.workoutType()]
            let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)]
            try? await store.requestAuthorization(toShare: share, read: read)
            guard session == nil else { return }
            do {
                let s = try HKWorkoutSession(healthStore: store, configuration: c)
                let b = s.associatedWorkoutBuilder()
                b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: c)
                s.delegate = self
                b.delegate = self
                session = s
                builder = b
                let now = Date()
                s.startActivity(with: now)
                try await b.beginCollection(at: now)
                running = true
            } catch {
                session = nil
                builder = nil
                running = false
            }
        }
    }

    func stop(save: Bool) {
        guard let s = session, let b = builder else { return }
        s.end()
        Task { @MainActor in
            try? await b.endCollection(at: Date())
            #if CARNET_TEST
            b.discardWorkout()
            #else
            if save { _ = try? await b.finishWorkout() } else { b.discardWorkout() }
            #endif
            session = nil
            builder = nil
            running = false
            heartRate = 0
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState, date: Date) {}
    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async { self.session = nil; self.builder = nil; self.running = false }
    }
    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let hr = HKQuantityType(.heartRate)
        guard collectedTypes.contains(hr), let q = workoutBuilder.statistics(for: hr)?.mostRecentQuantity() else { return }
        let bpm = q.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        let energy = workoutBuilder.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        DispatchQueue.main.async { self.heartRate = bpm; WatchModel.shared.pulse(bpm,kcal:energy) }
    }
}
