import SwiftUI
import Charts

// MARK: - Forme : récupération, effort, condition physique, prévisions (moteur : forme.js)

struct FormeDay: Decodable {
    struct Swap: Decodable { let sid, n, s: String }
    /// La séance du jour, avec moins de séries parce que ses muscles récupèrent encore.
    struct Light: Decodable { let sid, t, s: String; let from, to, saved: Int; var swap: Swap? }
    struct Tip: Decodable { let k, t, s: String }
    var gym: Light?; var cardio: Tip?; let rec: Int
}
struct FormeRec: Decodable {
    struct Why: Decodable, Hashable { let id, k, n, s: String; let p: Double }
    struct Muscle: Decodable, Identifiable, Hashable { let m, st, s, feel: String; let left, sets, goal: Int; let why: [Why]; var id: String { m } }
    let title: String; let list: [Muscle]; var swap: FormeDay.Swap?
}
struct FormeCharge: Decodable {
    struct Week: Decodable { let t, gym, run, bike: Double }
    struct Row: Decodable, Identifiable { let k, n, s: String; let v: Double; var id: String { k } }
    let weeks: [Week]; let v, lo, hi: Double; let st, title, text: String; let rows: [Row]
}
struct FormeCond: Decodable {
    struct Act: Decodable, Identifiable { let id, k, n: String; let at, v: Double }
    let ok: Bool; let left: Int; let v, d: Double; var st: String?; let title, text: String; let pts: [Double]; let from, stop, keep: Double; let last: [Act]
}
struct FormeProg: Decodable {
    struct Pt: Decodable, Hashable { let t, v: Double }
    struct Opt: Decodable, Identifiable, Hashable { let k, t, s: String; let best: Bool; var id: String { k } }
    let id, n, m, st, s, text, done: String; let v: Double; let pts: [Pt]; let opts: [Opt]
}
struct FormeStuck: Decodable { struct Item: Decodable, Identifiable { let id, n, s: String }; let list: [Item] }
struct FormeProt: Decodable {
    struct Week: Decodable { let t: Double; let st: String }
    let ok: Bool; let title, text: String; let hit, miss: Double; let nh, nm: Int; let weeks: [Week]
}
struct FormePred: Decodable {
    struct Row: Decodable, Identifiable { let n, v, p, ds, s, id: String; let d: Double; let far: Bool }
    let k: String; let rows: [Row]; let text, far: String
}

enum FormeC {
    static let rec = Color(red: 1, green: 0.48, blue: 0.18)
    static let less = Color(red: 0.29, green: 0.66, blue: 1)
    static let fresh = Color(white: 0.66)
    static func state(_ s: String) -> Color { s == "rec" ? rec : s == "less" ? less : fresh }
    static func sport(_ k: String) -> Color { k == "run" ? Color(red: 0.56, green: 0.77, blue: 1) : k == "bike" ? Color(red: 0.5, green: 0.89, blue: 0.63) : V3C.ink }
    static func day(_ ms: Double) -> Date { Date(timeIntervalSince1970: ms / 1000) }
}

// MARK: - Le corps en trois couleurs

/// Le dessin du corps, chaque muscle à la couleur de son état. On touche un muscle pour savoir pourquoi.
struct V3StateBody: View {
    let back: Bool
    let states: [String: String]
    let tap: (String) -> Void
    private static func muscle(_ zone: String) -> String {
        switch zone {
        case "pecs": return "Pecs"
        case "epaules": return "Épaules"
        case "biceps": return "Biceps"
        case "triceps": return "Triceps"
        case "abdos", "obliques": return "Abdos"
        case "dos", "trapezes", "lombaires": return "Dos"
        case "quadris", "adducteurs": return "Quadriceps"
        case "fessiers": return "Fessiers"
        case "ischios": return "Ischios"
        case "mollets": return "Mollets"
        default: return ""
        }
    }
    var body: some View {
        ZStack {
            SVGPath(d: BodyMap.silhouette).fill(V3C.bodyBase)
            ForEach([false, true], id: \.self) { side in
                ForEach(back ? BodyMap.back : BodyMap.front, id: \.0) { p in part(p.0, p.1, side) }
            }
        }.aspectRatio(100.0 / 210.0, contentMode: .fit)
    }
    private func part(_ zone: String, _ path: String, _ side: Bool) -> some View {
        let m = Self.muscle(zone), shape = SVGPath(d: path, mirrored: side)
        let color: Color = m.isEmpty ? V3C.muscle : FormeC.state(states[m] ?? "ok")
        return shape.fill(color.gradient).overlay(shape.stroke(V3C.muscleLine, lineWidth: 0.8)).contentShape(shape)
            .onTapGesture { if !m.isEmpty { Haptic.select(); tap(m) } }
    }
}

