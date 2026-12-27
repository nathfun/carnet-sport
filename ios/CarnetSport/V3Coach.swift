import SwiftUI
import Charts

// MARK: - Coach (Premium) : la partie calculée sur l'iPhone, sans IA ni réseau (moteur : coach.js)

struct CoachTip: Decodable, Hashable { let k, t, s: String }
struct CoachBrief: Decodable, Identifiable {
    struct Row: Decodable, Hashable { let n, s, v, k, why: String }
    let sid, name, t, s: String; let rows, all: [Row]
    var id: String { sid }
}
struct CoachHome: Decodable {
    struct Last: Decodable { let id, t, name: String; let at: Double }
    struct Week: Decodable { let at: Double; let t: String }
    var brief: CoachBrief?; var last: Last?; var week: Week?
}
struct CoachDay: Decodable {
    var ia: Bool?; var follow: String?
    struct Point: Decodable, Hashable { let k, id, t, s: String }
    struct Compare: Decodable { let n, kg, pkg: String; let at: Double; let now, old: [Double] }
    struct Next: Decodable, Hashable { let n, s, v, k: String }
    let id, k, name: String; let at: Double; let min: Int; let title: String
    let points: [Point]; var chart: Compare?; let next: [Next]; let todo: Int; let latest: Bool
}
struct CoachFollow: Decodable {
    struct Pt: Decodable, Hashable { let t, v: Double }
    struct Graph: Decodable { let n: String; let pts: [Pt]; let d: Double }
    struct Advice: Decodable, Hashable { let t: String; let at: Double; let st, s: String }
    struct Entry: Decodable, Identifiable { let id, k: String; let at: Double; let t, s: String }
    var graph: Graph?; let adv: [Advice]; let hist: [Entry]
}
struct CoachWeek: Decodable {
    var ia: Bool?
    struct Muscle: Decodable, Hashable { let n: String; let v, o: Int }
    struct Prop: Decodable, Hashable { let k, sid: String; let d: Double; let t, s: String; let on: Bool }
    let at, to: Double; let title: String; let over: Bool; let sessions, goal: Int; let run, bike: Double; let prot: Int
    let mus: [Muscle]; let text: String; let props: [Prop]
}
struct CoachMe: Decodable { let tone: String; let before, during, after, sunday: Bool; let sens, pref, obj, salle: String }
struct CoachEnd: Decodable {
    struct Meal: Decodable { let i: Int; let n, items: String; let kcal, p: Double }
    let id, name: String; let min, sets, vol, diff: Int; let prs: [String]; let flame: Int; let week: Bool
    let feel: String; let feels, badges: [String]; var meal: Meal?
    /// Sans Premium : le record en chiffres, les analyses offertes restantes, et l'offre à montrer (« record », « after » ou rien).
    struct Rec: Decodable { let n: String; let kg, old: Double; let r, e, oe: Int }
    var rec: Rec?; var left: Int?; var used: Bool?; var offer: String?
}

/// Ouvre l'écran de fin quand une séance vient d'être enregistrée (iPhone ou montre).
@MainActor final class CoachUI: ObservableObject {
    static let shared = CoachUI()
    @Published var ended: IDBox?
    /// Présentation de Premium, une fois par compte.
    @Published var intro = false
    func finished(_ id: String) {
        guard !id.isEmpty else { return }
        // Le temps que l'écran de séance se referme.
        Task { @MainActor in try? await Task.sleep(nanoseconds: 450_000_000); ended = IDBox(id: id) }
    }
}

enum CoachC {
    static let watch = Color(red: 1, green: 0.7, blue: 0.25)
    static func color(_ k: String) -> Color { k == "good" || k == "ok" ? V3C.green : k == "watch" || k == "no" ? watch : k == "up" ? Color(red: 0.42, green: 0.68, blue: 1) : .secondary }
    static func day(_ t: Double, _ f: String = "d MMM") -> String {
        let d = DateFormatter(); d.locale = Locale(identifier: "fr_FR"); d.dateFormat = f; return d.string(from: Date(timeIntervalSince1970: t / 1000))
    }
}

/// Le signe du coach : la mascotte. Animée en grand, fixe en petit.
/// `plain` garde le simple pictogramme là où elle doit se taire : pendant la séance, ou si elle est déjà à l'écran.
struct CoachMark: View {
    var size: CGFloat = 34
    var plain = false
    var body: some View {
        if plain {
            Image(systemName: "flame.fill").font(.system(size: size * 0.48, weight: .semibold)).foregroundStyle(.white)
                .frame(width: size, height: size).background(V3C.accentGradient, in: Circle()).accessibilityHidden(true)
        } else { V3Mascot(height: size * 1.15, frozen: size < 56).frame(minWidth: size < 56 ? size : nil) }
    }
}
struct CoachWho: View {
    let sub: String
    var plain = false
    var body: some View {
        HStack(spacing: 10) {
            CoachMark(plain: plain)
            VStack(alignment: .leading, spacing: 0) { HStack(spacing: 5) { Text(plain ? "Coach" : "Braizy").font(.subheadline.weight(.bold)); V3ProStar(size: 13) }; Text(sub).font(.footnote).foregroundStyle(.secondary) }
        }
    }
}
struct CoachLoadRow: View {
    let n, s, v, k: String
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(n).font(.callout.weight(.semibold)).lineLimit(2)
                Text(s).font(.footnote).foregroundStyle(.secondary)
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(v).v3Rounded(17).foregroundStyle(k == "up" ? V3C.accentSoft : k == "down" ? CoachC.watch : V3C.ink).layoutPriority(1)
        }.padding(.horizontal, 18).padding(.vertical, 10).frame(minHeight: 58).accessibilityElement(children: .combine)
    }
}
struct CoachSoftButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 16, weight: .semibold)).foregroundStyle(V3C.ink).frame(maxWidth: .infinity).frame(height: 50)
            .background(V3C.fill, in: Capsule()).scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
private var coachWash: LinearGradient { LinearGradient(colors: [V3C.accent.opacity(V3C.light ? 0.16 : 0.24), .clear], startPoint: .topLeading, endPoint: .bottomTrailing) }

// MARK: Accueil

/// Le coach dans « Ma journée » : la flamme et ses semaines de suite, ce qu'il a à dire maintenant, puis trois raccourcis. Une seule carte.
struct CoachDayCard: View {
    let home: V3.Home
    let rest: Bool
    let c: CoachHome
    /// Les charges de la séance qui attend, s'il y en a une.
    let brief: CoachBrief?
    let why: () -> Void
    let push: (V3Route) -> Void
    let detail: (String) -> Void
    @ObservedObject private var ai = CoachAI.shared
    @State private var chat = false

