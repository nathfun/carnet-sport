import Foundation
#if os(iOS) || os(watchOS)
import WidgetKit
#endif

/// Une collation ou une prise de protéines, telle que l'iPhone l'a calculée.
struct WristTake: Codable, Equatable, Identifiable {
    var k, n: String
    var e: String?
    var at: Double
    var start: Double?
    var p: Int
    var why: String?
    /// 0 à prendre, 1 prise, 2 passée.
    var st: Int
    var until: Double?
    var shake: Bool?
    var id: String { k }
    var due: Date { Date(timeIntervalSince1970: max(at, until ?? 0) / 1000) }
    var title: String { k == "pre" ? "Collation" : k == "post" ? "Protéines" : "Collation du jour" }
    var hour: String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: due), m = c.minute ?? 0
        return "\(c.hour ?? 0) h" + (m > 0 ? String(format: " %02d", m) : "")
    }
}

/// L'eau (en verres de 25 cl) et les collations du jour, sur la montre et son cadran.
struct WristFuel: Codable, Equatable {
    var day: String
    var n, goal, base: Int
    var done: Bool
    var takes: [WristTake]

    static func key(_ d: Date) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = .current
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    /// Après minuit, sans nouvelles de l'iPhone : on repart de zéro verre, sans inventer de collation.
    func on(_ d: Date) -> WristFuel {
        let k = Self.key(d)
        return k == day ? self : WristFuel(day: k, n: 0, goal: base, base: base, done: false, takes: [])
    }
    mutating func record(_ what: String, k: String?, n q: Int?, at: Double) {
        self = on(Date(timeIntervalSince1970: at / 1000))
        if what == "drink" { n = min(max(n + (q ?? 1), 0), 40); return }
        guard let i = takes.firstIndex(where: { $0.k == k }) else { return }
        switch what {
        case "take": takes[i].st = 1
        case "skip": takes[i].st = 2
        case "undo": takes[i].st = 0; takes[i].until = 0
        case "later": takes[i].until = at + 30 * 60_000
        default: break
        }
    }
    /// La prochaine chose à prendre. Les protéines d'après séance n'apparaissent qu'une fois la séance finie.
    func next(_ d: Date) -> WristTake? {
        guard day == Self.key(d) else { return nil }
        let now = d.timeIntervalSince1970 * 1000
        return takes.filter { t in
            guard t.st == 0 else { return false }
            if t.k == "pre" { return !done && now < t.at + 3 * 3_600_000 }
            return t.k == "post" ? done : true
        }.min { $0.due < $1.due }
    }
    var part: Double { goal > 0 ? min(Double(n) / Double(goal), 1) : 0 }
    static func liters(_ glasses: Int) -> String {
        let cl = glasses * 25, r = cl % 100
        return r == 0 ? "\(cl / 100)" : r % 10 == 0 ? "\(cl / 100),\(r / 10)" : "\(cl / 100),\(r)"
    }
    #if os(watchOS)
    static let store = "wristFuel", kind = "CarnetWater"
    static func read() -> WristFuel? { Brief.storage?.data(forKey: store).flatMap { try? JSONDecoder().decode(WristFuel.self, from: $0) } }
    static func publish(_ f: WristFuel?) {
        guard let d = Brief.storage, read() != f else { return }
        if let f { d.set(try? JSONEncoder().encode(f), forKey: store) } else { d.removeObject(forKey: store) }
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
    #endif
}

struct Brief:Codable,Equatable {
    let next:String
    let at:Double?
    let flame:Int
    let volume:Int
    // séance du jour et semaine (widgets de l'iPhone)
    var kind:String?
    var today:String?
    var sub:String?
    var state:String?
    var week:[Int]?
    var sessions:Int?
    var goal:Int?
    var sid:String?
    var palette:String?
    #if os(iOS) || os(watchOS)
    static let key="trainingBrief"
    static var group:String {
        let id=Bundle.main.bundleIdentifier ?? ""
        if id.hasPrefix("com.nathfun.sport") { return "group.com.nathfun.sport" }
        if id.hasPrefix("com.nathfun.solo") { return "group.com.nathfun.solo" }
        return id.hasPrefix("com.nathfun.carnettest") ? "group.com.nathfun.carnettest" : "group.com.nathfun.carnetsport"
    }
    static var storage:UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group) != nil else { return nil }
        return UserDefaults(suiteName:group)
    }
    static func read()->Brief? {
        guard let data=storage?.data(forKey:key) else {return nil}
        return try? JSONDecoder().decode(Brief.self,from:data)
    }
    static func publish(_ value:Brief?) {
        guard let defaults=storage,read() != value else{return}
        if let value { defaults.set(try? JSONEncoder().encode(value),forKey:key) }
        else {defaults.removeObject(forKey:key)}
        WidgetCenter.shared.reloadAllTimelines()
    }
    #endif
}