// MARK: - Récupération

struct V3RecoveryPage: View {
    @ObservedObject private var nut = Nut.shared
    @ObservedObject private var ui = PhoneUI.shared
    @ObservedObject private var pro = Premium.shared
    @State private var d: FormeRec?
    @State private var pick: FormeRec.Muscle?

    var body: some View {
        V3DetailStage(title: "Récupération") { hero } panel: { content }
            .task(id: nut.rev) { if let v = await nut.get(FormeRec.self, "formerec") { withAnimation(V3Motion.pass) { d = v } } }
            .sheet(item: $pick) { V3MuscleSheet(m: $0).presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
    }
    private func open(_ m: String) { pick = d?.list.first { $0.m == m } }
    private var hero: some View {
        let states = Dictionary(uniqueKeysWithValues: (d?.list ?? []).map { ($0.m, $0.st) })
        return VStack(alignment: .leading, spacing: 16) {
            Text(d?.title ?? "Récupération").font(.largeTitle.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 28) {
                V3StateBody(back: false, states: states, tap: open)
                V3StateBody(back: true, states: states, tap: open)
            }.frame(maxWidth: .infinity).frame(height: 330).accessibilityHidden(true)
        }
    }
    @ViewBuilder private var content: some View {
        HStack {
            key(FormeC.fresh, "Frais"); Spacer(); key(FormeC.rec, "Récupère"); Spacer(); key(FormeC.less, "Négligé")
        }.padding(.horizontal, 4)
        if let d {
            if pro.unlocked, let x = d.swap, !ui.session.active { swap(x) }
            V3Group {
                ForEach(Array(d.list.enumerated()), id: \.element.id) { i, m in
                    if i > 0 { V3Divider(inset: 44) }
                    Button { Haptic.select(); pick = m } label: { row(m) }.buttonStyle(V3PressStyle())
                }
            }
            Text("Une estimation d'après tes séries, tes sorties et ton ressenti. Si tu sens autre chose, touche le muscle et dis-le : ta réponse passe avant le calcul.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
    }
    private func key(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 7) { Circle().fill(c).frame(width: 12, height: 12); Text(t).font(.subheadline.weight(.semibold)) }
    }
    private func row(_ m: FormeRec.Muscle) -> some View {
        let dot = Circle().fill(FormeC.state(m.st)).frame(width: 12, height: 12)
        return V3Row(leading: dot, title: m.m, subtitle: m.s)
    }
    private func swap(_ x: FormeDay.Swap) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) { Text("Plutôt \(x.n) aujourd'hui ?").font(.headline); V3ProStar() }
                Text(x.s).font(.subheadline).foregroundStyle(.secondary)
            }.fixedSize(horizontal: false, vertical: true)
            Button("Commencer \(x.n)") { Haptic.hit(.medium); ui.command("start", x.sid) }.buttonStyle(V3PrimaryStyle(height: 50))
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
}