    private struct Tile: Identifiable { let id, icon, title, sub: String; let go: () -> Void }
    private var tiles: [Tile] {
        var l: [Tile] = []
        if ai.open { l.append(Tile(id: "ask", icon: "bubble.left.and.text.bubble.right", title: "Question", sub: "Demande-lui") { chat = true }) }
        if let x = c.last { l.append(Tile(id: "last", icon: "text.magnifyingglass", title: "Analyse", sub: x.name) { detail(x.id) }) }
        if let w = c.week { l.append(Tile(id: "week", icon: "calendar.badge.checkmark", title: "Bilan", sub: "De la semaine") { push(.coachWeek(w.at)) }) }
        if l.count < 3 { l.append(Tile(id: "track", icon: "chart.line.uptrend.xyaxis", title: "Suivi", sub: "Ses conseils") { push(.coach) }) }
        return l
    }
    /// Le message du moment : la séance à venir d'abord, sinon la dernière analyse, sinon le bilan.
    private var message: (who: String, t: String, s: String) {
        if let b = brief { return ("Pour \(b.name), aujourd'hui", b.t, b.s) }
        if let l = c.last { return ("Sur ta dernière séance", l.t, "\(l.name) · \(CoachC.day(l.at, "EEEE d MMMM"))") }
        if let w = c.week { return ("Sur ta semaine", w.t, "") }
        return ("À tes côtés", "Ton suivi commence ici", "Fais une première séance, il te dira ce qu'il en pense.")
    }

    var body: some View {
        VStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                V3FlameLine(home: home, rest: rest) { push(.flame) }
                    .tourAnchor("flame").id("flame")
                V3Divider(inset: 18)
                Button { Haptic.select(); push(.coach) } label: { head }.buttonStyle(V3PressStyle()).accessibilityHint("Ouvre le suivi du coach")
                if let b = brief {
                    ForEach(b.rows, id: \.self) { r in V3Divider(inset: 18); CoachLoadRow(n: r.n, s: r.s, v: r.v, k: r.k) }
                    if !b.all.isEmpty { Button("Pourquoi ces charges ?", action: why).buttonStyle(CoachSoftButton()).padding(.horizontal, 16).padding(.top, 8) }
                }
                if brief != nil {
                    V3Hint(key: "brief", title: "Ton coach a préparé ta séance", text: "« Commencer », en haut, lance la séance avec ces charges déjà remplies. « Pourquoi ces charges ? » t'explique chaque choix.")
                        .padding(.horizontal, 16).padding(.top, 8)
                }
                HStack(alignment: .top, spacing: 8) { ForEach(tiles) { tile($0) } }.fixedSize(horizontal: false, vertical: true).padding(16)
            }
            .background(coachWash).v3Card().clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .task { await ai.load() }.sheet(isPresented: $chat) { V3CoachChat(on: "") }
    }
    private var head: some View {
        let m = message
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(spacing: 5) { Text("Braizy").foregroundStyle(V3C.ink); V3ProStar(size: 13); Text(m.who).foregroundStyle(.secondary).lineLimit(1) }.font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            Text(m.t).font(.title2.weight(.bold))
            if !m.s.isEmpty { Text(m.s).font(.callout).foregroundStyle(.secondary) }
        }
        .foregroundStyle(V3C.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
    }
    private func tile(_ x: Tile) -> some View {
        Button { Haptic.select(); x.go() } label: {
            VStack(alignment: .leading, spacing: 2) {
                Image(systemName: x.icon).font(.system(size: 19, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(height: 26, alignment: .leading).padding(.bottom, 6)
                Text(x.title).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink)
                Text(x.sub).font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1).minimumScaleFactor(0.8).padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(V3C.ink.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle()).accessibilityElement(children: .combine)
    }
}
struct CoachBriefSheet: View {
    let b: CoachBrief
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(b.s).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    V3Group { ForEach(Array(b.all.enumerated()), id: \.offset) { i, r in if i > 0 { V3Divider(inset: 18) }; CoachLoadRow(n: r.n, s: r.why, v: r.v, k: r.k) } }
                    Text("La charge monte quand tu as fait toutes tes séries au maximum des répétitions prévues. Elle baisse quand tu es loin du minimum. Tu peux tout changer pendant la séance.")
                        .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }.padding(16)
            }.background(V3SheetBackground()).navigationTitle(b.name).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }.preferredColorScheme(V3C.scheme)
    }
}

// MARK: Pendant la séance

struct CoachTipCard: View {
    let tip: CoachTip
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CoachMark(plain: true)
            VStack(alignment: .leading, spacing: 3) {
                Text(tip.t).font(.body.weight(.bold))
                Text(tip.s).font(.subheadline).foregroundStyle(.secondary)
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            V3ProStar(size: 14)
        }.padding(16).background(coachWash).v3Card(22).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityElement(children: .combine)
    }
}

// MARK: Analyse d'une séance

