import SwiftUI
import PhotosUI
import Charts

// MARK: - « Pour toi » : ce que l'app a remarqué, sur l'accueil

struct ForYou: Decodable {
    struct Item: Decodable, Identifiable { let e, t, s, go: String; var id: String { t } }
    let name, hello: String; let list: [Item]
}

struct V3ForYouSection: View {
    let push: (V3Route) -> Void
    let goTab: (String) -> Void
    /// Change quand les données de l'accueil changent, pour relire les conseils.
    let stamp: String
    @ObservedObject private var nut = Nut.shared
    @State private var d: ForYou?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let d, !d.list.isEmpty {
                V3Header(d.name.isEmpty ? "Pour toi" : "Pour toi, \(d.name)")
                V3Group {
                    ForEach(Array(d.list.enumerated()), id: \.element.id) { i, x in
                        if i > 0 { V3Divider(inset: 66) }
                        Button { Haptic.hit(.light); open(x.go) } label: { row(x) }.buttonStyle(V3PressStyle())
                    }
                }
            }
        }
        .task(id: "\(stamp)-\(nut.rev)") { if let v = await nut.get(ForYou.self, "foryou") { withAnimation(.easeOut(duration: 0.25)) { d = v } } }
    }
    func row(_ x: ForYou.Item) -> some View {
        HStack(spacing: 12) {
            NEmoji(e: x.e, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(x.t).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink)
                if !x.s.isEmpty { Text(x.s).font(.footnote).foregroundStyle(.secondary) }
            }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }.padding(.horizontal, 14).padding(.vertical, 10).contentShape(Rectangle())
    }
    func open(_ go: String) {
        switch go {
        case "perf": push(.perf)
        case "calendar": push(.calendar)
        case "recipes": push(.recipes)
        case "bilan": push(.nutReview)
        case "prefs": push(.nutPrefs)
        case "salle": push(.salle)
        default: goTab(go)
        }
    }
}

// MARK: - Mes goûts

struct NutPrefs: Decodable { let diet, no: [String]; let time: Int; let cheap, set: Bool; let names: [String]; let left, total: Int }