/// Ce qui a fatigué un muscle, et comment la personne le sent.
struct V3MuscleSheet: View {
    let m: FormeRec.Muscle
    @Environment(\.dismiss) private var dismiss
    @State private var feel: String
    init(m: FormeRec.Muscle) { self.m = m; _feel = State(initialValue: m.feel) }
    private static let feels: [(String, String)] = [("ok", "En forme"), ("heavy", "Lourds"), ("sore", "Courbaturés")]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(m.m).font(.largeTitle.weight(.heavy))
                        Text(m.s).font(.headline).foregroundStyle(m.st == "ok" ? Color.secondary : FormeC.state(m.st)).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    BodyPair(muscles: [m.m], height: 96)
                }
                if !m.why.isEmpty {
                    V3Section(m.m == "Dos" ? "Ce qui l'a fatigué" : "Ce qui les a fatigués")
                    VStack(spacing: 18) { ForEach(m.why, id: \.self) { why($0) } }.padding(18).v3Card()
                } else if m.st != "less" {
                    Text("\(m.sets) série\(m.sets > 1 ? "s" : "") ces 7 derniers jours. Rien ne l'empêche de travailler aujourd'hui.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                V3Section("Et toi, tu \(m.m == "Dos" ? "le" : "les") sens comment ?")
                HStack(spacing: 8) { ForEach(Self.feels, id: \.0) { button($0.0, $0.1) } }
                Text("C'est une estimation. Ta réponse passe avant le calcul, pendant 24 heures.").font(.footnote).foregroundStyle(.secondary)
            }.padding(20).padding(.top, 12)
        }
        .foregroundStyle(V3C.ink).background(V3SheetBackground()).preferredColorScheme(V3C.scheme)
    }
    private func why(_ w: FormeRec.Why) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(w.n).font(.body.weight(.semibold))
                Spacer(minLength: 8)
                Text(w.s).font(.footnote).foregroundStyle(.secondary)
            }
            GeometryReader { g in
                Capsule().fill(V3C.track).overlay(alignment: .leading) { Capsule().fill(FormeC.rec.gradient).frame(width: g.size.width * w.p / 100) }
            }.frame(height: 10).accessibilityHidden(true)
        }.accessibilityElement(children: .combine)
    }
    private func button(_ k: String, _ t: String) -> some View {
        let on = feel == k, label = m.m == "Dos" ? t.replacingOccurrences(of: "Lourds", with: "Lourd").replacingOccurrences(of: "Courbaturés", with: "Courbaturé") : m.m == "Épaules" ? t.replacingOccurrences(of: "Lourds", with: "Lourdes").replacingOccurrences(of: "Courbaturés", with: "Courbaturées") : t
        return Button {
            Haptic.select()
            let v = on ? "" : k
            withAnimation(V3Motion.touch) { feel = v }
            Task { _ = await Nut.shared.get(FormeRec.self, "formesore", ["m": m.m, "v": v]); Nut.shared.rev += 1; if !v.isEmpty { dismiss() } }
        } label: {
            Text(label).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(on ? (V3C.light ? Color.white : Color.black) : V3C.ink)
                .frame(maxWidth: .infinity).frame(height: 50).background(on ? V3C.ink : V3C.fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }.buttonStyle(V3PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Condition physique

/// La courbe : une ligne pleine et son ombre, le doigt donne la valeur d'un jour.
struct V3FitnessChart: View {
    let pts: [Double]
    let end: Date
    var height: CGFloat = 90
    var big = false
    @Binding var sel: Date?

    private func date(_ i: Int) -> Date { Calendar.current.date(byAdding: .day, value: i - pts.count + 1, to: end) ?? end }
    private var low: Double { max(0, (pts.min() ?? 0) * 0.85) }
    private var high: Double { max((pts.max() ?? 1) * 1.08, low + 1) }
    private var at: Int? {
        guard let sel else { return nil }
        let n = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: sel), to: Calendar.current.startOfDay(for: end)).day ?? 0
        return min(max(pts.count - 1 - n, 0), pts.count - 1)
    }
    var body: some View {
        let line = big ? V3C.ink : V3C.accentSoft, mark = at ?? pts.count - 1
        return Chart {
            ForEach(Array(pts.enumerated()), id: \.offset) { i, v in
                AreaMark(x: .value("Jour", date(i)), yStart: .value("Bas", low), yEnd: .value("Condition", v))
                    .foregroundStyle(LinearGradient(colors: [line.opacity(0.3), line.opacity(0)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Jour", date(i)), y: .value("Condition", v)).foregroundStyle(line).lineStyle(StrokeStyle(lineWidth: big ? 3.5 : 2.5, lineCap: .round, lineJoin: .round))
            }
            if pts.indices.contains(mark) {
                PointMark(x: .value("Jour", date(mark)), y: .value("Condition", pts[mark])).foregroundStyle(line).symbolSize(big ? 110 : 60)
            }
        }
        .chartYScale(domain: low...high).chartXAxis(.hidden).chartYAxis(.hidden).frame(height: height)
    }
}

/// La carte du Journal.
struct V3FitnessCard: View {
    let stamp: String
    let open: () -> Void
    @ObservedObject private var nut = Nut.shared
    @State private var d: FormeCond?
    var body: some View {
        Group {
            if let d {
                Button { Haptic.select(); open() } label: { card(d) }.buttonStyle(V3PressStyle()).accessibilityHint("Ouvre ta courbe")
            }
        }.task(id: "\(stamp)-\(nut.rev)") { if let v = await nut.get(FormeCond.self, "formecond") { withAnimation(V3Motion.pass) { d = v } } }
    }
    private func card(_ d: FormeCond) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Condition physique").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(Fmt.num(d.v, 0)).font(.largeTitle.weight(.bold)).monospacedDigit().contentTransition(.numericText())
                        if d.ok { V3FitnessTrend(d: d) }
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).padding(.top, 4)
            }
            if d.pts.count > 6 { V3FitnessChart(pts: Array(d.pts.suffix(90)), end: Date(), sel: .constant(nil)).accessibilityHidden(true) }
            Text(d.text).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }.foregroundStyle(V3C.ink).padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
}

/// La flèche dit le sens sans compter sur la couleur seule.
struct V3FitnessTrend: View {
    let d: FormeCond
    var body: some View {
        let icon = d.st == "up" ? "arrow.up.right" : d.st == "down" ? "arrow.down.right" : "arrow.right"
        let v = Int(d.d.rounded())
        Text(symbol: icon, d.st == "flat" || v == 0 ? "stable" : "\(v > 0 ? "+" : "−")\(abs(v)) en 4 semaines").font(.subheadline.weight(.semibold))
            .foregroundStyle(d.st == "up" ? V3C.green : d.st == "down" ? Color.orange : Color.secondary)
    }
}

struct V3FitnessPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var d: FormeCond?
    @State private var span = 1
    @State private var sel: Date?
    @State private var detail: IDBox?
    private static let spans: [(String, Int)] = [("1 mois", 31), ("3 mois", 92), ("6 mois", 183), ("1 an", 366)]

    var body: some View {
        V3DetailStage(title: "Condition physique") { hero } panel: { content }
            .task(id: nut.rev) { d = await nut.get(FormeCond.self, "formecond") }
            .sheet(item: $detail) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
    }
    private var shown: [Double] { Array((d?.pts ?? []).suffix(Self.spans[span].1)) }
    /// La valeur sous le doigt, sinon celle d'aujourd'hui.
    private var reading: (value: Double, label: String) {
        guard let d else { return (0, "") }
        guard let sel, !shown.isEmpty else { return (d.v, d.title) }
        let n = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: sel), to: Calendar.current.startOfDay(for: Date())).day ?? 0
        let i = min(max(shown.count - 1 - n, 0), shown.count - 1)
        return (shown[i], "le \(sel.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "fr_FR"))))")
    }
    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Condition physique").font(.headline).foregroundStyle(V3C.light ? V3C.ink.opacity(0.7) : V3C.accentSoft)
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(Fmt.num(reading.value, 0)).font(.system(size: 60, weight: .heavy)).monospacedDigit().contentTransition(.numericText())
                    Text(reading.label).font(.title3.weight(.semibold))
                }.animation(V3Motion.touch, value: reading.value)
                if let d { Text(d.text).fixedSize(horizontal: false, vertical: true) }
            }
            if shown.count > 2 {
                V3FitnessChart(pts: shown, end: Date(), height: 200, big: true, sel: $sel)
                    .chartXSelection(value: $sel).sensoryFeedback(.selection, trigger: Int(reading.value))
                    .accessibilityLabel("Condition physique sur \(Self.spans[span].0)").accessibilityValue(Fmt.num(d?.v ?? 0, 0))
                V3Segment(options: Self.spans.map(\.0), selected: $span)
            }
        }
    }
    @ViewBuilder private var content: some View {
        if let d {
            if d.ok {
                V3Section("Et dans deux semaines ?")
                HStack(spacing: 10) {
                    guess("Si tu gardes ton rythme", d.keep, d.v)
                    guess("Si tu t'arrêtes", d.stop, d.v)
                }
            }
            if !d.last.isEmpty {
                V3Section("Ce qui l'a fait bouger")
                V3Group {
                    ForEach(Array(d.last.enumerated()), id: \.element.id) { i, a in
                        if i > 0 { V3Divider(inset: 62) }
                        Button { Haptic.select(); detail = IDBox(id: a.id) } label: {
                            V3Row(leading: V3Badge(Fmt.emoji(a.k)), title: a.n, subtitle: Fmt.shortDate(a.at), trailing: "\(Fmt.num(a.v, 0)) points")
                        }.buttonStyle(V3PressStyle())
                    }
                }
            }
            Text("L'app additionne l'effort de chaque séance (sa durée et son intensité, tous sports confondus) et le lisse sur six semaines. S'entraîner la fait monter, s'arrêter la fait baisser d'environ 2 % par jour. C'est un repère pour toi, pas une mesure médicale, et le chiffre n'est pas le même que dans une autre app.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
    }
    private func guess(_ t: String, _ v: Double, _ now: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text(symbol: v >= now + 0.5 ? "arrow.up.right" : v <= now - 0.5 ? "arrow.down.right" : "arrow.right", Fmt.num(v, 0)).font(.title.weight(.bold)).monospacedDigit()
        }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).v3Card(22).accessibilityElement(children: .combine)
    }
}

