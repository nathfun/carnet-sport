import Foundation
import HealthKit
import WatchConnectivity
import CoreLocation
import UIKit

/// Apple Santé, dans les deux sens :
/// - on lit le corps (poids, masse grasse, masse maigre, IMC), par exemple envoyés par la balance Renpho ;
/// - on importe les courses et sorties vélo (Apple Watch, Garmin, Polar… y copient tous leurs sorties),
///   avec le cardio et le tracé — sauf pour l'administrateur, dont les sorties arrivent par Strava (pas de doublons) ;
/// - on écrit les séances de muscu (quand la montre ne l'a pas déjà fait).
@MainActor
final class HealthImport {
    static let shared = HealthImport()
    private let store = HKHealthStore()
    private var running = false
    private let mass = HKQuantityType(.bodyMass)
    private let fat = HKQuantityType(.bodyFatPercentage)
    private let lean = HKQuantityType(.leanBodyMass)
    private let bmi = HKQuantityType(.bodyMassIndex)
    private let energy = HKQuantityType(.activeEnergyBurned)
    private let heart = HKQuantityType(.heartRate)
    private let route = HKSeriesType.workoutRoute()
    /// Les sorties viennent de Santé pour tout le monde, sauf l'admin, relié à Strava. Dans la version Proches, Strava n'existe pas : Santé pour tous.
    var importCardio: Bool { AppMode.proches || V3Store.shared.data?.user.admin != true }

