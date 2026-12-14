import Foundation

/// État de la séance en cours, envoyé par l'app web (native.js) puis relayé à la montre.
/// Les dates sont en millisecondes depuis 1970, comme en JavaScript.
struct WorkoutState: Codable, Equatable {
    var active: Bool
    var session: String?
    var start: Double?
    var exercise: String?
    var exIndex: Int?
    var exCount: Int?
    var setIndex: Int?
    var setCount: Int?
    var exDone: Bool?
    var kg: String?
    var reps: String?
    var restFor: Double?
    var restEnd: Double?
    var restTotal: Double?
    var done: Int?
    var total: Int?
    var next: String?
    var restMsg: String?

    static let idle = WorkoutState(active: false)

    var restEndDate: Date? { restEnd.map { Date(timeIntervalSince1970: $0 / 1000) } }
    var isResting: Bool { (restEndDate ?? .distantPast) > Date() }

    /// Ligne « Série 2/4 · 40 kg × 10 »
    var detail: String {
        guard let s = setIndex, let n = setCount, n > 0 else { return session ?? "Séance" }
        var t = "Série \(s)/\(n)"
        if let kg = kg, !kg.isEmpty { t += " · \(kg) kg" }
        if let r = reps, !r.isEmpty { t += (kg?.isEmpty ?? true) ? " · \(r) reps" : " × \(r)" }
        return t
    }

    func encoded() -> Data? { try? JSONEncoder().encode(self) }
    static func decode(_ d: Data) -> WorkoutState? { try? JSONDecoder().decode(WorkoutState.self, from: d) }

    /// Mise à jour immédiate côté montre, avant la réponse de l'iPhone.
    mutating func applyLocally(_ action: String) {
        let now = Date().timeIntervalSince1970 * 1000
        switch action {
        case "validate":
            guard let s = setIndex, let n = setCount else { return }
            done = (done ?? 0) + 1
            let rest = restFor ?? 90
            restEnd = now + rest * 1000
            restTotal = rest
            if s < n { setIndex = s + 1 } else { exDone = true }
        case "plus15":
            if let e = restEnd, e > now { restEnd = e + 15_000; restTotal = (restTotal ?? 0) + 15 }
        case "skipRest":
            restEnd = nil
        default: break
        }
    }
}