struct V3NutPrefsPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var d: NutPrefs?
    @State private var q = ""
    static let diets: [(String, String, String)] = [("vege", "🥦", "Végétarien"), ("porc", "🐷", "Sans porc"), ("poisson", "🐟", "Sans poisson"), ("oeuf", "🥚", "Sans œuf"), ("lait", "🥛", "Sans lait"), ("gluten", "🌾", "Sans gluten"), ("coque", "🥜", "Sans fruits à coque")]
    static let times: [(String, String)] = [("0", "Peu importe"), ("10", "10 min"), ("15", "15 min"), ("20", "20 min"), ("30", "30 min")]
    func set(_ a: [String: Any]) {
        Haptic.select()
        Task { if let v = await nut.get(NutPrefs.self, "setprefs", a) { withAnimation(V3Motion.touch) { d = v }; nut.rev += 1 } }
    }
    func flip(_ L: [String], _ x: String) -> [String] { L.contains(x) ? L.filter { $0 != x } : L + [x] }
    var body: some View {
        V3Page(title: "Mes goûts") {
            if let d { content(d) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
        }.task { d = await nut.get(NutPrefs.self, "prefs") }
    }
    @ViewBuilder func content(_ d: NutPrefs) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(d.left)").font(.system(size: 44, weight: .heavy, design: .rounded)).foregroundStyle(V3C.accentSoft).contentTransition(.numericText())
            Text(d.left == d.total ? "recettes pour toi" : "recettes te correspondent, sur \(d.total)").foregroundStyle(.secondary)
        }
        if d.left < 12 { Text("Ça fait peu de choix. Enlève un filtre si tu peux.").font(.footnote).foregroundStyle(.secondary) }
        // Sans ce bouton, quelqu'un qui n'a rien à cocher reverrait toujours la question sur l'accueil.
        if !d.set { Button { set([:]) } label: { Label("Je mange de tout", systemImage: "checkmark") }.buttonStyle(V3PrimaryStyle(height: 50)) }
        V3Header("Ce que je ne mange pas")
        V3Flow(spacing: 8) { ForEach(Self.diets, id: \.0) { x in chip("\(x.1) \(x.2)", d.diet.contains(x.0)) { set(["diet": flip(d.diet, x.0)]) } } }
        if d.diet.contains(where: { ["gluten", "lait", "coque", "oeuf"].contains($0) }) {
            Text("En cas d'allergie, lis toujours les étiquettes : l'app écarte des ingrédients, elle ne connaît pas les traces.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
        V3Header("Temps en cuisine, au plus")
        V3Pills(options: Self.times, selected: String(d.time)) { set(["time": Int($0) ?? 0]) }
        V3Group {
            Toggle(isOn: Binding(get: { d.cheap }, set: { set(["cheap": $0]) })) { VStack(alignment: .leading, spacing: 1) { Text("Petit budget").font(.callout.weight(.semibold)); Text("Les recettes pas chères passent devant").font(.footnote).foregroundStyle(.secondary) } }.tint(V3C.accent).padding(.horizontal, 16).padding(.vertical, 10)
        }
        V3Header("Les ingrédients que je n'aime pas")
        HStack { Image(systemName: "magnifyingglass").foregroundStyle(.secondary); TextField("Champignons, thon…", text: $q) }.padding(.horizontal, 16).frame(height: 48).v3Card(24)
        let list = d.names.filter { q.isEmpty || $0.localizedStandardContains(q) }
        V3Flow(spacing: 8) { ForEach(list, id: \.self) { x in chip(x, d.no.contains(x)) { set(["no": flip(d.no, x)]) } } }
        Text("Ces choix restent dans ton compte et ne sont visibles que par toi.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
    }
    func chip(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Text(t).font(.subheadline.weight(.semibold)).strikethrough(on && !t.contains("Végé")).padding(.horizontal, 14).frame(height: 36)
                .foregroundStyle(on ? Color.white : V3C.ink).background(Capsule().fill(on ? V3C.accent : V3C.fill))
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Image d'un plat : ta photo si tu en as une, sinon celle de l'app

@MainActor final class DishPhotos: ObservableObject {
    static let shared = DishPhotos()
    @Published private(set) var mine: [Int: UIImage] = [:]
    private var checked: Set<Int> = []
    private var user = ""
    private let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var dir: URL { docs.appendingPathComponent(user.isEmpty ? "plats" : "plats-\(user)", isDirectory: true) }
    /// Un dossier par compte.
    func use(_ u: String) {
        guard !u.isEmpty, u != user else { return }
        user = u; AccountSwitch.adopt(docs.appendingPathComponent("plats", isDirectory: true), dir)
        mine = [:]; checked = []
    }
    func erase() { try? FileManager.default.removeItem(at: dir); mine = [:]; checked = [] }
    private func url(_ i: Int) -> URL { dir.appendingPathComponent("plat-\(i).jpg") }
    func load(_ i: Int) {
        guard checked.insert(i).inserted, let d = try? Data(contentsOf: url(i)), let im = UIImage(data: d) else { return }
        mine[i] = im
    }
    func save(_ i: Int, _ img: UIImage) {
        let k = min(1, 1200 / max(img.size.width, img.size.height)), size = CGSize(width: img.size.width * k, height: img.size.height * k)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: f).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? small.jpegData(compressionQuality: 0.82)?.write(to: url(i)); mine[i] = small
    }
    func remove(_ i: Int) { try? FileManager.default.removeItem(at: url(i)); mine[i] = nil }
}

struct NDish: View {
    let i: Int
    var height: CGFloat = 150
    @ObservedObject private var store = DishPhotos.shared
    var body: some View {
        Color.clear.frame(height: height).frame(maxWidth: .infinity)
            .overlay { if let m = store.mine[i] { Image(uiImage: m).resizable().scaledToFill() } else { Image("plat-\(i)").resizable().scaledToFill() } }
            .clipped().contentShape(Rectangle()).onAppear { store.load(i) }.accessibilityHidden(true)
    }
}

/// Mettre sa propre photo sur une recette.
struct NDishPhotoButton: View {
    let i: Int
    @ObservedObject private var store = DishPhotos.shared
    @State private var item: PhotosPickerItem?
    var body: some View {
        HStack(spacing: 8) {
            if store.mine[i] != nil { Button { withAnimation { store.remove(i) } } label: { icon("trash") }.accessibilityLabel("Retirer ma photo") }
            PhotosPicker(selection: $item, matching: .images) { icon("camera") }.accessibilityLabel("Mettre ma photo de ce plat")
        }
        .buttonStyle(.plain)
        .onChange(of: item) { _, v in
            guard let v else { return }
            Task { if let d = try? await v.loadTransferable(type: Data.self), let im = UIImage(data: d) { withAnimation { store.save(i, im) } }; item = nil }
        }
    }
    func icon(_ s: String) -> some View { Image(systemName: s).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 38, height: 38).background(.black.opacity(0.5), in: Circle()) }
}

// MARK: - Analyses des derniers jours

struct NutStats: Decodable {
    struct Day: Decodable, Identifiable { let t, kcal, p, tk, tp: Double; let ok, tr: Bool; var id: Double { t } }
    struct M: Decodable { let kcal, p, g, l: Double }
    struct S: Decodable { let n: Int; let kcal, g: Double }
    struct W: Decodable, Identifiable { let d: String; let kcal: Double; var id: String { d } }
    struct Part: Decodable, Identifiable { let k, n: String; let pct, kcal: Double; var id: String { k } }
    struct Top: Decodable, Identifiable { let n, e: String; let p: Double; let c: Int; let pct: Double; var id: String { n } }
    struct Say: Decodable, Identifiable { let e, t, s: String; var id: String { t } }
    let n, logged, hit, near: Int; let days: [Day]; let avg, aim: M; let on, off: S; let wd: [W]; let parts: [Part]; let tops: [Top]; let say: [Say]; let hide: Bool
}

struct NutStatsSection: View {
    @ObservedObject private var nut = Nut.shared
    @State private var n = 1
    @State private var d: NutStats?
    static let spans = [7, 30, 90]
    static let partC: [Color] = [Color(red: 1, green: 0.6, blue: 0.25), Color(red: 0.25, green: 0.5, blue: 1), Color(red: 0.2, green: 0.75, blue: 0.5), Color(red: 0.6, green: 0.4, blue: 0.95)]
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Tes analyses").font(.title2.weight(.bold)).padding(.top, 8)
            V3Segment(options: ["7 jours", "30 jours", "90 jours"], selected: $n)
            if let d {
                if d.logged == 0 { Text("Note tes repas quelques jours : tes graphiques se rempliront ici.").font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(24).v3Card() }
                else { charts(d) }
            } else { ProgressView().frame(maxWidth: .infinity, minHeight: 160) }
        }
        .task(id: "\(n)-\(nut.rev)") { d = await nut.get(NutStats.self, "stats", ["n": Self.spans[n]]) }
    }
    @ViewBuilder func charts(_ d: NutStats) -> some View {
        if !d.say.isEmpty {
            V3Group { ForEach(Array(d.say.enumerated()), id: \.element.id) { i, x in
                if i > 0 { V3Divider(inset: 66) }
                HStack(spacing: 12) {
                    NEmoji(e: x.e, size: 40)
                    VStack(alignment: .leading, spacing: 2) { Text(x.t).font(.callout.weight(.semibold)); if !x.s.isEmpty { Text(x.s).font(.footnote).foregroundStyle(.secondary) } }.fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }.padding(.horizontal, 14).padding(.vertical, 10)
            } }
        }
        history(d)
        rings(d)
        if !nut.hide { meals(d); if d.logged >= 7 { week(d) } }
        if d.on.n > 0 && d.off.n > 0 { training(d) }
        if !d.tops.isEmpty { tops(d) }
    }
    func box<C: View>(_ t: String, _ s: String = "", @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline); if !s.isEmpty { Text(s).font(.footnote).foregroundStyle(.secondary) } }
            c()
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    func history(_ d: NutStats) -> some View {
        let day = { (t: Double) in Date(timeIntervalSince1970: t / 1000) }
        let v = { (x: NutStats.Day) in nut.hide ? x.p : x.kcal }, aim = nut.hide ? d.aim.p : d.aim.kcal
        return box(nut.hide ? "Protéines par jour" : "Calories par jour", "\(nut.hide ? d.hit : d.near) jour\((nut.hide ? d.hit : d.near) > 1 ? "s" : "") sur \(d.logged) dans tes repères") {
            Chart {
                ForEach(d.days) { x in BarMark(x: .value("Jour", day(x.t), unit: .day), y: .value("Valeur", v(x))).foregroundStyle(x.tr ? V3C.accent : V3C.accent.opacity(0.4)).cornerRadius(3) }
                RuleMark(y: .value("Repère", aim)).foregroundStyle(V3C.ink.opacity(0.55)).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
            }.frame(height: 160)
            HStack(spacing: 14) { Label("Jour de séance", systemImage: "circle.fill").foregroundStyle(V3C.accentSoft); Label("Repos", systemImage: "circle.fill").foregroundStyle(V3C.accentSoft.opacity(0.5)); Text("┄ Repère").foregroundStyle(.secondary) }.font(.caption.weight(.semibold))
        }
    }
    func rings(_ d: NutStats) -> some View {
        box("Ta moyenne", "Comparée à tes repères") {
            HStack {
                ring("Protéines", d.avg.p, d.aim.p, NutC.p); Spacer(); ring("Glucides", d.avg.g, d.aim.g, NutC.g); Spacer(); ring("Lipides", d.avg.l, d.aim.l, NutC.l)
            }
        }
    }
    func ring(_ t: String, _ v: Double, _ m: Double, _ c: Color) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(V3C.track, lineWidth: 9)
                Circle().trim(from: 0, to: CGFloat(min(1, v / max(m, 1)))).stroke(c, style: StrokeStyle(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90))
                VStack(spacing: 0) { Text(Fmt.num(v, 0)).v3Rounded(20, .bold); Text("/ \(Fmt.num(m, 0)) g").font(.caption2).foregroundStyle(.secondary) }
            }.frame(width: 84, height: 84)
            Text(t).font(.footnote.weight(.semibold))
        }.accessibilityElement(children: .ignore).accessibilityLabel("\(t) : \(Fmt.num(v, 0)) grammes en moyenne, repère \(Fmt.num(m, 0))")
    }
    func meals(_ d: NutStats) -> some View {
        box("Quand tu manges") {
            HStack(spacing: 18) {
                Chart(Array(d.parts.enumerated()), id: \.offset) { i, x in SectorMark(angle: .value(x.n, x.kcal), innerRadius: .ratio(0.66), angularInset: 1.5).foregroundStyle(Self.partC[i % 4]) }
                    .frame(width: 128, height: 128).overlay { VStack(spacing: 0) { Text(Fmt.num(d.avg.kcal, 0)).v3Rounded(19, .bold); Text("kcal / jour").font(.caption2).foregroundStyle(.secondary) } }
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(d.parts.enumerated()), id: \.offset) { i, x in
                        HStack(spacing: 8) { Circle().fill(Self.partC[i % 4]).frame(width: 9, height: 9); Text(x.n).font(.subheadline).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 2); Text("\(Fmt.num(x.pct, 0)) %").v3Rounded(14) }
                    }
                }
            }
        }
    }
    func week(_ d: NutStats) -> some View {
        box("Tes jours de la semaine", "Moyenne de chaque jour") {
            Chart {
                ForEach(d.wd) { x in BarMark(x: .value("Jour", x.d), y: .value("kcal", x.kcal), width: .ratio(0.6)).foregroundStyle(["sam.", "dim."].contains(x.d) ? NutC.g : NutC.l).cornerRadius(5) }
                RuleMark(y: .value("Repère", d.aim.kcal)).foregroundStyle(V3C.ink.opacity(0.55)).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
            }.frame(height: 130)
        }
    }
    func training(_ d: NutStats) -> some View {
        box("Séance ou repos") {
            HStack(spacing: 10) { side("🏋️", "Jours de séance", d.on); side("😴", "Jours de repos", d.off) }
        }
    }
    func side(_ e: String, _ t: String, _ s: NutStats.S) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(e) \(t)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            Text(nut.hide ? "\(Fmt.num(s.g, 0)) g" : Fmt.num(s.kcal, 0)).v3Rounded(24, .bold)
            Text(nut.hide ? "de glucides" : "kcal · \(Fmt.num(s.g, 0)) g de glucides").font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(V3C.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
    func tops(_ d: NutStats) -> some View {
        box("D'où viennent tes protéines") {
            let m = d.tops.map(\.pct).max() ?? 1
            ForEach(d.tops) { x in
                HStack(spacing: 10) {
                    Text(x.e).font(.title2).frame(width: 30)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack { Text(x.n).font(.subheadline.weight(.semibold)).lineLimit(1); Spacer(); Text("\(Fmt.num(x.pct, 0)) %").v3Rounded(14) }
                        NBar(v: x.pct, max: m, color: NutC.p)
                    }
                }
            }
        }
    }
}