struct CoachDayBody: View {
    let id: String
    /// Change quand la personne dit comment s'est passée la séance.
    var stamp = ""
    /// Écran de fin : on laisse le temps de dire comment ça s'est passé avant d'écrire.
    var patient = false
    /// Écran de fin : la flamme est déjà en haut.
    var plain = false
    @ObservedObject private var nut = Nut.shared
    @ObservedObject private var ai = CoachAI.shared
    @State private var d: CoachDay?
    @State private var busy = false
    @State private var error = ""
    @State private var writing = false
    @State private var chat = false
    @State private var consent = false
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let d {
                VStack(alignment: .leading, spacing: 12) {
                    CoachWho(sub: "\(d.name) · \(Fmt.minutes(d.min))", plain: plain)
                    Text(d.title).font(.system(size: 27, weight: .bold)).tracking(-0.3).fixedSize(horizontal: false, vertical: true)
                }
                if let c = d.chart { chart(c) }
                if !d.points.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(d.points.enumerated()), id: \.offset) { i, p in
                            if i > 0 { V3Divider(inset: 0) }
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Circle().fill(CoachC.color(p.k)).frame(width: 10, height: 10)
                                VStack(alignment: .leading, spacing: 3) { Text(p.t).font(.body.weight(.semibold)); Text(p.s).font(.subheadline).foregroundStyle(.secondary) }
                                    .fixedSize(horizontal: false, vertical: true)
                            }.padding(.vertical, 13)
                        }
                    }.padding(.horizontal, 18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                }
                if let f = d.follow, !f.isEmpty {
                    HStack(alignment: .top, spacing: 12) { Image(systemName: "checklist").foregroundStyle(V3C.accentSoft); Text(f).font(.subheadline); Spacer(minLength: 0) }
                        .fixedSize(horizontal: false, vertical: true).padding(16).v3Card(22)
                }
                if writing { HStack(spacing: 10) { ProgressView().controlSize(.small); Text("Ton coach écrit son analyse…").font(.footnote).foregroundStyle(.secondary) }.padding(.horizontal, 4) }
                if !d.next.isEmpty { next(d); V3Hint(key: "analyse", title: "La suite est déjà prête", text: "Ces charges seront remplies la prochaine fois. Quand un bouton « Appliquer » apparaît, rien ne change tant que tu ne l'as pas touché.") }
                if ai.open { ask(d) }
                Text(d.ia == true ? "Les chiffres sont calculés par l'app. Le texte est écrit par une IA et ne remplace pas un médecin." : "Calculé sur ton iPhone à partir de tes séries. Ces conseils ne remplacent pas un médecin.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
            }
        }
        .task(id: "\(id)-\(stamp)-\(nut.rev)") { await reload() }
        .task(id: "\(id)-\(patient)-\(ai.st?.ok == true)") {
            await ai.load()
            if patient { try? await Task.sleep(nanoseconds: 12_000_000_000) } else { try? await Task.sleep(nanoseconds: 500_000_000) }
            if !Task.isCancelled { await write(false) }
        }
        .sheet(isPresented: $chat) { V3CoachChat(on: "day:" + id) }
        .sheet(isPresented: $consent) { V3CoachConsent() }
    }
    func reload() async { if let v = await nut.get(CoachDay.self, "coachday", ["id": id]) { withAnimation(V3Motion.pass) { d = v } } }
    /// L'analyse calculée est déjà à l'écran : si l'IA ne répond pas, il ne manque rien.
    func write(_ asked: Bool) async {
        guard ai.st?.ok == true, !writing, let v = d, v.ia != true, asked || Date().timeIntervalSince1970 * 1000 - v.at < 2.2 * 86_400_000 else { return }
        withAnimation { writing = true }; error = ""
        // Tâche à part : quitter l'écran ne fait pas perdre une analyse déjà payée.
        await Task { @MainActor in
            do { _ = try await nut.call(CoachDone.self, "coachiaday", ["id": id, "ask": asked], wait: 50) } catch { if asked { self.error = error.localizedDescription } }
        }.value
        await reload(); withAnimation { writing = false }
    }
    func ask(_ d: CoachDay) -> some View {
        VStack(spacing: 10) {
            if ai.st?.ok != true {
                Button { consent = true } label: { V3Row(leading: Image(systemName: "text.bubble").font(.system(size: 19)).foregroundStyle(V3C.accentSoft).frame(width: 30), title: "Une analyse écrite pour toi", subtitle: "Ton coach peut aller plus loin, avec ton accord", pro: true).v3Card(22) }.buttonStyle(V3PressStyle())
            } else {
                if d.ia != true && !writing { Button { Task { await write(true) } } label: { Label("Demander son avis au coach", systemImage: "text.bubble") }.buttonStyle(CoachSoftButton()) }
                Button { chat = true } label: {
                    HStack { Text("Une question sur cette séance ?").foregroundStyle(.secondary); Spacer(); Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold)).foregroundStyle(.white).frame(width: 34, height: 34).background(V3C.accent, in: Circle()) }
                        .padding(.leading, 18).padding(.trailing, 8).frame(height: 50).background(V3C.fill, in: Capsule())
                }.buttonStyle(V3PressStyle())
            }
        }
    }
    func next(_ d: CoachDay) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            V3Header("La prochaine fois")
            V3Group {
                ForEach(Array(d.next.enumerated()), id: \.offset) { i, r in if i > 0 { V3Divider(inset: 18) }; CoachLoadRow(n: r.n, s: r.s, v: r.v, k: r.k) }
                if d.todo > 0 {
                    Button(d.todo > 1 ? "Appliquer \(d.todo) changements" : "Appliquer à \(d.name)") { apply() }.buttonStyle(V3PrimaryStyle(height: 50)).disabled(busy).padding(16)
                } else {
                    V3Divider(inset: 0)
                    Label("Déjà prêt pour ta prochaine séance", systemImage: "checkmark").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.green).padding(16)
                }
            }
            if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
        }
    }
    func apply() {
        busy = true; error = ""
        Task {
            do { let v = try await nut.call(CoachDay.self, "coachapply", ["id": id]); withAnimation { d = v }; Haptic.note(.success) }
            catch { self.error = error.localizedDescription }
            busy = false
        }
    }
    struct Bar: Identifiable { let id: Int; let x, who: String; let v: Double }
    func chart(_ c: CoachDay.Compare) -> some View {
        let old = "\(CoachC.day(c.at))\(c.pkg == "0" ? "" : ", \(c.pkg) kg")", now = c.kg == "0" ? "Cette séance" : "Cette séance, \(c.kg) kg"
        var bars: [Bar] = []
        for i in 0..<Swift.max(c.old.count, c.now.count) {
            if i < c.old.count { bars.append(Bar(id: i * 2, x: "Série \(i + 1)", who: old, v: c.old[i])) }
            if i < c.now.count { bars.append(Bar(id: i * 2 + 1, x: "Série \(i + 1)", who: now, v: c.now[i])) }
        }
        return VStack(alignment: .leading, spacing: 12) {
            Text("\(c.n), répétitions").font(.headline)
            Chart(bars) { b in
                BarMark(x: .value("Série", b.x), y: .value("Répétitions", b.v), width: .fixed(22)).position(by: .value("Séance", b.who)).cornerRadius(6)
                    .foregroundStyle(by: .value("Séance", b.who))
                    .annotation(position: .top) { Text("\(Int(b.v))").font(.system(.caption, design: .rounded, weight: .semibold)).foregroundStyle(b.who == now ? V3C.ink : Color.secondary) }
            }
            .chartForegroundStyleScale(domain: [old, now], range: [V3C.ink.opacity(0.22), V3C.accent])
            .chartYAxis(.hidden).chartXAxis { AxisMarks { _ in AxisValueLabel() } }.chartLegend(position: .bottom, alignment: .leading)
            .frame(height: 178)
        }.padding(18).v3Card()
    }
}

// MARK: Fin de séance (pour tout le monde)

