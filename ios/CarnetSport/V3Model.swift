import SwiftUI
import Combine

/// Données des écrans natifs (V3), envoyées par native.js dans `screen.v3`.
/// Décodées à part du reste : si un champ manque, l'app garde l'affichage web.
struct V3: Decodable {
    struct User: Decodable { var name: String = "Moi"; var handle: String = ""; var since: Double = 0 }
    struct Template: Decodable, Identifiable { let id: String; let name: String; let count: Int; let minutes: Int; let muscles: [String] }
    struct Upcoming: Decodable, Identifiable {
        let day, name, kind, sid, sub: String
        var id: String { day + name }
    }
    struct Home: Decodable {
        var planned: Template?
        var week: [Int] = []
        var flame = 0, sessions = 0, goal = 1
        var runKm: Double = 0
        var volume = 0
        var upcoming: [Upcoming] = []
    }
    struct Entry: Decodable, Identifiable { let id, name, kind, sub: String; let at: Double }
    struct Progress: Decodable {
        var month = ""
        var gym = 0
        var run: Double = 0
        var bike: Double = 0
        var minutes = 0
        var weekly: [Int] = []
        var recent: [Entry] = []
    }
    struct Weight: Decodable, Identifiable { let t, kg: Double; var id: Double { t } }
    struct Me: Decodable {
        var sessions = 0, records = 0
        var weights: [Weight] = []
        var weight: Double = 0
        var delta: Double = 0
    }
    struct Drop: Decodable, Hashable { let kg, r: String }
    struct SetRow: Decodable, Identifiable, Hashable {
        let t, kg, r: String
        let ok, pr: Bool
        let drops: [Drop]
        var id: String { "\(t)\(kg)\(r)\(ok)" }
    }
    struct Exercise: Decodable {
        let id, n: String
        let muscles: [String]
        let reps: String
        let rest: Int
        let superset: String
        let tech: [String]
        let hint: String
    }
    struct PlanItem: Decodable, Identifiable { let n: String; let done, count: Int; let ss: Bool; var id: String { n } }
    struct Workout: Decodable {
        let id: String
        let index, total: Int
        let name: String
        let start: Double
        let ex: Exercise
        let sets: [SetRow]
        let previous, next: String
        let plan: [PlanItem]
        let note: String
    }
    var user = User()
    var home = Home()
    var templates: [Template] = []
    var progress = Progress()
    var me = Me()
    var workout: Workout?

    enum CodingKeys: String, CodingKey { case user, home, templates, progress, me, workout }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = (try? c.decode(User.self, forKey: .user)) ?? User()
        home = (try? c.decode(Home.self, forKey: .home)) ?? Home()
        templates = (try? c.decode([Template].self, forKey: .templates)) ?? []
        progress = (try? c.decode(Progress.self, forKey: .progress)) ?? Progress()
        me = (try? c.decode(Me.self, forKey: .me)) ?? Me()
        workout = try? c.decode(Workout.self, forKey: .workout)
    }
}

/// État partagé des écrans V3 (données + images de démonstration reçues de la vue web).
final class V3Store: ObservableObject {
    static let shared = V3Store()
    @Published var data: V3?
    @Published var media: [String: UIImage] = [:]
    private var asked = Set<String>()

    func receive(_ raw: Any?) {
        guard let raw, let json = try? JSONSerialization.data(withJSONObject: raw),
              let v = try? JSONDecoder().decode(V3.self, from: json) else { return }
        data = v
        if let id = v.workout?.ex.id, !asked.contains(id) {
            asked.insert(id)
            PhoneUI.shared.command("media", id)
        }
    }
    /// Une image de démonstration (photo ou GIF : on garde la première image du GIF).
    func receiveMedia(_ body: [String: Any]) {
        guard let id = body["id"] as? String, let s = body["data"] as? String,
              let comma = s.firstIndex(of: ","), let bytes = Data(base64Encoded: String(s[s.index(after: comma)...])),
              let img = UIImage(data: bytes) else { return }
        media[id] = img
    }
}

/// Petites aides de mise en forme.
enum Fmt {
    static func kg(_ s: String) -> String {
        guard let v = Double(s.replacingOccurrences(of: ",", with: ".")) else { return s }
        return v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }
    static func num(_ v: Double, _ digits: Int = 1) -> String {
        let f = NumberFormatter(); f.locale = Locale(identifier: "fr_FR"); f.maximumFractionDigits = digits; f.minimumFractionDigits = 0
        return f.string(from: NSNumber(value: v)) ?? "\(v)"
    }
    static func tons(_ kg: Int) -> String { kg >= 1000 ? num(Double(kg) / 1000) + " t" : "\(kg) kg" }
    static func minutes(_ m: Int) -> String { m >= 60 ? "\(m / 60) h \(String(format: "%02d", m % 60))" : "\(m) min" }
    static func emoji(_ kind: String) -> String { kind == "run" ? "🏃" : kind == "bike" ? "🚴" : "🏋️" }
}
