import SwiftUI
import Combine
import ImageIO

/// Données des écrans natifs (V3), envoyées par native.js dans `screen.v3`.
/// Décodées à part du reste : si un champ manque, l'app garde l'affichage web.
struct V3: Decodable {
    struct User: Decodable { var name: String = "Moi"; var handle: String = ""; var admin: Bool? = nil; var since: Double = 0 }
    struct Template: Decodable, Identifiable { let id: String; let name: String; let count: Int; let minutes: Int; let muscles: [String]
        /// Dernière fois que la séance a été faite, en millisecondes. 0 : jamais.
        var last: Double?
    }
    struct Upcoming: Decodable, Identifiable {
        let day, name, kind, sid, sub: String
        var pid: String?; var at: Double?; var note: String?; var moment: String?; var `repeat`: Bool?; var days: [Int]?; var done: Bool?
        var id: String { day + name + (pid ?? "") }
        var plan: Slot? { pid.map { Slot(pid: $0, at: at ?? 0, name: name, kind: kind, sid: sid, sub: sub, note: note ?? "", moment: moment ?? "", repeat: self.repeat ?? false, days: days ?? [], done: done ?? false) } }
    }
    /// Une séance planifiée dans l'agenda.
    struct Slot: Decodable, Identifiable, Hashable {
        let pid: String; let at: Double; let name, kind, sid, sub, note, moment: String; let `repeat`: Bool; let days: [Int]; let done: Bool
        var id: String { pid + "-\(Int(at))" }
    }
    struct Home: Decodable {
        var planned: Template?
        var week: [Int] = []
        var flame = 0, sessions = 0, goal = 1
        var flameBest: FlameBest?
        var runKm: Double = 0
        var volume = 0
        var upcoming: [Upcoming] = []
        var done: [Done]?
        var todayPlans: [Slot]?
    }
    /// La plus longue série. Sans dates, elle est plus ancienne que le journal.
    struct FlameBest: Decodable { var n = 0; var from = 0.0, to = 0.0 }
    struct Done: Decodable, Identifiable { let id, name, kind: String; let at: Double; let min: Int; let km, sec: Double; let vol, prs: Int; let elev: Double; var ex: Int? }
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
        struct Rec: Decodable { let kg: Double; let r: Int; let e1: Double }
        var lastDate: Double?
        var tip: String?
        var equip: String?
        var guide: String?
        var rec: Rec?
        var hist: [Double]?
        var target: Int?
        var sug: Double?
        var deload: Bool?
        var stag: String?
        var coach: CoachTip?
    }
    // Pages supplémentaires
    struct CalDay: Decodable { var k: [String] = []; var n: [String] = []; var p: [String] = []; var i: [String]?; var s: [String]?; var pp: [Slot]? }
    struct Rec: Decodable, Identifiable { let id, n: String; let kg: Double; let r: Int; let e1: Double; let eq: String }
    struct Month: Decodable, Identifiable { let m: String; let t: Double; var id: String { m } }
    struct ExPerf: Decodable, Identifiable { let id, n, rec: String; let hist: [Double] }
    struct GymPerf: Decodable { var count = 0; var tons: Double = 0; var records = 0; var avg = 0; var weeks: [Double] = []; var months: [Month] = []; var e1: [Rec] = []; var ex: [ExPerf] = [] }
    struct CardioPerf: Decodable { var count = 0; var km: Double = 0; var longest: Double = 0; var pace: Double? = 0; var weeks: [Double] = [] }
    struct Perf: Decodable { var gym = GymPerf(); var run = CardioPerf(); var bike = CardioPerf() }
    /// Sports choisis (la muscu est toujours là).
    var hasRun: Bool { settings.sports.lowercased().contains("course") }
    var hasBike: Bool { settings.sports.lowercased().contains("vélo") }
    struct Settings: Decodable { var sports = ""; var pace = ""; var fcmax = 0; var ftp = 0; var perWeek = 1; var exRest = 90; var theme = ""; var objective = ""; var rem: Rem? }
    struct Rem: Codable, Equatable { var before = true, eve = false, flame = true, idle = true, weigh = false; var app: String? }
    struct MEx: Decodable, Identifiable { let id, n: String; let sets: Int; let reps: String; let rest: Int; let ss: Bool; let m: [String] }
    struct Model: Decodable, Identifiable { let id: String; let ex: [MEx]; let last: Double }
    struct FoodRow: Decodable { let n, e: String; let g, kcal: Double; let m: String }
    struct Nutri: Decodable { var kcal: Double = 0, p: Double = 0, g: Double = 0, l: Double = 0, tk: Double = 2500, tp: Double = 120, tg: Double = 300, tl: Double = 70; var water = 0; var rows: [FoodRow] = [] }
    struct Badge: Decodable, Identifiable { let id, f: String; let t: Int; let i, n, d: String; let won: Double; let prog: Double }
    struct Challenge: Decodable { let n, month: String; let left: Int; let v, g: Double; let u: String; let done: Bool }
    struct Badges: Decodable { var list: [Badge] = []; var ch: Challenge? }
    struct Meas: Decodable {
        var t = 0.0, bras = 0.0, taille = 0.0, cuisses = 0.0, poitrine = 0.0
        enum K: String, CodingKey { case t, bras, taille, cuisses, poitrine }
        init(from dec: Decoder) throws {
            let c = try dec.container(keyedBy: K.self)
            func g(_ k: K) -> Double { ((try? c.decodeIfPresent(Double.self, forKey: k)) ?? nil) ?? 0 }
            t = g(.t); bras = g(.bras); taille = g(.taille); cuisses = g(.cuisses); poitrine = g(.poitrine)
        }
    }
    struct Comp: Decodable { let t, fat, lean, bmi: Double }
    struct Body: Decodable { var weights: [Weight] = []; var meas: [Meas] = []; var logs: [Double] = []; var comp: [Comp]? }
    struct PVTile: Decodable { let l, v, s: String }
    struct PVChart: Decodable { let t: String; let v: [Double]; let x: [String]; let f, n: String; var goal: Double?; var inv: Bool? }
    struct PVRec: Decodable { let e, l, v, s: String; var id: String? }
    struct PVRow: Decodable, Identifiable { let id, t, s, v, v2: String }
    struct PVFrise: Decodable { let d, t: String; var id: String? }
    struct PVLast: Decodable, Identifiable { let id, e, t, s: String }
    struct ExLast: Decodable { let t: Double; let sets: [ExoSet] }
    struct ExInfoRec: Decodable { let kg: Double; let r: Int; let e1, t: Double }
    struct ExInfo: Decodable { let id, n, m, eq, kind, scheme: String; let rest: Int; let tip, guide, q: String; var rec: ExInfoRec?; let count: Int; var last: ExLast?; let spark: [Double]; let inProgram: [String] }
    struct ExoItem: Decodable, Identifiable { let id, n, m: String; let at: Double; let count: Int; let rec: String; let e1: Double; let spark: [Double] }
    struct KR: Decodable { let kg: Double; let r: Int }
    struct ExoRec: Decodable { let kg: Double; let r: Int; let t, e1, bw: Double }
    struct ExoPt: Decodable { let t, kg: Double; let r: Int }
    struct ExoSet: Decodable { let kg: Double; let r: Int; let w: Bool }
    struct ExoSess: Decodable { let t: Double; let lid: String; let vol: Double; let sets: [ExoSet] }
    struct Exo: Decodable { let id, n: String; var since: Double?; var best: KR?; var delta: Double?; var rec: ExoRec?; var pts: [ExoPt]?; var hist: [ExoSess]? }
    struct PView: Decodable { var empty = true; var tiles: [PVTile] = []; var charts: [PVChart] = []; var recs: [PVRec] = []; var rows: [PVRow] = []; var frise: [PVFrise]?; var last: [PVLast] = []; var exos: [ExoItem]? }
    struct MonthR: Decodable { let name: String; let gym, gymPrev: Int; let vol, volPrev: Double; let prs: Int; let run, bike: Double; let minutes: Int; let weeks: [Double]; let w0, w1: Double }
    struct WeekR: Decodable { let gym: Int; let run, bike: Double; let minutes: Int; let vol: Double; let goal: Int }
    struct PV: Decodable { var run: PView?; var bike: PView?; var gym: PView?; var month: MonthR?; var week: WeekR? }
    struct LibEx: Decodable, Identifiable, Hashable {
        let id, n, m, eq: String
        /// Faisable avec le matériel de sa salle (vrai si aucune salle n'est réglée) ; z : zone à surligner pour les étirements.
        var ok: Bool?; var z: String?
        var zone: String { (z ?? "").isEmpty ? m : z! }
        static let muscles = ["Pecs", "Dos", "Épaules", "Biceps", "Triceps", "Quadriceps", "Ischios", "Fessiers", "Mollets", "Abdos", "Avant-bras", "Cardio", "Mobilité"]
    }
    var pv = PV()
    var lib: [LibEx] = []
    var cal: [String: CalDay] = [:]
    var perf = Perf()
    var records: [Rec] = []
    var settings = Settings()
    var models: [Model] = []
    var nutri: Nutri?
    var badges = Badges()
    var body = Body()
    var goals: [Goal] = []
    var recaps: [RecapRef] = []
    struct Goal: Decodable, Identifiable, Equatable { let id, type, title, curTxt, tgtTxt, startTxt, ex: String; let cur, target, start, eta, created: Double; let pct: Int; let done: Bool }
    struct RecapRef: Decodable, Identifiable, Hashable { let kind: String; let y, m: Int; let label: String; let hot: Bool; var id: String { "\(kind)-\(y)-\(m)" } }

    var user = User()
    var home = Home()
    var templates: [Template] = []
    var progress = Progress()
    var me = Me()
    var workout: Workout?

    enum CodingKeys: String, CodingKey { case user, home, templates, progress, me, workout, cal, perf, records, settings, models, nutri, badges, body, pv, lib, goals, recaps }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = (try? c.decode(User.self, forKey: .user)) ?? User()
        home = (try? c.decode(Home.self, forKey: .home)) ?? Home()
        templates = (try? c.decode([Template].self, forKey: .templates)) ?? []
        progress = (try? c.decode(Progress.self, forKey: .progress)) ?? Progress()
        me = (try? c.decode(Me.self, forKey: .me)) ?? Me()
        workout = try? c.decode(Workout.self, forKey: .workout)
        cal = (try? c.decode([String: CalDay].self, forKey: .cal)) ?? [:]
        perf = (try? c.decode(Perf.self, forKey: .perf)) ?? Perf()
        records = (try? c.decode([Rec].self, forKey: .records)) ?? []
        settings = (try? c.decode(Settings.self, forKey: .settings)) ?? Settings()
        models = (try? c.decode([Model].self, forKey: .models)) ?? []
        nutri = try? c.decode(Nutri.self, forKey: .nutri)
        badges = (try? c.decode(Badges.self, forKey: .badges)) ?? Badges()
        body = (try? c.decode(Body.self, forKey: .body)) ?? Body()
        pv = (try? c.decode(PV.self, forKey: .pv)) ?? PV()
        lib = (try? c.decode([LibEx].self, forKey: .lib)) ?? []
        goals = (try? c.decode([Goal].self, forKey: .goals)) ?? []
        recaps = (try? c.decode([RecapRef].self, forKey: .recaps)) ?? []
    }
}

