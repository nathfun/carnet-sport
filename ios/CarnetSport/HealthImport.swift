import Foundation
import HealthKit
import CoreLocation

@MainActor
final class HealthImport {
    static let shared = HealthImport()
    private let store = HKHealthStore()
    private var running = false
    private let mass = HKQuantityType(.bodyMass)
    private let heart = HKQuantityType(.heartRate)
    private let route = HKSeriesType.workoutRoute()
    private let workouts = HKObjectType.workoutType()

    private func samples<T:HKSample>(_ type:HKSampleType, _ predicate:NSPredicate, limit:Int=HKObjectQueryNoLimit) async throws -> [T] {
        try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key:HKSampleSortIdentifierStartDate,ascending:false)
            store.execute(HKSampleQuery(sampleType:type,predicate:predicate,limit:limit,sortDescriptors:[sort]) { _,items,error in
                if let error { continuation.resume(throwing:error) }
                else { continuation.resume(returning:items as? [T] ?? []) }
            })
        }
    }

    private func locations(_ track:HKWorkoutRoute) async throws -> [CLLocation] {
        try await withCheckedThrowingContinuation { continuation in
            var points = [CLLocation]()
            store.execute(HKWorkoutRouteQuery(route:track) { _,chunk,done,error in
                if let error { continuation.resume(throwing:error); return }
                points.append(contentsOf:chunk ?? [])
                if done { continuation.resume(returning:points) }
            })
        }
    }

    func sync(request:Bool) async {
        let ui=PhoneUI.shared
        guard !running,HKHealthStore.isHealthDataAvailable(),let owner=ui.session.owner else { return }
        let prefs=UserDefaults.standard
        if !request && (prefs.string(forKey:"healthOwner") != owner || !prefs.bool(forKey:"healthAuto")) { return }
        running=true
        defer { running=false }
        ui.notice="Lecture de Santé…"
        let gps=prefs.bool(forKey:"healthGPS")
        do {
            if request {
                var types:Set<HKObjectType>=[workouts,mass,heart,HKQuantityType(.distanceWalkingRunning),HKQuantityType(.distanceCycling),HKQuantityType(.activeEnergyBurned)]
                if gps { types.insert(route) }
                try await store.requestAuthorization(toShare:[],read:types)
                prefs.set(owner,forKey:"healthOwner")
            }
            let start=Calendar.current.date(byAdding:.day,value:-30,to:Date())!
            let period=HKQuery.predicateForSamples(withStart:start,end:Date(),options:.strictStartDate)
            let weights:[HKQuantitySample]=try await samples(mass,period)
            let rows=weights.map { ["t":$0.startDate.timeIntervalSince1970*1000,"kg":$0.quantity.doubleValue(for:.gramUnit(with:.kilo))] }
            let list:[HKWorkout]=try await samples(workouts,period)
            var entries=[[String:Any]]()
            for w in list where w.workoutActivityType == .running || w.workoutActivityType == .cycling {
                let run=w.workoutActivityType == .running
                let dist=w.statistics(for:HKQuantityType(run ? .distanceWalkingRunning : .distanceCycling))?.sumQuantity()?.doubleValue(for:.meter()) ?? 0
                let cal=w.statistics(for:HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for:.kilocalorie()) ?? 0
                let elev=(w.metadata?[HKMetadataKeyElevationAscended] as? HKQuantity)?.doubleValue(for:.meter()) ?? 0
                let interval=HKQuery.predicateForSamples(withStart:w.startDate,end:w.endDate,options:.strictStartDate)
                let hr:[HKQuantitySample]=(try? await samples(heart,interval)) ?? []
                let beats=hr.reversed().map { [$0.startDate.timeIntervalSince1970*1000,$0.quantity.doubleValue(for:HKUnit.count().unitDivided(by:.minute()))] }
                var coords=[[Double]]()
                if gps {
                    let tracks:[HKWorkoutRoute]=(try? await samples(route,HKQuery.predicateForObjects(from:w))) ?? []
                    for track in tracks {
                        let pts=(try? await locations(track)) ?? []
                        let step=max(1,pts.count/3000)
                        for i in stride(from:0,to:pts.count,by:step) {
                            let p=pts[i]
                            coords.append([p.timestamp.timeIntervalSince1970*1000,p.coordinate.latitude,p.coordinate.longitude,p.altitude])
                        }
                    }
                }
                entries.append(["id":"imp_hk_"+w.uuid.uuidString,"kind":run ? "run":"bike","start":w.startDate.timeIntervalSince1970*1000,"end":w.endDate.timeIntervalSince1970*1000,"sec":w.duration,"dist":dist,"cal":cal,"elev":elev,"beats":beats,"coords":coords])
            }
            guard ui.session.owner == owner else { return }
            NativeBridge.shared.invoke("health",["owner":owner,"weights":rows,"entries":entries])
        } catch { ui.notice=error.localizedDescription }
    }
}