struct V3EndSheet: View {
    let id: String
    /// Essai par l'administrateur : « free », « after » ou « record ». Rien n'est compté.
    var test = ""
    @ObservedObject private var nut = Nut.shared
    @ObservedObject private var pro = Premium.shared
    @Environment(\.dismiss) private var dismiss
    @State private var d: CoachEnd?
    @State private var me: CoachMe?
    @State private var feel = ""
    @State private var ate = false
    @State private var shown = false
    @State private var publish = false
    @State private var share = false
    @State private var buy = false
    @State private var error = ""
    /// Sans Premium : l'analyse offerte et l'offre.
    private enum Gift { case idle, reading, open }
    @State private var gift = Gift.idle
    @State private var left = 0
    @State private var offer = ""
    @State private var offerUp = false
    @State private var talk: V3Mood?
    /// Le grand écran de record ne concerne que la version où Premium se vend.
    private var hero: CoachEnd.Rec? { AppMode.free ? nil : d?.rec }
    var body: some View {
        ScrollView {
            if let d {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Séance terminée").font(.system(size: 32, weight: .heavy)).tracking(-0.5)
                        Text(d.name).font(.headline).foregroundStyle(.secondary)
                    }.padding(.top, 26)
                    if let r = hero { V3RecordHero(rec: r, plates: V3Stage.loads.count) } else { flame(d) }
                    HStack(spacing: 10) {
                        tile("\(d.min)", "min", "durée"); tile("\(d.sets)", "", d.sets > 1 ? "séries" : "série")
                        tile(Fmt.num(Double(d.vol), 0), "kg", d.diff == 0 ? "soulevés" : "\(d.diff > 0 ? "+" : "−")\(Fmt.num(Double(abs(d.diff)), 0)) kg")
                    }
                    if !pro.unlocked { coach(d) }
                    if !d.prs.isEmpty && (hero == nil || d.prs.count > 1) { note("trophy.fill", d.prs.count > 1 ? "\(d.prs.count) nouveaux records" : "Nouveau record", d.prs.joined(separator: ", ")) }
                    note("flame.fill", d.flame > 0 ? "\(d.flame) semaine\(d.flame > 1 ? "s" : "") de suite" : "Ta flamme se prépare", d.week ? "Cette semaine est validée." : "Continue cette semaine pour la garder.")
                    if !d.badges.isEmpty { note("medal.fill", d.badges.count > 1 ? "\(d.badges.count) badges débloqués" : "Badge débloqué", d.badges.joined(separator: ", ")) }
                    if test.isEmpty { V3StravaLine(id: id) }
                    feeling(d)
                    if pro.unlocked { if me?.after != false && d.sets > 0 { CoachDayBody(id: id, stamp: feel, patient: feel.isEmpty, plain: true) } }
                    if let m = d.meal { meal(m) }
                    if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
                    VStack(spacing: 10) {
                        Button("Terminer") { dismiss() }.buttonStyle(V3PrimaryStyle(height: 54))
                        if test.isEmpty && d.sets > 0 { Button { share = true } label: { Label("Partager ma séance", systemImage: "square.and.arrow.up") }.buttonStyle(CoachSoftButton()) }
                        Button { publish = true } label: { Label("Ajouter des photos et un texte", systemImage: "photo.on.rectangle") }.buttonStyle(CoachSoftButton())
                    }.padding(.top, 4)
                }.padding(.horizontal, 16).padding(.bottom, 30)
            } else if !error.isEmpty { VStack(spacing: 14) { Text(error).foregroundStyle(.secondary); Button("Fermer") { dismiss() }.buttonStyle(CoachSoftButton()) }.padding(40) }
            else { ProgressView().frame(maxWidth: .infinity).padding(80) }
        }
        .scrollIndicators(.hidden).background(V3Background()).foregroundStyle(V3C.ink).preferredColorScheme(V3C.scheme)
        .task {
            do { let v = try await nut.call(CoachEnd.self, "coachend", ["id": id, "test": test]); feel = v.feel; left = v.left ?? 0; offer = v.offer ?? ""; gift = v.used == true ? .open : .idle; d = v; Haptic.note(.success) }
            catch { self.error = "Ta séance est bien enregistrée. Tu la retrouves dans ton historique." }
            me = await nut.get(CoachMe.self, "coachme")
            await propose()
        }
        .onDisappear { V3Stage.loads = [] }
        .sheet(isPresented: $share) { SShareCards(id: id) }
        .sheet(isPresented: $publish) { SActEditor(id: id, name: d?.name ?? "Séance", pub: ActPub(txt: "", ph: []), hide: false) }
        .sheet(isPresented: $buy) { if let t = pitch { V3Paywall(title: t) } else { V3Paywall() } }
    }

    // MARK: Sans Premium

    /// Une seule chose à la fois : l'analyse offerte, puis l'offre, sinon la ligne discrète.
    @ViewBuilder private func coach(_ d: CoachEnd) -> some View {
        if gift == .open {
            VStack(alignment: .leading, spacing: 14) { CoachDayBody(id: id, stamp: feel, plain: true); if d.used != true { V3Pips(left: left).padding(.horizontal, 4) } }.transition(.opacity.combined(with: .offset(y: 24)))
        } else if left > 0 && d.sets > 0 {
            V3FreeCard(left: left, sets: d.sets, reading: gift == .reading) { analyse() }.transition(.opacity)
        } else if offer == "record" || offer == "after", pro.monthly != nil || pro.yearly != nil {
            // La place est déjà prise pendant que le record s'anime : la carte apparaît sans rien pousser.
            V3OfferCard(title: offer == "record" ? "Et la prochaine fois ?" : "Braizy a suivi 3 de tes séances",
                        text: offer == "record" ? "À partir de ce record, Braizy prépare tes charges pour chaque exercice." : "Avec Premium, il continue à chaque séance : tes charges avant, ses conseils pendant, son analyse après.",
                        button: pro.trial ? "Essayer \(pro.trialDays) jours gratuits" : "Voir Premium") { buy = true } later: { withAnimation(V3Motion.pass) { offer = "" } }
                .opacity(offerUp ? 1 : 0).offset(y: offerUp ? 0 : 50).allowsHitTesting(offerUp).accessibilityHidden(!offerUp).transition(.opacity)
        } else { teaser.transition(.opacity) }
    }
    /// Le titre de la page Premium reprend ce que la personne vient de vivre.
    private var pitch: String? {
        guard !offer.isEmpty else { return nil }
        if offer == "record", let r = d?.rec { return "\(Fmt.num(r.kg)) kg × \(r.r), c'est fait. Braizy prépare la suite." }
        return offer == "after" ? "Braizy connaît déjà 3 de tes séances" : nil
    }
    private func analyse() {
        guard gift == .idle else { return }
        Haptic.select(); error = ""; talk = .pense; withAnimation(V3Motion.pass) { gift = .reading }
        Task { @MainActor in
            async let pause: ()? = try? Task.sleep(nanoseconds: 1_700_000_000)
            let r = test.isEmpty ? await nut.get(CoachFree.self, "coachfree", ["id": id, "use": true]) : CoachFree(left: 2, used: true)
            _ = await pause
            guard let r, r.used else { talk = nil; withAnimation(V3Motion.pass) { gift = .idle }; error = "L'analyse n'a pas pu s'ouvrir. Réessaie."; return }
            talk = .parle; Haptic.note(.success); withAnimation(V3Motion.pass) { gift = .open }
            try? await Task.sleep(nanoseconds: 900_000_000); left = r.left
            try? await Task.sleep(nanoseconds: 1_500_000_000); talk = nil
        }
    }
    /// L'offre arrive après le record, jamais en même temps, et elle est comptée une fois affichée.
    private func propose() async {
        guard !pro.unlocked, !offer.isEmpty else { return }
        if pro.monthly == nil && pro.yearly == nil { await pro.load() }
        guard pro.monthly != nil || pro.yearly != nil else { return }
        try? await Task.sleep(nanoseconds: offer == "record" ? 1_900_000_000 : 500_000_000)
        guard !Task.isCancelled, !offer.isEmpty else { return }
        withAnimation(V3Motion.pass) { offerUp = true }
        if test.isEmpty { _ = await nut.get(NutOK.self, "coachoffer", ["id": id, "k": offer]) }
    }
    /// Un record, ou la séance qui valide la semaine : la flamme soulève la barre. Sinon, elle se tient au milieu de la barre remplie.
    @ViewBuilder private func flame(_ d: CoachEnd) -> some View {
        let h = V3Store.shared.data?.home, loads = V3Stage.loads
        if !d.prs.isEmpty || (d.week && h.map { $0.sessions == max($0.goal, 1) } == true) {
            V3Mascot(mood: talk ?? (shown ? .fiere : .present), height: 138, arms: true, plates: loads.count)
                .frame(maxWidth: .infinity).padding(.top, 16).padding(.bottom, 4)
                .task { try? await Task.sleep(nanoseconds: 350_000_000); shown = true }
        } else {
            ZStack {
                if !loads.isEmpty { V3Barbell(loads: shown ? loads : loads.map { _ in 0 }, height: 96) }
                V3Mascot(mood: talk ?? .present, height: loads.isEmpty ? 104 : 84)
            }.frame(maxWidth: .infinity).padding(.vertical, 6).onAppear { shown = true }
        }
    }
    func tile(_ v: String, _ u: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) { Text(v).v3Rounded(24, .bold); if !u.isEmpty { Text(u).font(.footnote).foregroundStyle(.secondary) } }.lineLimit(1).minimumScaleFactor(0.6)
            Text(l).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).v3Card(20)
    }
    func note(_ icon: String, _ t: String, _ s: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 21)).foregroundStyle(V3C.accentSoft).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) { Text(t).font(.body.weight(.semibold)); Text(s).font(.footnote).foregroundStyle(.secondary) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.padding(16).v3Card(22)
    }
    func feeling(_ d: CoachEnd) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Comment s'est passée la séance ?").font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(d.feels, id: \.self) { f in
                        Button {
                            Haptic.select(); let before = feel; feel = f
                            Task { if !(await nut.act("coachfeel", ["id": id, "feel": f])) { feel = before; error = "Ton ressenti n'a pas été enregistré. Réessaie." } }
                        } label: {
                            Text(f).font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(height: 40)
                                .foregroundStyle(feel == f ? .white : V3C.ink).background(feel == f ? V3C.accent : V3C.fill, in: Capsule())
                        }.buttonStyle(V3PressStyle()).accessibilityAddTraits(feel == f ? .isSelected : [])
                    }
                }
            }
        }
    }
    var teaser: some View {
        Button { buy = true } label: {
            HStack(spacing: 12) {
                CoachMark(plain: true)
                VStack(alignment: .leading, spacing: 2) { HStack(spacing: 6) { Text("L'analyse du coach").font(.callout.weight(.semibold)); V3ProStar() }; Text("Ce qui a progressé, et quoi faire la prochaine fois").font(.footnote).foregroundStyle(.secondary) }.multilineTextAlignment(.leading)
                Spacer(minLength: 4); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }.padding(16).v3Card(22)
        }.buttonStyle(V3PressStyle())
    }
    func meal(_ m: CoachEnd.Meal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            V3Header("Ton repas après la séance")
            VStack(alignment: .leading, spacing: 4) {
                Text(m.n).font(.body.weight(.semibold))
                Text(m.items).font(.footnote).foregroundStyle(.secondary)
                Text(nut.line("", m.kcal, m.p)).font(.footnote).foregroundStyle(.secondary)
                Button {
                    Task { if await nut.act("coachmeal", ["i": m.i]) { ate = true; Haptic.note(.success) } else { error = "Le repas n'a pas été noté. Réessaie." } }
                } label: { Label(ate ? "Noté dans ta journée" : "J'ai mangé ça", systemImage: ate ? "checkmark" : "plus") }.buttonStyle(CoachSoftButton()).disabled(ate).padding(.top, 8)
            }.fixedSize(horizontal: false, vertical: true).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
        }
    }
}