    private func workoutsIn(_ predicate: NSPredicate) async throws -> [HKWorkout] {
        try await withCheckedThrowingContinuation { c in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            store.execute(HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, items, error in
                if let error { c.resume(throwing: error) } else { c.resume(returning: items as? [HKWorkout] ?? []) }
            })
        }
    }
    private func routes(_ w: HKWorkout) async throws -> [HKWorkoutRoute] {
        try await withCheckedThrowingContinuation { c in
            store.execute(HKSampleQuery(sampleType: route, predicate: HKQuery.predicateForObjects(from: w), limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, items, error in
                if let error { c.resume(throwing: error) } else { c.resume(returning: items as? [HKWorkoutRoute] ?? []) }
            })
        }
    }
    private func locations(_ track: HKWorkoutRoute) async throws -> [CLLocation] {
        try await withCheckedThrowingContinuation { c in
            var points = [CLLocation]()
            store.execute(HKWorkoutRouteQuery(route: track) { _, chunk, done, error in
                if let error { c.resume(throwing: error); return }
                points.append(contentsOf: chunk ?? [])
                if done { c.resume(returning: points) }
            })
        }
    }
    /// Mesures détaillées d'une sortie (cardio, cadence, puissance, distance) : fin de la mesure, valeur, durée en secondes.
    private func series(_ type: HKQuantityType, _ unit: HKUnit, _ w: HKWorkout, own: Bool) async -> [(Date, Double, Double)] {
        var parts = [HKQuery.predicateForSamples(withStart: w.startDate, end: w.endDate, options: .strictStartDate)]
        // Même appareil que la sortie : l'iPhone et la montre comptent tous les deux les pas, on ne les additionne pas.
        if own { parts.append(HKQuery.predicateForObjects(from: Set([w.sourceRevision.source]))) }
        let q = HKQuantitySeriesSampleQueryDescriptor(predicate: .quantitySample(type: type, predicate: NSCompoundPredicate(andPredicateWithSubpredicates: parts)), options: .orderByQuantitySampleStartDate)
        var out = [(Date, Double, Double)]()
        do { for try await x in q.results(for: store) { out.append((x.dateInterval.end, x.quantity.doubleValue(for: unit), x.dateInterval.duration)) } } catch { return [] }
        return out.sorted { $0.0 < $1.0 }
    }
    private func rides(_ period: NSPredicate) async -> [HKWorkout] {
        guard importCardio, let list = try? await workoutsIn(period) else { return [] }
        return list.filter { $0.workoutActivityType == .running || $0.workoutActivityType == .cycling }
    }
    private func ident(_ w: HKWorkout) -> String { "imp_hk_" + w.uuid.uuidString }
    private func doneKey(_ owner: String) -> String { "healthDone2-" + owner } // 2 : tout est relu une fois, pour compléter les sorties sans carte
    /// L'app a bien reçu ces sorties : on ne les relira plus à chaque ouverture.
    func imported(_ ids: [String], _ owner: String) {
        guard !ids.isEmpty else { return }
        let k = doneKey(owner), old = UserDefaults.standard.stringArray(forKey: k) ?? []
        UserDefaults.standard.set(Array(Set(old).union(ids)), forKey: k)
    }

    /// Une sortie complète, au format attendu par la page (native.js › healthRun).
    private func entry(_ w: HKWorkout) async -> [String: Any] {
        let ms: (Date) -> Double = { $0.timeIntervalSince1970 * 1000 }
        let run = w.workoutActivityType == .running, perMin = HKUnit.count().unitDivided(by: .minute())
        let distType = HKQuantityType(run ? .distanceWalkingRunning : .distanceCycling)
        let dist = w.statistics(for: distType)?.sumQuantity()?.doubleValue(for: .meter()) ?? 0
        let cal = w.statistics(for: energy)?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
        let elev = (w.metadata?[HKMetadataKeyElevationAscended] as? HKQuantity)?.doubleValue(for: .meter()) ?? 0
        var beats = await series(heart, perMin, w, own: true)
        if beats.isEmpty { beats = await series(heart, perMin, w, own: false) }
        var cad = [[Double]]()
        if run {
            for s in await series(HKQuantityType(.stepCount), .count(), w, own: true) where s.2 > 0 { cad.append([ms(s.0), s.1 / s.2 * 60]) }
        } else {
            for s in await series(HKQuantityType(.cyclingCadence), perMin, w, own: false) { cad.append([ms(s.0), s.1]) }
        }
        var watts = [[Double]]()
        for s in await series(HKQuantityType(run ? .runningPower : .cyclingPower), .watt(), w, own: run) { watts.append([ms(s.0), s.1]) }
        var coords = [[Double]]()
        for track in (try? await routes(w)) ?? [] {
            let pts = (try? await locations(track)) ?? []
            let step = max(1, pts.count / 3000)
            for i in stride(from: 0, to: pts.count, by: step) {
                let p = pts[i]; coords.append([ms(p.timestamp), p.coordinate.latitude, p.coordinate.longitude, p.altitude])
            }
        }
        // Tapis ou home-trainer : pas de GPS, la distance mesurée fait l'analyse.
        var steps = [[Double]]()
        if coords.count < 10 { for s in await series(distType, .meter(), w, own: true) { steps.append([ms(s.0), s.1]) } }
        let pulse: [[Double]] = beats.map { [ms($0.0), $0.1] }
        return ["id": ident(w), "kind": run ? "run" : "bike", "start": ms(w.startDate), "end": ms(w.endDate),
                "sec": w.duration, "dist": dist, "cal": cal, "elev": elev, "beats": pulse, "coords": coords,
                "cad": cad, "watts": watts, "steps": steps]
    }

    // MARK: à qui est la Santé de cet iPhone ?

    /// Santé appartient au propriétaire de l'iPhone, pas au compte ouvert dans l'app, et iOS ne redemande pas l'accès quand on change de compte.
    /// On retient donc quel compte est celui du propriétaire : un proche qui se connecte ici ne reçoit pas ses sorties.
    private static let holderKey = "healthHolder"
    private var holders: Set<String> {
        let d = UserDefaults.standard
        if let h = d.string(forKey: Self.holderKey) { return [h] }
        // Avant cette protection : tous les comptes qui ont déjà lu Santé sur cet iPhone.
        return Set(d.dictionaryRepresentation().filter { $0.key == "healthOwner" || $0.key.hasPrefix("healthOwner@") }.compactMap { $0.value as? String })
    }
    /// Vrai si ce compte peut lire la Santé de cet iPhone. `ask` : la personne vient de le demander.
    private func owns(_ owner: String, ask: Bool) async -> Bool {
        let d = UserDefaults.standard, h = holders
        if h.isEmpty || h == [owner] { d.set(owner, forKey: Self.holderKey); return true }
        // Plusieurs comptes l'ont déjà lue : on pose la question une fois, même sans demande.
        guard ask || (h.count > 1 && h.contains(owner)) else { return false }
        let who = h.count == 1 ? "du compte @\(h.first ?? "")" : "d'un autre compte"
        guard let yes = await choose("Cet iPhone est à toi ?", "L'app Santé de cet iPhone a déjà servi pour les sorties \(who). Si l'iPhone n'est pas à toi, n'importe rien : tu recevrais les sorties et le poids de son propriétaire.", no: "Non, ne rien importer", yes: "Oui, c'est mon iPhone") else { return false }
        if yes { d.set(owner, forKey: Self.holderKey) } else { d.set(false, forKey: "healthAuto") }
        return yes
    }
    /// Une question à deux réponses. Rien si l'écran est déjà occupé par une autre.
    private func choose(_ title: String, _ message: String, no: String, yes: String) async -> Bool? {
        guard var top = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController else { return nil }
        while let next = top.presentedViewController { top = next }
        guard !top.isBeingDismissed, !(top is UIAlertController) else { return nil }
        return await withCheckedContinuation { c in
            let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: no, style: .cancel) { _ in c.resume(returning: false) })
            a.addAction(UIAlertAction(title: yes, style: .default) { _ in c.resume(returning: true) })
            top.present(a, animated: true)
        }
    }

    /// Une seule fois, au premier import : c'est la personne qui décide si ses amis voient ses sorties.
    private func askShare() async {
        guard !AppMode.solo, UserDefaults.standard.object(forKey: "healthShare") == nil,
              let yes = await choose("Montrer tes sorties à tes amis ?", "Ils verront la distance, la durée et le dénivelé. Jamais la carte ni ton cardio. Tu peux changer d'avis dans Réglages › Apple Santé.", no: "Non, seulement moi", yes: "Oui, les montrer") else { return }
        UserDefaults.standard.set(yes, forKey: "healthShare")
    }

    private func samples(_ type: HKSampleType, _ predicate: NSPredicate) async throws -> [HKQuantitySample] {
        try await withCheckedThrowingContinuation { c in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            store.execute(HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, items, error in
                if let error { c.resume(throwing: error) } else { c.resume(returning: items as? [HKQuantitySample] ?? []) }
            })
        }
    }

    /// Demande l'accès (lecture du corps, écriture des séances).
    func authorize() async throws {
        var read: Set<HKObjectType> = [mass, fat, lean, bmi]
        if importCardio { read.formUnion([HKObjectType.workoutType(), heart, route, energy, HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling),
            HKQuantityType(.stepCount), HKQuantityType(.runningPower), HKQuantityType(.cyclingPower), HKQuantityType(.cyclingCadence)]) }
        try await store.requestAuthorization(toShare: [HKObjectType.workoutType(), energy], read: read)
        UserDefaults.standard.set(true, forKey: "healthAuto")
    }

    private static func traced(_ e: [String: Any]) -> Bool { (e["coords"] as? [[Double]] ?? []).count >= 10 }

    /// Cherche dans Santé la carte et les courbes d'une seule sortie. Renvoie ce qui manque, en clair, ou rien si elles arrivent.
    func detail(of id: String, start: Double, run: Bool) async -> String? {
        guard HKHealthStore.isHealthDataAvailable(), let owner = PhoneUI.shared.session.owner else { return "Apple Santé n'est pas disponible sur cet appareil." }
        guard !running else { return "Une lecture de Santé est déjà en cours. Réessaie dans une minute." }
        running = true
        defer { running = false }
        guard await owns(owner, ask: true) else { return "Santé n'a pas été lue : cet iPhone est celui d'un autre compte." }
        do {
            try await authorize()
            UserDefaults.standard.set(owner, forKey: "healthOwner")
            // La montre et l'app de sport ne démarrent pas toujours à la même seconde.
            let t = Date(timeIntervalSince1970: start / 1000)
            let around = HKQuery.predicateForSamples(withStart: t.addingTimeInterval(-600), end: t.addingTimeInterval(600), options: .strictStartDate)
            let found = try await workoutsIn(around).filter { $0.workoutActivityType == (run ? .running : .cycling) }
            guard !found.isEmpty else {
                return "Apple Santé ne donne pas cette sortie. Vérifie l'accès : app Santé, ta photo, Apps, \(AppMode.name), puis active tout."
            }
            var best: [String: Any]?
            for w in found {
                let e = await entry(w)
                if Self.traced(e) { best = e; break }
                if best == nil, (e["steps"] as? [[Double]] ?? []).count >= 10 { best = e }
            }
            guard var e = best else {
                let from = Set(found.map { $0.sourceRevision.source.name }).sorted().joined(separator: ", ")
                return "Apple Santé a cette sortie (\(from)), mais sans carte ni mesures. Soit cette app ne les partage pas avec Santé, soit l'accès aux itinéraires est coupé : app Santé, ta photo, Apps, \(AppMode.name)."
            }
            guard PhoneUI.shared.session.owner == owner else { return nil }
            e["target"] = id
            NativeBridge.shared.invoke("health", ["owner": owner, "entries": [e], "share": UserDefaults.standard.bool(forKey: "healthShare")])
            return nil
        } catch { return error.localizedDescription }
    }

    func sync(request: Bool) async {
        let ui = PhoneUI.shared
        guard !running, HKHealthStore.isHealthDataAvailable(), let owner = ui.session.owner else { return }
        let prefs = UserDefaults.standard
        if !request && (prefs.string(forKey: "healthOwner") != owner || !prefs.bool(forKey: "healthAuto")) { return }
        running = true
        defer { running = false }
        guard await owns(owner, ask: request), ui.session.owner == owner else { return }
        if request { ui.notice = "Lecture de Santé…" }
        do {
            if request { try await authorize(); prefs.set(owner, forKey: "healthOwner") }
            let start = Calendar.current.date(byAdding: .day, value: request ? -365 : -60, to: Date())!
            let period = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
            let kg = (try? await samples(mass, period)) ?? []
            let fats = (try? await samples(fat, period)) ?? []
            let leans = (try? await samples(lean, period)) ?? []
            let bmis = (try? await samples(bmi, period)) ?? []
            func near(_ list: [HKQuantitySample], _ d: Date) -> HKQuantitySample? { list.first { abs($0.startDate.timeIntervalSince(d)) < 180 } }
            let ms: (Date) -> Double = { $0.timeIntervalSince1970 * 1000 }
            let weights = kg.map { ["t": ms($0.startDate), "kg": $0.quantity.doubleValue(for: .gramUnit(with: .kilo)), "src": $0.sourceRevision.source.name] as [String: Any] }
            // une ligne de composition par pesée (Renpho écrit tout à la même seconde)
            var comp = [[String: Any]]()
            for f in fats {
                var row: [String: Any] = ["t": ms(f.startDate), "fat": (f.quantity.doubleValue(for: .percent()) * 1000).rounded() / 10]
                if let l = near(leans, f.startDate) { row["lean"] = (l.quantity.doubleValue(for: .gramUnit(with: .kilo)) * 10).rounded() / 10 }
                if let b = near(bmis, f.startDate) { row["bmi"] = (b.quantity.doubleValue(for: .count()) * 10).rounded() / 10 }
                if let w = near(kg, f.startDate) { row["kg"] = w.quantity.doubleValue(for: .gramUnit(with: .kilo)) }
                comp.append(row)
            }
            guard ui.session.owner == owner else { return }
            NativeBridge.shared.invoke("health", ["owner": owner, "weights": weights, "comp": comp])
            // Seulement les sorties nouvelles, par paquets : l'app reste fluide même avec un an d'historique.
            let known = Set(request ? [] : prefs.stringArray(forKey: doneKey(owner)) ?? [])
            let list = await rides(period).filter { !known.contains(ident($0)) }
            if request && !list.isEmpty { await askShare() }
            var pack = [[String: Any]](), n = 0, traced = 0
            for (i, w) in list.enumerated() {
                let e = await entry(w)
                if Self.traced(e) { traced += 1 }
                pack.append(e)
                if pack.count == 5 || i == list.count - 1 {
                    guard ui.session.owner == owner else { return }
                    NativeBridge.shared.invoke("health", ["owner": owner, "entries": pack, "share": prefs.bool(forKey: "healthShare")])
                    n += pack.count; pack = []
                    if request && n < list.count { ui.notice = "Lecture de tes sorties : \(n) sur \(list.count)…" }
                }
            }
            if request { ui.notice = list.isEmpty ? "\(weights.count) pesée(s) lue(s) dans Santé." : "\(list.count) sortie(s) lue(s) dans Santé, dont \(traced) avec la carte, et \(weights.count) pesée(s)." }
        } catch { ui.notice = error.localizedDescription }
    }

    /// Enregistre une séance de muscu dans Santé (anneaux d'activité), sauf si la montre l'a déjà fait.
    func saveStrength(start: Date, end: Date, kg: Double) async {
        let prefs = UserDefaults.standard
        guard HKHealthStore.isHealthDataAvailable(), prefs.object(forKey: "healthWrite") == nil || prefs.bool(forKey: "healthWrite"),
              store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized, end > start else { return }
        // La séance d'un proche ne va pas dans les anneaux du propriétaire de l'iPhone.
        if let owner = PhoneUI.shared.session.owner, !holders.isEmpty, !holders.contains(owner) { return }
        if WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isWatchAppInstalled, prefs.bool(forKey: "watchUsed") { return }
        let hours = end.timeIntervalSince(start) / 3600
        let kcal = 5.0 * max(40, kg) * hours   // musculation modérée : environ 5 MET
        let c = HKWorkoutConfiguration(); c.activityType = .traditionalStrengthTraining; c.locationType = .indoor
        let b = HKWorkoutBuilder(healthStore: store, configuration: c, device: .local())
        do {
            try await b.beginCollection(at: start)
            let q = HKQuantitySample(type: energy, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal), start: start, end: end)
            try await b.addSamples([q])
            try await b.endCollection(at: end)
            _ = try await b.finishWorkout()
        } catch {}
    }
}