/// État partagé des écrans V3 (données + démonstrations reçues de la vue web).
final class V3Store: ObservableObject {
    static let shared = V3Store()
    @Published var data: V3?
    @Published var media: [String: UIImage] = [:]
    @Published var videos: [String: URL] = [:]
    struct ASet: Decodable, Hashable { let t: String; let kg: Double; let r: Double }
    struct AEx: Decodable { let n: String; let sets: [ASet]; let vol: Double }
    struct Analysis: Decodable { let id: String; var name: String?; var kind: String?; var start: Double?; var minutes: Int?; var km: Double?; var sec: Double?; var elev: Double?; var hr: Double?; var kcal: Double?; var vol: Double?; var prs: [String]?; var feel: String?; var note: String?; var hide: Bool?; var pub: ActPub?; var ex: [AEx]?; var cmp: Cmp?; var strava: Bool? }
    struct HistItem: Decodable, Identifiable { let id, name, kind: String; let at: Double; let sub: String; var strava: Bool? }
    struct Food: Decodable, Identifiable { let id, n, e, pl: String; let pg, kcal, p: Double }
    struct Split: Decodable { let km, sec, hr, elev: Double }
    struct Effort: Decodable { let n: String; let sec: Double; var dist: Double?; let pr: Bool }
    @Published var exos: [String: V3.Exo] = [:]
    @Published var exinfo: [String: V3.ExInfo] = [:]
    @Published var mediaIDs: Set<String> = []
    /// Données brutes des GIF animés, lus à la bonne vitesse par AnimatedImage.
    var animData: [String: Data] = [:]
    struct StravaSt: Decodable { let configured, connected: Bool; let name: String; let err: Bool; var solo, write, up, auto: Bool? }
    struct Acct: Decodable { let on: Bool; let name, u: String; let admin: Bool; let last: Double; var strava: StravaSt?; let obj, gym, spotify: String; let deload: Int; let cardio, embedded: Bool }
    struct CalIn: Codable, Equatable { var sex, neat: String; var sess, min: Int; var int, goal: String; var meals: Int; var bf: Double }
    struct CalB: Decodable { let w, h: Double; let age: Int }
    struct Calc: Decodable { let c: CalIn; let b: CalB }
    struct Coach: Decodable { let quick: [String]; let q: String }
    struct CoachPrompt: Decodable { let p: String; let open: Bool }
    @Published var acct: Acct?
    @Published var newTpl: String?
    struct AdUser: Decodable, Equatable, Hashable { let name, u: String; let admin: Bool; var created: Double?; var via: String? }
    struct AcctRes: Decodable, Equatable { let a: String; let ok: Bool; let msg: String; var text: String?; var url: String?; var users: [AdUser]?; var n: Int?
        var q: String?; var skip, total, recent, found: Int?
    }
    @Published var acctRes: AcctRes?
    struct RecapFav: Decodable, Hashable { let n: String; let sets: Int; let m: String }
    struct RecapProfile: Decodable, Hashable { let t, e, d: String }
    struct Recap: Decodable, Equatable {
        let kind, label: String; let y, m: Int
        let total, gym, run, bike, hours, prCount, streak, actDays, bestMonth: Int
        let vol, kmR, kmB, elev, longRun, longBike: Double
        let fav: [RecapFav]; let topMuscle, bestMonthName, bestDay, moment: String; let prs: [String]; let months: [Int]; let profile: RecapProfile
        static func == (a: Recap, b: Recap) -> Bool { a.kind == b.kind && a.y == b.y && a.m == b.m && a.total == b.total }
    }
    @Published var recap: Recap?
    struct GenDef: Decodable { let sports: [String]; let goal: String; let ref: Bool; let first: Double }
    struct GenEx: Decodable, Hashable { let n: String; let sets: Int; let reps: String; let rest: Int }
    struct GenSess: Decodable, Hashable { let name, sub: String; let day: Int; let ex: [GenEx] }
    struct GenRun: Decodable, Hashable { let d: Int; let t: String }
    struct GenOut: Decodable { let kind: String; let days: [Int]; var sess: [GenSess]?; var first: Double?; var weeks: [[GenRun]]? }
    @Published var genDef: GenDef?
    @Published var genOut: GenOut?
    @Published var genApplied = 0
    /// Sauvegarde reçue de la page web, morceau par morceau.
    private var backupParts: [Int: String] = [:]
    @Published var backupFile: URL?
    @Published var backupError = false
    @Published var backupCount = 0
    struct Restored: Decodable, Equatable { let ok: Bool; let media, log: Int }
    @Published var restored: Restored?
    func receiveBackup(_ b: [String: Any]) {
        if (b["err"] as? Bool) == true { backupError = true; return }
        guard let i = b["i"] as? Int, let n = b["n"] as? Int, let s = b["s"] as? String else { return }
        if i == 0 { backupParts = [:] }
        backupParts[i] = s
        guard backupParts.count == n else { return }
        let text = (0..<n).map { backupParts[$0] ?? "" }.joined()
        backupParts = [:]
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("braize-\(f.string(from: Date())).json")
        do { try text.write(to: url, atomically: true, encoding: .utf8); backupCount = b["count"] as? Int ?? 0; backupFile = url } catch { backupError = true }
    }
    @Published var calc: Calc?
    @Published var coach: Coach?
    struct CP: Equatable { let p: String; let open: Bool; let n: Int }
    @Published var coachPrompt: CP?
    struct IDs: Decodable { let ids: [String] }
    struct Zone: Decodable { let k: String; let sec: [Double]; let b: [Double]; var src: String = "" }
    struct Route: Decodable {
        var id = "", run = false
        var ll: [[Double]] = [], t: [Double] = [], d: [Double] = [], v: [Double] = [], hr: [Double] = [], alt: [Double] = [], w: [Double] = []
        var dist = 0.0, moving = 0.0, elev = 0.0, hrAvg = 0.0, hrMax = 0.0, cad = 0.0, vMax = 0.0, watts = 0.0, ftp = 0.0
        var cal = 0.0, elapsed = 0.0, goal = 0.0
        var splits: [Split] = [], efforts: [Effort] = [], zones: [Zone] = []
        enum K: String, CodingKey { case id, run, ll, t, d, v, hr, alt, w, dist, moving, elev, hrAvg, hrMax, cad, vMax, watts, ftp, cal, elapsed, goal, splits, efforts, zones }
        init(from dec: Decoder) throws {
            let c = try dec.container(keyedBy: K.self)
            func n(_ k: K) -> Double { ((try? c.decodeIfPresent(Double.self, forKey: k)) ?? nil) ?? 0 }
            func a(_ k: K) -> [Double] { ((try? c.decodeIfPresent([Double].self, forKey: k)) ?? nil) ?? [] }
            id = try c.decode(String.self, forKey: .id); run = ((try? c.decodeIfPresent(Bool.self, forKey: .run)) ?? nil) ?? false
            ll = ((try? c.decodeIfPresent([[Double]].self, forKey: .ll)) ?? nil) ?? []
            t = a(.t); d = a(.d); v = a(.v); hr = a(.hr); alt = a(.alt); w = a(.w)
            dist = n(.dist); moving = n(.moving); elev = n(.elev); hrAvg = n(.hrAvg); hrMax = n(.hrMax); cad = n(.cad); vMax = n(.vMax); watts = n(.watts); ftp = n(.ftp)
            cal = n(.cal); elapsed = n(.elapsed); goal = n(.goal)
            splits = ((try? c.decodeIfPresent([Split].self, forKey: .splits)) ?? nil) ?? []
            efforts = ((try? c.decodeIfPresent([Effort].self, forKey: .efforts)) ?? nil) ?? []
            zones = ((try? c.decodeIfPresent([Zone].self, forKey: .zones)) ?? nil) ?? []
        }
    }
    struct CmpRow: Decodable { let t, v, km: Double; let me: Bool }
    struct Cmp: Decodable { let run: Bool; var goal = 0.0; var avg = 0.0; let notes: [[String]]; let rows: [CmpRow] }
    @Published var routes: [String: Route] = [:]
    /// Sorties dont le détail n'a pas pu être lu : la valeur dit si c'est faute de réseau.
    @Published var noRoute: [String: Bool] = [:]
    @Published var analysis: [String: Analysis] = [:]
    @Published var history: [HistItem] = []
    @Published var historyRead = false
    @Published var foods: [Food] = []
    func receiveJSON(_ type: String, _ body: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return }
        switch type {
        case "analysis": if let a = try? JSONDecoder().decode(Analysis.self, from: data) { analysis[a.id] = a }
        case "recap": recap = try? JSONDecoder().decode(Recap.self, from: data)
        case "acctres": if var r = try? JSONDecoder().decode(AcctRes.self, from: data) { r.n = (acctRes?.n ?? 0) + 1; acctRes = r }
        case "tplnew": newTpl = body["id"] as? String
        case "gendef": if let g = try? JSONDecoder().decode(GenDef.self, from: data) { genDef = g }
        case "genout": genOut = try? JSONDecoder().decode(GenOut.self, from: data)
        case "genapplied": genApplied += 1
        case "restored": restored = try? JSONDecoder().decode(Restored.self, from: data)
        case "acct": if let a = try? JSONDecoder().decode(Acct.self, from: data) { acct = a }
        case "calc": if let c = try? JSONDecoder().decode(Calc.self, from: data) { calc = c }
        case "coach": if let c = try? JSONDecoder().decode(Coach.self, from: data) { coach = c }
        case "coachprompt": if let c = try? JSONDecoder().decode(CoachPrompt.self, from: data) { coachPrompt = CP(p: c.p, open: c.open, n: (coachPrompt?.n ?? 0) + 1) }
        case "exinfo": if let e = try? JSONDecoder().decode(V3.ExInfo.self, from: data) { exinfo[e.id] = e }
        case "medialist": if let l = try? JSONDecoder().decode(IDs.self, from: data) { mediaIDs = Set(l.ids) }
        case "exo": if let e = try? JSONDecoder().decode(V3.Exo.self, from: data) { exos[e.id] = e }
        case "route": if let r = try? JSONDecoder().decode(Route.self, from: data) { routes[r.id] = r; noRoute[r.id] = nil }
        case "noroute": if let id = body["id"] as? String { noRoute[id] = body["off"] as? Bool ?? false }
        case "history": history = (try? JSONDecoder().decode(V3List<HistItem>.self, from: data))?.list ?? history; historyRead = true
        case "nsearch": foods = (try? JSONDecoder().decode(V3List<Food>.self, from: data))?.list ?? []
        default: break
        }
    }
    struct Photo: Identifiable { let k: String; let t: Double; let image: UIImage; var id: String { k } }
    @Published var photos: [Photo] = []
    func receivePhotos(_ body: [String: Any]) {
        let list = body["list"] as? [[String: Any]] ?? []
        photos = list.compactMap { p in
            guard let k = p["k"] as? String, let s = p["data"] as? String, let comma = s.firstIndex(of: ","),
                  let d = Data(base64Encoded: String(s[s.index(after: comma)...])), let img = UIImage(data: d) else { return nil }
            return Photo(k: k, t: (p["t"] as? Double) ?? 0, image: img)
        }
    }
    private var lastAsk: [String: Date] = [:]
    /// Photos de progrès, démonstrations perso et bilans du compte d'avant.
    func forget() { photos = []; media = [:]; videos = [:]; animData = [:]; lastAsk = [:]; recap = nil; acct = nil; acctRes = nil }

    func receive(_ raw: Any?) {
        guard let raw, let json = try? JSONSerialization.data(withJSONObject: raw),
              let v = try? JSONDecoder().decode(V3.self, from: json) else { return }
        MainActor.assumeIsolated { AccountSwitch.check(v.user.handle) } // toujours appelé par la page, sur le fil principal
        data = v
        if let id = v.workout?.ex.id { ask(id) }
        // Pour Siri : la réponse doit marcher même app fermée.
        let ud = UserDefaults.standard
        if let p = v.home.planned { ud.set("\(p.name)|\(p.count)|\(p.minutes)", forKey: "siri.planned") } else { ud.set("", forKey: "siri.planned") }
        ud.set(v.home.flame, forKey: "siri.flame"); ud.set(v.home.sessions, forKey: "siri.sessions"); ud.set(v.home.goal, forKey: "siri.goal")
        ud.set(Date().timeIntervalSince1970, forKey: "siri.at")
    }
    /// Demande la démonstration d'un exercice (photo, GIF ou vidéo) à la vue web, au plus toutes les 4 s.
    func ask(_ id: String) {
        // Inutile de charger un GIF quand le dessin de l'app le remplace.
        guard !V3DemoChoice.shared.drawn(id), media[id] == nil, videos[id] == nil, Date().timeIntervalSince(lastAsk[id] ?? .distantPast) > 4 else { return }
        lastAsk[id] = Date()
        PhoneUI.shared.command("media", id)
    }
    func receiveMedia(_ body: [String: Any]) {
        if let id = body["id"] as? String, ((body["data"] as? String) ?? "").isEmpty { media[id] = nil; videos[id] = nil; animData[id] = nil; return }
        guard let id = body["id"] as? String, let s = body["data"] as? String,
              let comma = s.firstIndex(of: ","), let bytes = Data(base64Encoded: String(s[s.index(after: comma)...])) else { return }
        let type = (body["mime"] as? String ?? "").lowercased()
        if type.hasPrefix("video") || s.hasPrefix("data:video") {
            let ext = type.contains("quicktime") ? "mov" : "mp4"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("demo-\(abs(id.hashValue)).\(ext)")
            try? bytes.write(to: url)
            videos[id] = url
        } else if let img = Self.animated(bytes) {
            animData[id] = bytes
            media[id] = img
        } else if let img = UIImage(data: bytes) {
            animData[id] = nil
            media[id] = img
        }
    }
    /// GIF animé → UIImage animée (toutes les images, à la bonne vitesse).
    static func animated(_ data: Data) -> UIImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let n = CGImageSourceGetCount(src)
        guard n > 1 else { return nil }
        var frames: [UIImage] = []; var total = 0.0
        for i in 0..<n {
            let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 520, kCGImageSourceCreateThumbnailWithTransform: true]
            guard let cg = CGImageSourceCreateThumbnailAtIndex(src, i, opts as CFDictionary) ?? CGImageSourceCreateImageAtIndex(src, i, nil) else { continue }
            frames.append(UIImage(cgImage: cg))
            let props = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any]
            let gif = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let d = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double) ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double) ?? 0.1
            total += d < 0.02 ? 0.1 : d
        }
        return frames.isEmpty ? nil : UIImage.animatedImage(with: frames, duration: total)
    }
}

struct V3List<T: Decodable>: Decodable { let list: [T] }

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
    static func shortDate(_ ms: Double) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "d MMM"; return f.string(from: Date(timeIntervalSince1970: ms / 1000)) }
    static func minutes(_ m: Int) -> String { m >= 60 ? "\(m / 60) h \(String(format: "%02d", m % 60))" : "\(m) min" }
    /// Le même sport en icône au trait.
    static func symbol(_ kind: String) -> String { kind == "run" ? "figure.run" : kind == "bike" ? "figure.outdoor.cycle" : "dumbbell" }
    static func emoji(_ kind: String) -> String { kind == "run" ? "🏃" : kind == "bike" ? "🚴" : "🏋️" }
}