// MARK: Mon suivi

struct V3CoachPage: View {
    @ObservedObject private var nut = Nut.shared
    @ObservedObject private var pro = Premium.shared
    @State private var d: CoachFollow?
    @State private var seg = 0
    @ObservedObject private var ai = CoachAI.shared
    @State private var chat = false
    @State private var detail: IDBox?
    @State private var buy = false
    private var list: [CoachFollow.Entry] {
        (d?.hist ?? []).filter { seg == 0 || (seg == 1 && $0.k == "gym") || (seg == 2 && $0.k == "week") || (seg == 3 && ($0.k == "run" || $0.k == "bike")) }
    }
    private var months: [(String, [CoachFollow.Entry])] {
        var out: [(String, [CoachFollow.Entry])] = []
        for e in list { let m = CoachC.day(e.at, "LLLL yyyy").capitalized(with: Locale(identifier: "fr_FR")); if out.last?.0 == m { out[out.count - 1].1.append(e) } else { out.append((m, [e])) } }
        return out
    }
    var body: some View {
        V3DetailStage(title: "Mon suivi") {
            if !pro.unlocked { locked } else if let d { says(d) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
        } panel: {
            if !pro.unlocked { offer }
            else if let d {
                if !ai.open, !ai.problem.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Discussion indisponible", systemImage: "bubble.left.and.exclamationmark.bubble.right").font(.subheadline.weight(.semibold))
                        Text(ai.problem).font(.footnote).foregroundStyle(.secondary)
                        Button("Réessayer") { Task { await ai.load(true) } }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    }.fixedSize(horizontal: false, vertical: true).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
                }
                V3Hint(key: "suivi", title: "Tout est rangé ici", text: "Chaque analyse, chaque bilan et chaque conseil, avec ce que tu en as fait. L'icône en haut à droite règle son ton et ce qu'il sait de toi.", down: true)
                if let g = d.graph { graph(g) }
                if !d.adv.isEmpty {
                    V3Section("Ses conseils")
                    HStack(spacing: 10) {
                        score(d.adv.filter { $0.st == "ok" }.count, "suivis", "checkmark.circle.fill", V3C.green)
                        score(d.adv.filter { $0.st != "ok" && $0.st != "no" }.count, "en cours", "clock.fill", CoachC.watch)
                        score(d.adv.filter { $0.st == "no" }.count, "à reprendre", "arrow.counterclockwise.circle.fill", V3C.ink.opacity(0.6))
                    }
                    V3Group { ForEach(Array(d.adv.enumerated()), id: \.offset) { i, a in if i > 0 { V3Divider(inset: 18) }; advice(a) } }
                }
                if !d.hist.isEmpty {
                    V3Section("Tout son suivi")
                    V3Segment(options: ["Tout", "Séances", "Bilans", "Cardio"], selected: $seg)
                    if list.isEmpty { Text("Rien dans cette catégorie pour l'instant.").font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 4) }
                    ForEach(months, id: \.0) { m in
                        V3Header(m.0)
                        V3Group { ForEach(Array(m.1.enumerated()), id: \.element.id) { i, e in if i > 0 { V3Divider(inset: 72) }; entry(e) } }
                    }
                }
            }
        }
        .toolbar { if pro.unlocked { ToolbarItem(placement: .topBarTrailing) { NavigationLink(value: V3Route.coachMe) { Image(systemName: "slider.horizontal.3") }.accessibilityLabel("Régler mon coach") } } }
        .task(id: "\(nut.rev)-\(pro.unlocked)") { if pro.unlocked, let v = await nut.get(CoachFollow.self, "coachfollow") { d = v }; if pro.unlocked { await ai.load() } }
        .sheet(isPresented: $chat) { V3CoachChat(on: "") }
        .sheet(item: $detail) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
        .sheet(isPresented: $buy) { V3Paywall() }
    }
    /// Sa dernière parole en grand, puis de quoi lui répondre.
    func says(_ d: CoachFollow) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let e = d.hist.first {
                HStack(spacing: 12) {
                    CoachMark(size: 64)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(e.k == "week" ? "Sur ta semaine" : e.k == "gym" ? "Sur ta dernière séance" : "Sur ta dernière sortie").font(.headline)
                        Text(CoachC.day(e.at, "EEEE d MMMM")).font(.subheadline).foregroundStyle(V3C.ink.opacity(0.75))
                    }
                }.accessibilityElement(children: .combine)
                Text(e.t).font(.largeTitle.weight(.heavy)).tracking(-0.6).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(e.s).font(.body).foregroundStyle(V3C.ink.opacity(0.78))
                HStack(spacing: 10) {
                    open(e) { Text(e.k == "week" ? "Lire le bilan" : "Lire l'analyse") }.buttonStyle(V3SceneButton())
                    if ai.open { V3RoundButton(symbol: "bubble.left.and.text.bubble.right", size: 56, tint: V3C.ink) { Haptic.select(); chat = true }.accessibilityLabel("Parler à ton coach") }
                }.padding(.top, 8)
            } else {
                CoachMark(size: 80)
                Text("Ton suivi commence ici").font(.largeTitle.weight(.heavy)).tracking(-0.6).accessibilityAddTraits(.isHeader)
                Text("Après ta première séance, tu trouveras ici son analyse, puis un bilan chaque semaine.").foregroundStyle(V3C.ink.opacity(0.78))
                if ai.open { Button { chat = true } label: { Label("Parler à ton coach", systemImage: "bubble.left.and.text.bubble.right") }.buttonStyle(V3SceneButton()).padding(.top, 8) }
            }
        }.fixedSize(horizontal: false, vertical: true).padding(.top, 8)
    }
    func score(_ n: Int, _ l: String, _ icon: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(c).frame(height: 26)
            Text("\(n)").v3Rounded(24, .bold)
            Text(l).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).v3Card(22).accessibilityElement(children: .combine)
    }
    var locked: some View {
        VStack(alignment: .leading, spacing: 14) {
            CoachMark(size: 80)
            Text("Un coach qui suit chaque séance").font(.largeTitle.weight(.heavy)).tracking(-0.6).accessibilityAddTraits(.isHeader)
            Button { buy = true } label: { Label("Découvrir Premium", systemImage: "star.fill") }.buttonStyle(V3SceneButton()).padding(.top, 8)
        }.fixedSize(horizontal: false, vertical: true).padding(.top, 8)
    }
    /// Ce qu'il fait, en quatre moments.
    var offer: some View {
        V3Group {
            V3Row(leading: V3Badge("🎯"), title: "Avant", subtitle: "Il prépare tes charges", chevron: false); V3Divider(inset: 62)
            V3Row(leading: V3Badge("⏱️"), title: "Pendant", subtitle: "Il t'aide entre les séries", chevron: false); V3Divider(inset: 62)
            V3Row(leading: V3Badge("📋"), title: "Après", subtitle: "Il analyse ta séance", chevron: false); V3Divider(inset: 62)
            V3Row(leading: V3Badge("📅"), title: "Le dimanche", subtitle: "Il fait le bilan de ta semaine", chevron: false)
        }
    }
    func graph(_ g: CoachFollow.Graph) -> some View {
        let lo = g.pts.map(\.v).min() ?? 0, hi = g.pts.map(\.v).max() ?? 1, pad = Swift.max(1, (hi - lo) * 0.25)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(g.n).font(.headline).lineLimit(2); Spacer(minLength: 8)
                Text("\(g.d > 0 ? "+" : g.d < 0 ? "−" : "")\(Fmt.num(abs(g.d))) kg").v3Rounded(19, .bold).foregroundStyle(g.d > 0 ? V3C.green : .secondary)
            }
            Text("Force estimée depuis le \(CoachC.day(g.pts.first?.t ?? 0, "d MMMM"))").font(.footnote).foregroundStyle(.secondary)
            Chart(g.pts, id: \.self) { p in
                LineMark(x: .value("Date", Date(timeIntervalSince1970: p.t / 1000)), y: .value("kg", p.v)).foregroundStyle(V3C.accent).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                PointMark(x: .value("Date", Date(timeIntervalSince1970: p.t / 1000)), y: .value("kg", p.v)).foregroundStyle(V3C.accent).symbolSize(p == g.pts.last ? 90 : 26)
            }.chartYScale(domain: (lo - pad)...(hi + pad)).chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { AxisGridLine().foregroundStyle(V3C.line); AxisValueLabel() } }
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))) } }.frame(height: 140)
        }.padding(18).v3Card()
    }
    func advice(_ a: CoachFollow.Advice) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) { Text(a.t).font(.callout.weight(.semibold)); Text("\(CoachC.day(a.at)) · \(a.s)").font(.footnote).foregroundStyle(.secondary) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            Text(a.st == "ok" ? "Suivi" : a.st == "no" ? "À reprendre" : "En cours").font(.footnote.weight(.bold)).foregroundStyle(a.st == "ok" ? V3C.green : a.st == "no" ? .secondary : CoachC.watch).fixedSize()
        }.padding(.horizontal, 18).padding(.vertical, 12)
    }
    func entry(_ e: CoachFollow.Entry) -> some View { open(e) { line(e) }.buttonStyle(V3PressStyle()) }
    @ViewBuilder func open<L: View>(_ e: CoachFollow.Entry, @ViewBuilder _ label: () -> L) -> some View {
        if e.k == "week", let t = Double(e.id.dropFirst()) { NavigationLink(value: V3Route.coachWeek(t)) { label() } }
        else { Button { detail = IDBox(id: e.id) } label: { label() } }
    }
    func line(_ e: CoachFollow.Entry) -> some View {
        HStack(spacing: 14) {
            VStack(spacing: 1) { Text(CoachC.day(e.at, "d")).v3Rounded(21, .bold); Text(CoachC.day(e.at, "EEE")).font(.caption).foregroundStyle(.secondary) }.frame(width: 42)
            VStack(alignment: .leading, spacing: 2) { Text(e.t).font(.callout.weight(.semibold)); Text(e.s).font(.footnote).foregroundStyle(.secondary) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }.foregroundStyle(V3C.ink).padding(.horizontal, 14).padding(.vertical, 12).contentShape(Rectangle())
    }
}