// MARK: - Effort de la semaine

struct V3EffortPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var d: FormeCharge?
    var body: some View {
        V3DetailStage(title: "Effort de la semaine") { hero } panel: { content }
            .task(id: nut.rev) { d = await nut.get(FormeCharge.self, "formecharge") }
    }
    private var hero: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Effort de la semaine").font(.headline).foregroundStyle(V3C.light ? V3C.ink.opacity(0.7) : V3C.accentSoft)
            Text(d?.title ?? " ").font(.largeTitle.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
            Text(d?.text ?? " ").fixedSize(horizontal: false, vertical: true)
            if let d { chart(d).padding(.top, 14) }
            HStack { Text("il y a 7 semaines"); Spacer(); Text("maintenant") }.font(.caption).foregroundStyle(V3C.ink.opacity(0.7)).accessibilityHidden(true)
        }
    }
    private func chart(_ d: FormeCharge) -> some View {
        Chart {
            if d.hi > 0 {
                RectangleMark(yStart: .value("Bas", d.lo), yEnd: .value("Haut", d.hi)).foregroundStyle(V3C.ink.opacity(0.14))
                    .accessibilityLabel("Ton habitude").accessibilityValue("de \(Int(d.lo)) à \(Int(d.hi)) points")
            }
            ForEach(Array(d.weeks.enumerated()), id: \.offset) { i, w in
                bar(i, w.gym, "gym", "Muscu"); bar(i, w.run, "run", "Course"); bar(i, w.bike, "bike", "Vélo")
            }
        }
        .chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 210)
    }
    private func bar(_ i: Int, _ v: Double, _ k: String, _ name: String) -> some ChartContent {
        BarMark(x: .value("Semaine", String(i)), y: .value("Points", v), width: .ratio(0.7))
            .foregroundStyle(FormeC.sport(k).opacity(i == 7 ? 1 : 0.62)).cornerRadius(4)
            .accessibilityLabel("\(name), \(i == 7 ? "cette semaine" : "il y a \(7 - i) semaines")").accessibilityValue("\(Int(v)) points")
    }
    @ViewBuilder private var content: some View {
        if let d {
            V3Group {
                ForEach(Array(d.rows.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { V3Divider(inset: 44) }
                    row(r)
                }
            }
            Text("Les points comptent les minutes et l'intensité : ta fréquence cardiaque en course et à vélo, ton ressenti en muscu. La bande claire, c'est ton habitude des 4 dernières semaines.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
    }
    private func row(_ r: FormeCharge.Row) -> some View {
        let dot = Circle().fill(FormeC.sport(r.k)).overlay(Circle().stroke(V3C.ink.opacity(0.2), lineWidth: 0.5)).frame(width: 12, height: 12)
        return HStack {
            V3Row(leading: dot, title: r.n, subtitle: r.s, chevron: false)
            Text(Fmt.num(r.v, 0)).font(.title3.weight(.bold)).monospacedDigit().padding(.trailing, 16)
        }.accessibilityElement(children: .combine)
    }
}

// MARK: - Progression d'un exercice

struct V3ProgressionPage: View {
    let id: String
    @ObservedObject private var pro = Premium.shared
    @State private var d: FormeProg?
    @State private var pick = ""
    @State private var busy = false
    @State private var buy = false

    var body: some View {
        V3DetailStage(title: d?.n ?? "Progression") { hero } panel: { content }
            .task { if let v = await Nut.shared.get(FormeProg.self, "formeprog", ["id": id]) { show(v) } }
            .sheet(isPresented: $buy) { V3Paywall() }
    }
    private func show(_ v: FormeProg) { withAnimation(V3Motion.pass) { d = v; pick = v.opts.first { $0.best }?.k ?? "" } }

    @ViewBuilder private var hero: some View {
        if let d {
            VStack(alignment: .leading, spacing: 4) {
                Text(d.n).font(.headline).foregroundStyle(V3C.light ? V3C.ink.opacity(0.7) : V3C.accentSoft)
                Text(d.v > 0 ? "\(Fmt.num(d.v)) kg estimés" : "Pas encore de chiffre").font(.largeTitle.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
                Text(d.s).fixedSize(horizontal: false, vertical: true)
                if d.pts.count > 1 {
                    chart(d).padding(.top, 12)
                    HStack { Text("il y a \(d.pts.count) séances"); Spacer(); Text("la dernière") }.font(.caption).foregroundStyle(V3C.ink.opacity(0.7)).accessibilityHidden(true)
                }
            }
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 240) }
    }
    private func chart(_ d: FormeProg) -> some View {
        let v = d.pts.map(\.v), lo = v.min() ?? 0, hi = v.max() ?? 1, pad = max((hi - lo) * 0.2, 1.5), n = d.pts.count
        return Chart {
            if d.st == "stuck" {
                RectangleMark(xStart: .value("Début", Double(n) - 3.4), xEnd: .value("Fin", Double(n) - 0.6)).foregroundStyle(V3C.ink.opacity(0.13)).cornerRadius(14).accessibilityHidden(true)
            }
            ForEach(Array(d.pts.enumerated()), id: \.offset) { i, p in
                LineMark(x: .value("Séance", Double(i)), y: .value("Kilos", p.v)).foregroundStyle(V3C.ink).lineStyle(StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                PointMark(x: .value("Séance", Double(i)), y: .value("Kilos", p.v)).foregroundStyle(V3C.ink).symbolSize(i >= n - 3 ? 90 : 40)
                    .accessibilityLabel(Fmt.shortDate(p.t)).accessibilityValue("\(Fmt.num(p.v)) kilos estimés")
            }
        }
        .chartXScale(domain: -0.4...(Double(n) - 0.4)).chartYScale(domain: (lo - pad)...(hi + pad)).chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 170)
    }

    @ViewBuilder private var content: some View {
        if let d {
            if !d.done.isEmpty { note("checkmark.circle.fill", V3C.green, d.done) }
            if d.st == "stuck" {
                if !pro.unlocked { gate }
                else {
                    HStack(spacing: 6) { V3Section("Quoi changer"); V3ProStar() }
                    Text(d.text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if !d.opts.isEmpty {
                        VStack(spacing: 10) { ForEach(d.opts) { option($0) } }
                        Button("Appliquer") { apply() }.buttonStyle(V3PrimaryStyle()).disabled(busy || pick.isEmpty)
                    }
                }
            } else if d.done.isEmpty {
                note(d.st == "up" ? "arrow.up.right.circle.fill" : "circle.dotted", d.st == "up" ? V3C.green : .secondary,
                     d.st == "up" ? "Ça monte : ne change rien." : d.st == "new" ? "L'app te préviendra si ta progression s'arrête." : "Continue comme ça. Si ça n'avance plus pendant 3 séances, l'app te propose un changement.")
            }
        }
    }
    private func note(_ icon: String, _ c: Color, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.title3).foregroundStyle(c)
            Text(t).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.padding(16).v3Card()
    }
    private var gate: some View {
        VStack(alignment: .leading, spacing: 12) {
            V3ProStar(size: 30)
            Text("Quoi changer pour repartir").font(.title3.weight(.bold))
            Text("Premium trouve la cause la plus probable, te propose jusqu'à trois changements et les applique à ta séance.").foregroundStyle(.secondary)
            Button("Découvrir Premium") { buy = true }.buttonStyle(V3PrimaryStyle(height: 50))
        }.fixedSize(horizontal: false, vertical: true).padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    private func option(_ o: FormeProg.Opt) -> some View {
        let on = pick == o.k
        return Button { Haptic.select(); withAnimation(V3Motion.touch) { pick = o.k } } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(o.t).font(.body.weight(.bold))
                    Spacer(minLength: 6)
                    if o.best { Text("Conseillé").font(.footnote.weight(.bold)).foregroundStyle(V3C.accentSoft) }
                }
                Text(o.s).font(.subheadline).foregroundStyle(.secondary)
            }
            .foregroundStyle(V3C.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(on ? V3C.accent : .clear, lineWidth: 2)).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func apply() {
        guard !busy else { return }
        busy = true
        Task {
            if let v = await Nut.shared.get(FormeProg.self, "formefix", ["id": id, "k": pick]) { Haptic.note(.success); show(v); Nut.shared.rev += 1 }
            busy = false
        }
    }
}

/// Dans la fiche d'un exercice : la force estimée, et l'accès à la page.
struct V3ProgressionLink: View {
    let id: String
    @State private var d: FormeProg?
    var body: some View {
        Group {
            if let d, d.v > 0 {
                NavigationLink(value: V3Route.progression(id)) {
                    V3Row(leading: V3Badge(d.st == "stuck" ? "🔁" : "📈"), title: d.st == "stuck" ? "Ça n'avance plus : quoi changer ?" : "Ma progression", subtitle: "\(Fmt.num(d.v)) kg estimés sur une répétition").v3Card(22)
                }.buttonStyle(V3PressStyle())
            }
        }.task { d = await Nut.shared.get(FormeProg.self, "formeprog", ["id": id]) }
    }
}

/// Les exercices qui n'avancent plus, dans Performances.
struct V3StuckSection: View {
    let push: (V3Route) -> Void
    @ObservedObject private var nut = Nut.shared
    @State private var d: FormeStuck?
    var body: some View {
        Group {
            if let d, !d.list.isEmpty {
                VStack(alignment: .leading, spacing: 20) {
                    V3Section("À débloquer")
                    V3Group {
                        ForEach(Array(d.list.prefix(3).enumerated()), id: \.element.id) { i, x in
                            if i > 0 { V3Divider(inset: 62) }
                            Button { Haptic.select(); push(.progression(x.id)) } label: { V3Row(leading: V3Badge("🔁"), title: x.n, subtitle: x.s) }.buttonStyle(V3PressStyle())
                        }
                    }
                }
            }
        }.task(id: nut.rev) { d = await nut.get(FormeStuck.self, "formestuck") }
    }
}

// MARK: - Protéines et force

struct V3ProteinPage: View {
    @State private var d: FormeProt?
    var body: some View {
        V3DetailStage(title: "Protéines et force") { hero } panel: { content }
            .task { d = await Nut.shared.get(FormeProt.self, "formeprot") }
    }
    @ViewBuilder private var hero: some View {
        if let d {
            VStack(alignment: .leading, spacing: 8) {
                Text(d.title).font(.largeTitle.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
                Text(d.text).fixedSize(horizontal: false, vertical: true)
                if d.ok {
                    HStack(alignment: .bottom, spacing: 20) {
                        column(d.hit, d, "\(d.nh) semaines avec l'objectif atteint", V3C.ink)
                        column(d.miss, d, "\(d.nm) semaines avec l'objectif manqué", V3C.ink.opacity(0.45))
                    }.padding(.top, 10)
                }
            }
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 240) }
    }
    private func column(_ v: Double, _ d: FormeProt, _ t: String, _ c: Color) -> some View {
        let top = max(abs(d.hit), abs(d.miss), 0.1)
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(v < 0 ? "−" : "+") \(Fmt.num(abs(v))) %").font(.title.weight(.heavy)).monospacedDigit()
            UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 14, style: .continuous).fill(c).frame(height: max(6, 150 * max(v, 0) / top))
            Text(t).font(.footnote).foregroundStyle(V3C.ink.opacity(0.78)).fixedSize(horizontal: false, vertical: true).frame(minHeight: 36, alignment: .top)
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
    @ViewBuilder private var content: some View {
        if let d {
            V3Section("Tes \(d.weeks.count) dernières semaines")
            HStack(spacing: 5) {
                ForEach(Array(d.weeks.enumerated()), id: \.offset) { _, w in square(w) }
            }
            VStack(alignment: .leading, spacing: 6) {
                key("hit", "Objectif de protéines atteint"); key("miss", "Objectif manqué"); key("none", "Pas assez de repas notés, ou pas de muscu")
            }
            Text("C'est un constat sur toi, pas une preuve : le sommeil et le repos comptent aussi.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
    private func square(_ w: FormeProt.Week) -> some View {
        tile(w.st).frame(height: 34).frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Semaine du \(Fmt.shortDate(w.t))").accessibilityValue(w.st == "hit" ? "objectif atteint" : w.st == "miss" ? "objectif manqué" : "pas assez de données")
    }
    @ViewBuilder private func tile(_ st: String) -> some View {
        let r = RoundedRectangle(cornerRadius: 8, style: .continuous)
        if st == "hit" { r.fill(V3C.accent) } else if st == "miss" { r.strokeBorder(V3C.ink.opacity(0.5), lineWidth: 2) } else { r.fill(V3C.track) }
    }
    private func key(_ st: String, _ t: String) -> some View {
        HStack(spacing: 10) { tile(st).frame(width: 20, height: 20); Text(t).font(.subheadline).foregroundStyle(.secondary) }
    }
}

// MARK: - Prévisions de temps

struct V3PredictSection: View {
    /// « run » ou « bike ».
    let k: String
    let color: Color
    let detail: (String) -> Void
    @ObservedObject private var nut = Nut.shared
    @State private var d: FormePred?
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let d {
                V3Section(k == "run" ? "Tes temps possibles aujourd'hui" : "Tes temps possibles à vélo")
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(d.rows.enumerated()), id: \.element.n) { i, r in
                        if i > 0 { V3Divider(inset: 18) }
                        Button { detail(r.id) } label: { row(r) }.buttonStyle(V3PressStyle()).accessibilityHint("Ouvre la sortie qui sert de base")
                    }
                    Text([d.text, d.far].filter { !$0.isEmpty }.joined(separator: " ")).font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true).padding(18)
                }.v3Card()
            }
        }
        // D'abord les moyennes, tout de suite ; puis les meilleurs passages, plus longs à lire.
        .task(id: "\(k)-\(nut.rev)") {
            if d == nil || d?.k != k { d = await nut.get(FormePred.self, "formepred", ["k": k, "fast": true]) }
            if let v = await nut.get(FormePred.self, "formepred", ["k": k]), !Task.isCancelled { withAnimation(V3Motion.pass) { d = v } }
        }
    }
    private func row(_ r: FormePred.Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(r.n).font(.body.weight(.semibold))
                if r.far {
                    Text("Prudent").font(.caption.weight(.bold)).foregroundStyle(.secondary).padding(.horizontal, 8).padding(.vertical, 2).background(V3C.fill, in: Capsule())
                }
                Spacer(minLength: 8)
                Text(r.v).font(.title2.weight(.bold)).monospacedDigit().contentTransition(.numericText())
            }
            HStack(alignment: .firstTextBaseline) {
                Text(r.s).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(r.p).foregroundStyle(color).monospacedDigit()
            }.font(.footnote)
            if r.d != 0 { Text(symbol: r.d > 0 ? "arrow.up.right" : "arrow.down.right", r.ds).font(.footnote.weight(.semibold)).foregroundStyle(r.d > 0 ? V3C.green : .orange) }
        }
        .foregroundStyle(V3C.ink).multilineTextAlignment(.leading).padding(.horizontal, 18).padding(.vertical, 12)
        .contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