// MARK: Bilan de la semaine

struct V3CoachWeekPage: View {
    let t: Double
    @ObservedObject private var nut = Nut.shared
    @State private var d: CoachWeek?
    @State private var on: Set<Int> = []
    @ObservedObject private var ai = CoachAI.shared
    @State private var writing = false
    @State private var done = false
    @State private var error = ""
    var body: some View {
        V3DetailStage(title: "Bilan") {
            if let d {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        CoachMark(size: 64)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Ta semaine").font(.headline)
                            Text("\(CoachC.day(d.at)) au \(CoachC.day(d.to, "d MMMM"))\(d.over ? "" : ", en cours")").font(.subheadline).foregroundStyle(V3C.ink.opacity(0.75))
                        }
                    }.accessibilityElement(children: .combine)
                    Text(d.title).font(.largeTitle.weight(.heavy)).tracking(-0.6).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    V3Figures(main: ("\(d.sessions)/\(d.goal)", d.goal > 1 ? "séances" : "séance"), others: figures(d), size: 52)
                }.padding(.top, 8)
            } else if error.isEmpty { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
        } panel: {
            if let d {
                if !d.mus.isEmpty { muscles(d) }
                if !d.text.isEmpty { Text(d.text).font(.callout).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }
                if writing { HStack(spacing: 10) { ProgressView().controlSize(.small); Text("Ton coach écrit son bilan…").font(.footnote).foregroundStyle(.secondary) } }
                if done { Label("C'est dans ton programme", systemImage: "checkmark").font(.headline).foregroundStyle(V3C.green).padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card(22) }
                else if !d.props.isEmpty { props(d) }
                if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
                if d.ia == true { Text("Les chiffres sont calculés par l'app. Le texte est écrit par une IA et ne remplace pas un médecin.").font(.caption).foregroundStyle(.secondary) }
            } else if !error.isEmpty { Text(error).font(.subheadline).foregroundStyle(.secondary) }
        }
        .task { if let v = await nut.get(CoachWeek.self, "coachweek", ["t": t + 3_600_000]) { d = v; on = Set(v.props.indices.filter { v.props[$0].on }); await write(v) } else { error = "Le bilan n'a pas pu être calculé. Reviens sur cette page dans un instant." } }
    }
    func write(_ v: CoachWeek) async {
        await ai.load(); guard v.ia != true, v.over, ai.st?.ok == true else { return }
        withAnimation { writing = true }
        await Task { @MainActor in _ = try? await nut.call(CoachDone.self, "coachiaweek", ["t": t + 3_600_000], wait: 60) }.value
        if let n = await nut.get(CoachWeek.self, "coachweek", ["t": t + 3_600_000]) { withAnimation { d = n } }
        withAnimation { writing = false }
    }
    func figures(_ d: CoachWeek) -> [V3Figures.Item] {
        var l: [V3Figures.Item] = []
        if d.run > 0 { l.append((Fmt.num(d.run) + " km", "de course")) }
        if d.bike > 0 { l.append((Fmt.num(d.bike) + " km", "de vélo")) }
        if d.prot > 0 { l.append(("\(d.prot) g", "protéines/jour")) }
        return l
    }
    func muscles(_ d: CoachWeek) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Séries par muscle").font(.title3.weight(.bold))
            ForEach(d.mus, id: \.self) { m in
                HStack(spacing: 12) {
                    Text(m.n).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8).frame(width: 92, alignment: .leading)
                    GeometryReader { g in
                        Capsule().fill(V3C.track).overlay(alignment: .leading) {
                            Capsule().fill(Double(m.v) < Double(m.o) * 0.7 ? CoachC.watch : V3C.accent).frame(width: g.size.width * CGFloat(Swift.min(1, Double(m.v) / Double(Swift.max(m.o, 1)))))
                        }
                    }.frame(height: 10)
                    Text("\(m.v) / \(m.o)").v3Rounded(14).foregroundStyle(.secondary).frame(width: 54, alignment: .trailing)
                }.accessibilityElement(children: .combine)
            }
            Text("Le repère est une moyenne : l'important est l'équilibre entre tes muscles.").font(.caption).foregroundStyle(.secondary)
        }.padding(18).v3Card()
    }
    func props(_ d: CoachWeek) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            V3Section("Je te propose").padding(.bottom, 10)
            V3Group {
                ForEach(Array(d.props.enumerated()), id: \.offset) { i, p in
                    if i > 0 { V3Divider(inset: 18) }
                    Button { Haptic.select(); if on.contains(i) { on.remove(i) } else { on.insert(i) } } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) { Text(p.t).font(.callout.weight(.semibold)); Text(p.s).font(.footnote).foregroundStyle(.secondary) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 6)
                            Image(systemName: on.contains(i) ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(on.contains(i) ? V3C.accent : .secondary)
                        }.foregroundStyle(V3C.ink).padding(.horizontal, 18).padding(.vertical, 12).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(on.contains(i) ? .isSelected : [])
                }
                Button(on.count > 1 ? "Appliquer \(on.count) changements" : "Appliquer") {
                    let list = on.sorted().map { i -> [String: Any] in let p = d.props[i]; return ["k": p.k, "sid": p.sid, "d": p.d] }
                    error = ""
                    Task { if await nut.act("coachdo", ["list": list]) { withAnimation { done = true }; Haptic.note(.success) } else { error = "Rien n'a été changé. Réessaie." } }
                }.buttonStyle(V3PrimaryStyle(height: 50)).disabled(on.isEmpty).opacity(on.isEmpty ? 0.5 : 1).padding(16)
            }
        }
    }
}

// MARK: Mon coach (réglages)

struct V3CoachMePage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var d: CoachMe?
    @State private var tone = 0
    @State private var edit: String?
    @State private var text = ""
    @State private var clear = false
    @State private var consent = false
    @ObservedObject private var ai = CoachAI.shared
    @ObservedObject private var store = V3Store.shared
    private let tones = ["direct", "doux", "tech"]
    var body: some View {
        V3Page(title: "Mon coach") {
            if let d {
                V3Header("Ce qu'il sait de toi")
                V3Group {
                    info("target", "Objectif", d.obj.isEmpty ? "À préciser" : d.obj) { text = d.obj; edit = "obj" }
                    V3Divider(inset: 58)
                    NavigationLink(value: V3Route.salle) { V3Row(leading: icon("mappin.and.ellipse"), title: "Ma salle ou mon matériel", subtitle: d.salle.isEmpty ? "À choisir" : d.salle) }.buttonStyle(V3PressStyle())
                    V3Divider(inset: 58)
                    info("bandage", "Point sensible", d.sens.isEmpty ? "Aucun" : d.sens) { text = d.sens; edit = "sens" }
                    V3Divider(inset: 58)
                    info("hand.thumbsup", "Tu préfères", d.pref.isEmpty ? "Rien de noté" : d.pref) { text = d.pref; edit = "pref" }
                }
                V3Header("Sa façon de parler")
                V3Segment(options: ["Direct", "Encourageant", "Technique"], selected: Binding(get: { tone }, set: { i in tone = i; set(["tone": tones[i]]) }))
                V3Header("Quand il intervient")
                V3Group {
                    toggle("Avant la séance", "Les charges à viser", "before", d.before); V3Divider(inset: 18)
                    toggle("Pendant la séance", "Une phrase quand c'est utile", "during", d.during); V3Divider(inset: 18)
                    toggle("Après la séance", "Une analyse", "after", d.after); V3Divider(inset: 18)
                    toggle("Le dimanche", "Le bilan de la semaine", "sunday", d.sunday)
                }
                if ai.open {
                    V3Header("Intelligence artificielle")
                    V3Group {
                        Button { consent = true } label: { V3Row(leading: icon("lock.shield"), title: "Données envoyées à l'IA", subtitle: ai.st?.ok == true ? "Tu as donné ton accord. Tu peux l'arrêter ici." : "Rien n'est envoyé sans ton accord") }.buttonStyle(V3PressStyle())
                        if let s = ai.st, s.ok { V3Divider(inset: 58); V3Row(leading: icon("gauge.with.dots.needle.33percent"), title: s.tier == 0 ? "Coach complet" : s.tier == 1 ? "Réponses plus courtes" : "Coach allégé", subtitle: s.usage, chevron: false) }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Tout est calculé sur ton iPhone", systemImage: "lock.fill").font(.subheadline.weight(.semibold))
                        Text("Aucune donnée n'est envoyée à une intelligence artificielle.").font(.footnote).foregroundStyle(.secondary)
                    }.fixedSize(horizontal: false, vertical: true).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
                }
                if store.data?.user.admin == true { CoachAdminSection() }
                Button(role: .destructive) { clear = true } label: { Text("Effacer ses souvenirs et ses analyses").foregroundStyle(.red).padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).v3Card(22) }.buttonStyle(V3PressStyle())
            } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
        }
        .task(id: nut.rev) { if let v = await nut.get(CoachMe.self, "coachme") { show(v) }; await ai.load(true) }
        .sheet(isPresented: $consent) { V3CoachConsent() }
        .alert(edit == "obj" ? "Ton objectif" : edit == "pref" ? "Ce que tu préfères" : "Ton point sensible", isPresented: Binding(get: { edit != nil }, set: { if !$0 { edit = nil } })) {
            TextField(edit == "obj" ? "Prendre du muscle" : edit == "pref" ? "Des séances de moins d'une heure" : "Épaule droite", text: $text)
            Button("Annuler", role: .cancel) {}
            Button("Enregistrer") { if let e = edit { set([e: text]) } }
        } message: { Text(edit == "obj" ? "En une phrase, avec tes mots." : edit == "pref" ? "Ton coach en tient compte dans la discussion." : "Il te le rappelle avant la séance. En cas de douleur, vois un médecin ou un kiné.") }
        .confirmationDialog("Effacer ses souvenirs et ses analyses ?", isPresented: $clear, titleVisibility: .visible) {
            Button("Effacer", role: .destructive) { Task { _ = await nut.get(CoachLog.self, "coachiaclear"); run("coachclear", [:]) } }
            Button("Annuler", role: .cancel) {}
        } message: { Text("La discussion, les textes de l'IA, ton point sensible, tes préférences et les charges appliquées seront effacés. Tes séances et ton objectif restent.") }
    }
    func icon(_ s: String) -> some View { Image(systemName: s).font(.system(size: 19, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 30) }
    func info(_ i: String, _ t: String, _ s: String, _ go: @escaping () -> Void) -> some View { Button(action: go) { V3Row(leading: icon(i), title: t, subtitle: s) }.buttonStyle(V3PressStyle()) }
    func toggle(_ t: String, _ s: String, _ k: String, _ v: Bool) -> some View {
        Toggle(isOn: Binding(get: { v }, set: { set([k: $0]) })) {
            VStack(alignment: .leading, spacing: 1) { Text(t).font(.callout); Text(s).font(.footnote).foregroundStyle(.secondary) }
        }.tint(V3C.accent).padding(.horizontal, 18).padding(.vertical, 9)
    }
    func show(_ v: CoachMe) { d = v; tone = tones.firstIndex(of: v.tone) ?? 0 }
    func set(_ a: [String: Any]) { run("coachset", a) }
    func run(_ fn: String, _ a: [String: Any]) { Task { if let v = await nut.get(CoachMe.self, fn, a) { show(v); nut.rev += 1 } } }
}