// MARK: - Dans le Journal

/// La condition physique, puis trois portes : l'effort, la récupération, les protéines.
struct V3FormeSection: View {
    let stamp: String
    let push: (V3Route) -> Void
    @ObservedObject private var nut = Nut.shared
    @State private var c: FormeCharge?
    @State private var r: FormeRec?
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            V3Section("Ma forme")
            V3FitnessCard(stamp: stamp) { push(.fitness) }
            V3Group {
                link("⚡", "Effort de la semaine", c?.title ?? "Tous tes sports, comparés à ton habitude", .effort)
                V3Divider(inset: 62)
                link("🫀", "Récupération", r?.title ?? "Muscle par muscle", .recovery)
                V3Divider(inset: 62)
                link("🍎", "Protéines et force", "Ce que tes repas changent, chez toi", .proteins, pro: true)
            }
        }
        .task(id: "\(stamp)-\(nut.rev)") {
            c = await nut.get(FormeCharge.self, "formecharge")
            r = await nut.get(FormeRec.self, "formerec")
        }
    }
    private func link(_ e: String, _ t: String, _ s: String, _ to: V3Route, pro: Bool = false) -> some View {
        Button { Haptic.select(); push(to) } label: { V3Row(leading: V3Badge(e), title: t, subtitle: s, pro: pro) }.buttonStyle(V3PressStyle())
    }
}
