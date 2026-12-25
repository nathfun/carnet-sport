import SwiftUI

// MARK: - Nutrition : passerelle vers le moteur (nutri2.js) et modèles

struct NutScore: Decodable, Hashable { let obj, q: Int }

struct NutFood: Decodable, Identifiable, Hashable {
    let id, n, e, pl, src, brand, code, ns, img: String
    let pg, kcal, p, g, l, su, ags, fi, sel, poly: Double
    let mine: Bool
    let nova: Int
    let adds: [String]
    let score: NutScore
    /// Quantité prise d'habitude, en grammes.
    var g0: Double?
    var usual: Double { g0 ?? pg }
}
struct NutItem: Decodable, Hashable { let id, n: String; let g: Double; var dict: [String: Any] { ["id": id, "g": g] } }
struct NutRow: Decodable, Hashable { let i: Int; let at: Double; let id, n, e: String; let w, kcal, p: Double }
struct NutMeal: Decodable, Identifiable { let k, n, e: String; let kcal, p: Double; let rows: [NutRow]; var id: String { k } }
struct NutTrain: Decodable { let n: String; let at: Double; let done: Bool; let sets, min: Int }
struct NutDay: Decodable {
    let t: Double; let today, hide: Bool
    let kcal, p, g, l, tk, tp, tg, tl, more: Double
    let water: Int; let next: String; let set: Bool; let train: NutTrain?; let meals: [NutMeal]
}
struct NutLast: Decodable { let t: Double; let days: Int; let kcal: Double; let items: [NutItem] }
struct NutSaved: Decodable, Identifiable { let id, n: String; let kcal, p: Double; let items: [NutItem] }
struct NutUsual: Decodable { let list: [NutFood]; let last: NutLast?; let saved: [NutSaved]; let mine: [NutFood] }
struct NutList: Decodable { let list: [NutFood] }
struct NutOne: Decodable { let food: NutFood?; var err: String? }
struct NutOK: Decodable { var ok: Bool? }

@MainActor final class Nut: ObservableObject {
    static let shared = Nut()
    /// Augmente à chaque changement : les pages ouvertes se rechargent.
    @Published var rev = 0
    @Published var hide = false
    private var waiting: [String: CheckedContinuation<Data, Error>] = [:]
    struct Err: LocalizedError { let msg: String; var errorDescription: String? { msg } }

    func call<T: Decodable>(_ type: T.Type, _ fn: String, _ a: [String: Any] = [:], wait: Double = 10) async throws -> T {
        let rid = UUID().uuidString
        let data: Data = try await withCheckedThrowingContinuation { (c: CheckedContinuation<Data, Error>) in
            waiting[rid] = c
            PhoneUI.shared.command("nut", "", extra: ["rid": rid, "fn": fn, "a": a])
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                if let w = self.waiting.removeValue(forKey: rid) { w.resume(throwing: Err(msg: "L'app n'a pas répondu. Réessaie.")) }
            }
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
    func get<T: Decodable>(_ type: T.Type, _ fn: String, _ a: [String: Any] = [:]) async -> T? { try? await call(type, fn, a) }
    /// Action qui modifie les données.
    @discardableResult func act(_ fn: String, _ a: [String: Any] = [:]) async -> Bool {
        let r = try? await call(NutOK.self, fn, a); rev += 1; return r != nil && r?.ok != false
    }
    func receive(_ body: [String: Any]) {
        guard let rid = body["rid"] as? String, let c = waiting.removeValue(forKey: rid) else { return }
        if body["ok"] as? Bool == true, let raw = body["data"], !(raw is NSNull), let d = try? JSONSerialization.data(withJSONObject: raw, options: [.fragmentsAllowed]) { c.resume(returning: d) }
        else { c.resume(throwing: Err(msg: body["err"] as? String ?? "Erreur")) }
    }
    func add(_ items: [[String: Any]], meal: String, t: Double) async {
        await act("add", ["t": t, "meal": meal, "items": items])
        Haptic.note(.success)
    }
    /// « 200 g · 260 kcal · 12 g de protéines », sans les calories si la personne les a masquées.
    func line(_ first: String, _ kcal: Double, _ p: Double) -> String {
        var a = first.isEmpty ? [] : [first]
        if !hide { a.append("\(Fmt.num(kcal, 0)) kcal") }
        a.append("\(Fmt.num(p, 0)) g de protéines")
        return a.joined(separator: " · ")
    }
}

enum NutC {
    static let p = Color(red: 1, green: 0.5, blue: 0.32), g = Color(red: 0.95, green: 0.74, blue: 0.32), l = Color(red: 0.36, green: 0.68, blue: 1)
    static let good = Color(red: 0.25, green: 0.78, blue: 0.47), mid = Color(red: 1, green: 0.68, blue: 0.2), low = Color(red: 1, green: 0.42, blue: 0.38)
    static let meals: [(String, String)] = [("matin", "Petit-déj."), ("midi", "Déjeuner"), ("collation", "Collation"), ("soir", "Dîner")]
    static func mealNow() -> String { let h = Calendar.current.component(.hour, from: Date()); return h < 11 ? "matin" : h < 15 ? "midi" : h < 19 ? "collation" : "soir" }
    static func score(_ v: Int) -> Color { v >= 60 ? good : v >= 35 ? mid : low }
    static func word(_ v: Int) -> String { v >= 75 ? "Excellent" : v >= 55 ? "Bon" : v >= 35 ? "Moyen" : "À petite dose" }
    static func date(_ ms: Double, _ f: String) -> String { let d = DateFormatter(); d.locale = Locale(identifier: "fr_FR"); d.dateFormat = f; return d.string(from: Date(timeIntervalSince1970: ms / 1000)) }
    static var now: Double { Date().timeIntervalSince1970 * 1000 }
}

struct NEmoji: View {
    let e: String
    var size: CGFloat = 44
    var body: some View {
        V3Glyph(e, size: size * 0.46).frame(width: size, height: size)
            .background(V3C.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
    }
}

struct NMacroText: View {
    let p: Double, g: Double, l: Double
    var body: some View {
        HStack(spacing: 8) {
            Text("P \(Fmt.num(p, 0)) g").foregroundStyle(NutC.p)
            Text("G \(Fmt.num(g, 0)) g").foregroundStyle(NutC.g)
            Text("L \(Fmt.num(l, 0)) g").foregroundStyle(NutC.l)
        }.font(.system(size: 14, weight: .semibold, design: .rounded))
    }
}

struct NBar: View {
    let v: Double, max: Double, color: Color
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(V3C.track)
                Capsule().fill(color).frame(width: geo.size.width * CGFloat(min(1, Swift.max(0, v / Swift.max(max, 1)))))
            }
        }.frame(height: 8)
    }
}

// MARK: - Ma journée

struct V3NutritionPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var d: NutDay?
    @State private var t: Double = NutC.now
    @State private var add: AddTo?
    @State private var scan = false
    @State private var edit: NutRow?
    @State private var saving: NutMeal?
    @State private var saveName = ""
    @ScaledMetric(relativeTo: .largeTitle) private var big: CGFloat = 64
    struct AddTo: Identifiable { let meal: String; let t: Double; var id: String { meal } }

    var body: some View {
        V3DetailStage(title: "Nutrition") {
            days
            if let d { gauge(d).padding(.top, 14); macros(d).padding(.top, 6) }
            else { ProgressView().frame(maxWidth: .infinity, minHeight: 300) }
        } panel: {
            if let d {
                if !d.set { start }
                if let tr = d.train { training(tr, d.more) }
                V3FuelLink().v3Card(22)
                meals(d)
                water(d)
                more
            }
        }
        .v3BottomBar(bar)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { NavigationLink(value: V3Route.nutGoal) { Image(systemName: "slider.horizontal.3") }.accessibilityLabel("Objectif") } }
        .task(id: "\(Int(t))-\(nut.rev)") { if let v = await nut.get(NutDay.self, "day", ["t": t]) { nut.hide = v.hide; withAnimation(V3Motion.pass) { d = v } } }
        .sheet(item: $add) { a in NAddSheet(meal: a.meal, t: a.t) }
        .sheet(isPresented: $scan) { NScanSheet(meal: d?.today == true ? NutC.mealNow() : "midi", t: t) }
        .sheet(item: Binding<EditBox?>(get: { edit.map { EditBox(row: $0) } }, set: { edit = $0?.row })) { b in NEditSheet(row: b.row, t: t) }
        .alert("Enregistrer ce repas", isPresented: Binding(get: { saving != nil }, set: { if !$0 { saving = nil } })) {
            TextField("Mon déjeuner du lundi", text: $saveName)
            Button("Enregistrer") { if let m = saving { let n = saveName; Task { await nut.act("savemeal", ["n": n, "items": m.rows.map { ["id": $0.id, "g": $0.w] as [String: Any] }]) } } }
            Button("Annuler", role: .cancel) {}
        } message: { Text("Tu le retrouveras dans « Mes repas » pour l'ajouter en un geste.") }
    }
    struct EditBox: Identifiable { let row: NutRow; var id: String { "\(row.i)-\(row.at)" } }

    var days: some View {
        let today = d?.today == true
        return HStack {
            V3RoundButton(symbol: "chevron.left", tint: V3C.ink) { move(-1) }.accessibilityLabel("Jour précédent")
            Spacer()
            Button { if !today { t = NutC.now; Haptic.select() } } label: {
                VStack(spacing: 0) {
                    Text(today ? "Aujourd'hui" : NutC.date(t, "EEEE d MMMM").capitalized).font(.headline)
                    if !today, d != nil { Text("Revenir à aujourd'hui").font(.caption).foregroundStyle(V3C.ink.opacity(0.75)) }
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).allowsHitTesting(!today)
            Spacer()
            V3RoundButton(symbol: "chevron.right", tint: V3C.ink) { move(1) }.accessibilityLabel("Jour suivant").disabled(today).opacity(today ? 0.3 : 1)
        }.foregroundStyle(V3C.ink)
    }
    func move(_ n: Int) {
        let x = Calendar.current.date(byAdding: .day, value: n, to: Date(timeIntervalSince1970: t / 1000)) ?? Date()
        t = min(NutC.now, x.timeIntervalSince1970 * 1000); Haptic.select()
    }
    var start: some View {
        NavigationLink(value: V3Route.nutGoal) {
            HStack(spacing: 12) {
                Image(systemName: "target").font(.system(size: 22, weight: .semibold)).foregroundStyle(V3C.accentSoft).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Choisis ton objectif").font(.headline).foregroundStyle(V3C.ink)
                    Text("Prise de muscle, stable ou sèche : tes repères en dépendent.").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }.padding(16).v3Card()
        }.buttonStyle(V3PressStyle())
    }

    /// Ce que la séance du jour change dans l'assiette.
    func training(_ tr: NutTrain, _ more: Double) -> some View {
        NavigationLink(value: V3Route.nutTrain) {
            HStack(spacing: 12) {
                V3Badge("🏋️", size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) { Text("Autour de ta séance").font(.callout.weight(.semibold)); V3ProStar(size: 13) }
                    Text(trainText(tr, more)).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }.foregroundStyle(V3C.ink).padding(14).v3Card(22)
        }.buttonStyle(V3PressStyle())
    }
    func trainText(_ tr: NutTrain, _ more: Double) -> String {
        var s = tr.n
        if tr.done { s += " : séance faite" } else if tr.at > 0 { s += " à " + NutC.date(tr.at, "H 'h' mm").replacingOccurrences(of: " 00", with: "") }
        return more > 0 ? s + ", \(Fmt.num(more, 0)) g de glucides en plus aujourd'hui" : s
    }
    /// Le compteur de la journée : ce qu'il reste, en très grand, dans un arc qui se remplit.
    func gauge(_ d: NutDay) -> some View {
        let v = nut.hide ? d.p : d.kcal, m = max(nut.hide ? d.tp : d.tk, 1), left = m - v
        let unit = nut.hide ? "g" : "kcal"
        return ZStack {
            Circle().trim(from: 0, to: 0.75).stroke(V3C.ink.opacity(0.16), style: StrokeStyle(lineWidth: 18, lineCap: .round)).rotationEffect(.degrees(135))
            Circle().trim(from: 0, to: 0.75 * CGFloat(min(1, max(0, v / m)))).stroke(V3C.ink, style: StrokeStyle(lineWidth: 18, lineCap: .round)).rotationEffect(.degrees(135))
                .opacity(v > 0 ? 1 : 0).animation(V3Motion.pass, value: v)
            VStack(spacing: 0) {
                Text(Fmt.num(abs(left), 0)).font(.system(size: big, weight: .heavy)).monospacedDigit().tracking(-1.5).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.5)
                Text(nut.hide ? (left >= 0 ? "g de protéines à manger" : "g de protéines en plus") : (left >= 0 ? "kcal restantes" : "kcal en plus")).font(.headline)
                Text("\(Fmt.num(v, 0)) sur \(Fmt.num(m, 0)) \(unit)").font(.subheadline).monospacedDigit().foregroundStyle(V3C.ink.opacity(0.75)).padding(.top, 2)
            }.padding(.horizontal, 34)
        }
        .frame(width: 248, height: 248).padding(9).frame(maxWidth: .infinity)
        // L'arc est ouvert en bas : les macros remontent dans ce vide.
        .padding(.bottom, -28).accessibilityElement(children: .combine)
    }
    func macros(_ d: NutDay) -> some View {
        HStack(alignment: .top, spacing: 18) {
            macro("Protéines", d.p, d.tp); macro("Glucides", d.g, d.tg); macro("Lipides", d.l, d.tl)
        }
    }
    func macro(_ n: String, _ v: Double, _ m: Double) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(n).font(.footnote.weight(.medium)).foregroundStyle(V3C.ink.opacity(0.75))
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(Fmt.num(v, 0)).v3Rounded(22, .bold).contentTransition(.numericText())
                Text("/ \(Fmt.num(m, 0)) g").font(.footnote).foregroundStyle(V3C.ink.opacity(0.75))
            }.lineLimit(1).minimumScaleFactor(0.6)
            NBar(v: v, max: m, color: V3C.ink)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore).accessibilityLabel("\(n) : \(Fmt.num(v, 0)) grammes sur \(Fmt.num(m, 0))")
    }

    /// Ajouter un repas reste sous le pouce, où qu'on soit dans la page.
    @ViewBuilder var bar: some View {
        if let d {
            let k = d.today ? d.next : "midi"
            V3GlassGroup { HStack(spacing: 10) {
                V3RoundButton(symbol: "barcode.viewfinder", size: 52, tint: V3C.ink) { Haptic.hit(.light); scan = true }.accessibilityLabel("Scanner un produit")
                Button { Haptic.hit(.light); add = AddTo(meal: k, t: t) } label: { Label("Ajouter \(Self.to[k] ?? "un repas")", systemImage: "plus").lineLimit(1).minimumScaleFactor(0.8) }
                    .buttonStyle(V3PrimaryStyle(height: 52))
            } }.padding(.horizontal, 16).padding(.vertical, 8)
        }
    }
    static let to = ["matin": "au petit-déjeuner", "midi": "au déjeuner", "collation": "à la collation", "soir": "au dîner"]
    var more: some View {
        V3Group {
            NavigationLink(value: V3Route.recipes) { V3Row(leading: V3Badge("🍳"), title: "Recettes", subtitle: AppMode.solo ? "Celles de l'app et les tiennes" : "Les tiennes et celles de la communauté") }.buttonStyle(V3PressStyle())
            V3Divider(inset: 62)
            NavigationLink(value: V3Route.nutReview) { V3Row(leading: V3Badge("📈"), title: "Bilan", subtitle: "Ta vraie dépense et tes graphiques", pro: true) }.buttonStyle(V3PressStyle())
        }
    }

    func meals(_ d: NutDay) -> some View {
        ForEach(d.meals) { m in
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(m.n).font(.title3.weight(.bold)).foregroundStyle(V3C.ink).accessibilityAddTraits(.isHeader)
                    Spacer()
                    if !m.rows.isEmpty {
                        Text(nut.hide ? "\(Fmt.num(m.p, 0)) g de protéines" : "\(Fmt.num(m.kcal, 0)) kcal").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                        Menu {
                            Button { saveName = ""; saving = m } label: { Label("Enregistrer ce repas", systemImage: "bookmark") }
                        } label: { Image(systemName: "ellipsis").font(.footnote.weight(.bold)).foregroundStyle(.secondary).frame(width: 44, height: 32).contentShape(Rectangle()) }.accessibilityLabel("Options du repas")
                    }
                }.padding(.horizontal, 4)
                V3Group {
                    ForEach(m.rows, id: \.self) { r in
                        Button { edit = r } label: {
                            HStack(spacing: 12) {
                                NEmoji(e: r.e, size: 40)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(r.n).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(1)
                                    Text(nut.line("\(Fmt.num(r.w, 0)) g", r.kcal, r.p)).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }.padding(.horizontal, 14).frame(minHeight: 58).contentShape(Rectangle())
                        }.buttonStyle(V3PressStyle())
                        V3Divider(inset: 66)
                    }
                    Button { add = AddTo(meal: m.k, t: t) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus").font(.system(size: 17, weight: .bold)).foregroundStyle(V3C.accentSoft).frame(width: 40, height: 40)
                                .background(V3C.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                            Text(m.rows.isEmpty ? "Ajouter" : "Ajouter autre chose").font(.callout.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                            Spacer()
                        }.padding(.horizontal, 14).frame(minHeight: 58).contentShape(Rectangle())
                    }.buttonStyle(V3PressStyle())
                }
            }
        }
    }
    /// Une goutte par verre de 25 cl.
    func water(_ d: NutDay) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Eau").font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(Fmt.num(Double(d.water) * 0.25, 2)) L").v3Rounded(22, .bold).contentTransition(.numericText())
            }
            HStack(spacing: 6) {
                ForEach(0..<max(8, min(d.water, 12)), id: \.self) { i in
                    Image(systemName: i < d.water ? "drop.fill" : "drop").font(.system(size: 18, weight: .medium)).foregroundStyle(i < d.water ? AnyShapeStyle(Color.cyan) : AnyShapeStyle(V3C.ink.opacity(0.22))).frame(maxWidth: .infinity)
                }
            }.animation(V3Motion.touch, value: d.water).accessibilityHidden(true)
            HStack(spacing: 10) {
                Button { Haptic.hit(.light); Task { await nut.act("water", ["t": t, "d": -1]) } } label: { Image(systemName: "minus").font(.headline).frame(width: 56, height: 44).background(V3C.fill, in: Capsule()) }
                    .buttonStyle(V3PressStyle()).disabled(d.water == 0).opacity(d.water == 0 ? 0.4 : 1).accessibilityLabel("Retirer un verre")
                Button { Haptic.hit(.light); Task { await nut.act("water", ["t": t, "d": 1]) } } label: { Label("Un verre (25 cl)", systemImage: "plus").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 44).background(V3C.fill, in: Capsule()) }
                    .buttonStyle(V3PressStyle())
            }
        }.foregroundStyle(V3C.ink).padding(18).v3Card()
    }
}

// MARK: - Quantité

struct NQty: View {
    let portion: Double
    let label: String
    @Binding var g: Double
    @FocusState private var focus: Bool
    private var step: Double { portion <= 15 ? 1 : portion < 60 ? 5 : 10 }
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 18) {
                V3RoundButton(symbol: "minus", tint: V3C.ink) { g = max(1, g - step); tick() }.accessibilityLabel("Moins")
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    TextField("", value: $g, format: .number.precision(.fractionLength(0))).keyboardType(.numberPad).focused($focus)
                        .font(.system(size: 42, weight: .bold, design: .rounded)).multilineTextAlignment(.trailing).frame(width: 110)
                    Text("g").font(.title3).foregroundStyle(.secondary)
                }.frame(width: 150)
                V3RoundButton(symbol: "plus", tint: V3C.ink) { g = min(5000, g + step); tick() }.accessibilityLabel("Plus")
            }
            HStack(spacing: 8) {
                chip("½", portion / 2); chip(label, portion); chip("× 2", portion * 2)
                if portion != 100 { chip("100 g", 100) }
            }
        }
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("OK") { focus = false } } }
    }
    func tick() { Haptic.select(); focus = false }
    func chip(_ t: String, _ v: Double) -> some View {
        let on = abs(g - v) < 0.6
        return Button { g = v.rounded(); tick() } label: {
            Text(t).font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 14).frame(height: 34)
                .foregroundStyle(on ? Color.white : V3C.ink).background(Capsule().fill(on ? V3C.accent : V3C.fill))
        }.buttonStyle(.plain)
    }
}

/// Modifier la quantité d'un aliment noté, ou le retirer.
struct NEditSheet: View {
    let row: NutRow
    let t: Double
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var g: Double = 100
    @State private var food: NutFood?
    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) { NEmoji(e: row.e, size: 48); Text(row.n).font(.title3.weight(.bold)).lineLimit(2); Spacer() }
            NQty(portion: food?.pg ?? 100, label: food?.pl ?? "1 portion", g: $g)
            Text(nut.line("", row.kcal * g / max(row.w, 1), row.p * g / max(row.w, 1))).v3Rounded(15).foregroundStyle(.secondary)
            Button("Enregistrer") { Task { await nut.act("edit", ["t": t, "i": row.i, "at": row.at, "g": g]); dismiss() } }.buttonStyle(V3PrimaryStyle(height: 52)).disabled(g < 1)
            Button("Retirer du repas", role: .destructive) { Task { await nut.act("del", ["t": t, "i": row.i, "at": row.at]); dismiss() } }
        }
        .padding(20).padding(.top, 8).presentationDetents([.height(400)]).preferredColorScheme(V3C.scheme)
        .onAppear { g = row.w }
        .task { food = (await nut.get(NutOne.self, "food", ["id": row.id]))?.food }
    }
}

// MARK: - Ajouter

struct NAddSheet: View {
    @State var meal: String
    let t: Double
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var q = ""
    @State private var tab = 0
    @State private var u: NutUsual?
    @State private var found: [NutFood] = []
    @State private var brand: [NutScanned] = []
    @State private var searching = false
    @State private var brandMsg = ""
    @State private var picked: [String: Double] = [:]
    @State private var kc: [String: NutFood] = [:]
    @State private var detail: NutFood?
    @State private var product: NutScanned?
    @State private var scan = false
    @State private var form = false
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    V3Pills(options: NutC.meals, selected: meal) { meal = $0 }
                    if q.isEmpty { home } else { results }
                }.padding(.horizontal, 16).padding(.bottom, 120)
            }
            .scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately).background(V3Background())
            .searchable(text: $q, placement: .navigationBarDrawer(displayMode: .always), prompt: "Aliment, marque ou plat")
            .navigationTitle("Ajouter").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button { scan = true } label: { Image(systemName: "barcode.viewfinder") }.accessibilityLabel("Scanner") }
            }
            .safeAreaInset(edge: .bottom) { if !picked.isEmpty { bar } }
        }
        .preferredColorScheme(V3C.scheme)
        .task(id: "\(meal)-\(nut.rev)") { u = await nut.get(NutUsual.self, "usual", ["t": t, "meal": meal]) }
        .task(id: q) {
            brand = []; brandMsg = ""
            guard !q.isEmpty else { found = []; return }
            try? await Task.sleep(nanoseconds: 180_000_000); if Task.isCancelled { return }
            found = (await nut.get(NutList.self, "search", ["q": q]))?.list ?? []
        }
        .sheet(item: $detail) { f in NFoodSheet(food: f, g: picked[f.id] ?? f.usual) { g in picked[f.id] = g; kc[f.id] = f } }
        .sheet(item: $product) { p in NavigationStack { NProductView(item: p, meal: meal, t: t) { product = nil; dismiss() } } }
        .sheet(isPresented: $scan) { NScanSheet(meal: meal, t: t) }
        .sheet(isPresented: $form) { NFoodForm(start: q.isEmpty ? [:] : ["n": q]) { f in if let f { picked[f.id] = f.pg; kc[f.id] = f; q = "" } } }
    }

    @ViewBuilder var home: some View {
        V3Segment(options: ["Fréquents", "Mes repas", "Mes produits"], selected: $tab)
        if let u {
            if tab == 0 {
                if let l = u.last {
                    Button { addNow(l.items.map(\.dict)) } label: {
                        row("🔁", l.days == 1 ? "Comme hier" : "Comme \(NutC.date(l.t, "EEEE"))", (nut.hide ? "" : "\(Fmt.num(l.kcal, 0)) kcal · ") + l.items.map(\.n).joined(separator: ", "), on: false)
                    }.buttonStyle(V3PressStyle()).v3Card().disabled(busy)
                }
                V3Header("Tes habitudes à ce repas")
                foods(u.list)
                Text("Le + ajoute ta portion habituelle. Touche la ligne pour changer la quantité.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 16)
            } else if tab == 1 {
                if u.saved.isEmpty { empty("Aucun repas enregistré", "Dans ta journée, touche ⋯ à côté d'un repas puis « Enregistrer ce repas ».") }
                else { V3Group { ForEach(u.saved) { m in
                    Button { addNow(m.items.map(\.dict)) } label: { row("🍱", m.n, nut.line("", m.kcal, m.p), on: false) }.buttonStyle(V3PressStyle()).disabled(busy)
                        .contextMenu { Button("Supprimer", role: .destructive) { Task { await nut.act("delmeal", ["id": m.id]) } } }
                    V3Divider(inset: 66)
                } } }
            } else {
                if u.mine.isEmpty { empty("Ta base est vide", "Scanne un produit ou crée un aliment : il s'enregistre ici et sert dans tes repas et ta recherche, même sans réseau.") } else { foods(u.mine) }
                Button { form = true } label: { Label("Créer un aliment", systemImage: "plus") }.buttonStyle(V3PrimaryStyle(height: 50))
            }
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 160) }
    }
    @ViewBuilder var results: some View {
        if !found.isEmpty { foods(found) }
        if !brand.isEmpty {
            V3Header("Produits de marque")
            V3Group { ForEach(brand) { b in
                Button { product = b } label: {
                    HStack(spacing: 12) {
                        NEmoji(e: b.food.e, size: 40)
                        VStack(alignment: .leading, spacing: 1) { Text(b.food.n).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(1); Text(b.food.brand).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                        Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }.padding(.horizontal, 14).frame(minHeight: 58).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle())
                V3Divider(inset: 66)
            } }
            Text("Données : contributeurs Open Food Facts.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 16)
        } else {
            Button { Task { await searchBrand() } } label: {
                HStack { if searching { ProgressView() } else { Image(systemName: "cart") }; Text("Chercher « \(q) » dans les produits de marque") }.font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(16)
            }.buttonStyle(V3PressStyle()).foregroundStyle(V3C.accentSoft).v3Card().disabled(searching)
            if !brandMsg.isEmpty { Text(brandMsg).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16) }
        }
        Button { form = true } label: { Label("Créer cet aliment moi-même", systemImage: "square.and.pencil") }.font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 16)
    }
    func searchBrand() async {
        searching = true; brandMsg = ""
        do { brand = try await OFF.search(q); if brand.isEmpty { brandMsg = "Aucun produit trouvé. Essaie de scanner son code-barres." } }
        catch { brandMsg = "Recherche impossible pour le moment. Vérifie ta connexion." }
        searching = false
    }
    func empty(_ a: String, _ b: String) -> some View {
        VStack(spacing: 6) { Text(a).font(.headline); Text(b).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center) }.padding(24).frame(maxWidth: .infinity).v3Card()
    }
    func foods(_ L: [NutFood]) -> some View {
        V3Group {
            ForEach(L) { f in
                HStack(spacing: 0) {
                    Button { detail = f } label: { row(f.e, f.n, nut.line("\(Fmt.num(picked[f.id] ?? f.usual, 0)) g", f.kcal * (picked[f.id] ?? f.usual) / 100, f.p * (picked[f.id] ?? f.usual) / 100), on: nil) }.buttonStyle(V3PressStyle())
                        .contextMenu { if f.mine { Button("Retirer de mes produits", role: .destructive) { Task { await nut.act("hide", ["id": f.id]) } } } }
                    Button { toggle(f) } label: { mark(picked[f.id] != nil).padding(.trailing, 14).frame(minHeight: 58) }.buttonStyle(V3PressStyle()).accessibilityLabel(picked[f.id] != nil ? "Retirer \(f.n)" : "Ajouter \(f.n)")
                }
                V3Divider(inset: 66)
            }
        }
    }
    func toggle(_ f: NutFood) {
        Haptic.hit(.light)
        withAnimation(V3Motion.touch) { if picked[f.id] != nil { picked[f.id] = nil } else { picked[f.id] = f.usual; kc[f.id] = f } }
    }
    func row(_ e: String, _ n: String, _ s: String, on: Bool?) -> some View {
        HStack(spacing: 12) {
            NEmoji(e: e, size: 40)
            VStack(alignment: .leading, spacing: 1) { Text(n).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(1); Text(s).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
            Spacer(minLength: 4)
            if let on { mark(on) }
        }.padding(.horizontal, 14).frame(minHeight: 58).contentShape(Rectangle())
    }
    func mark(_ on: Bool) -> some View {
        Image(systemName: on ? "checkmark" : "plus").font(.system(size: 15, weight: .bold)).foregroundStyle(on ? Color.white : V3C.accentSoft)
            .frame(width: 36, height: 36).background(on ? V3C.accent : V3C.accent.opacity(0.18), in: Circle())
    }
    var bar: some View {
        let k = picked.reduce(0.0) { $0 + (kc[$1.key]?.kcal ?? 0) * $1.value / 100 }
        let title = "Ajouter \(picked.count) aliment\(picked.count > 1 ? "s" : "")" + (nut.hide ? "" : " · \(Fmt.num(k, 0)) kcal")
        return Button { addNow(picked.map { ["id": $0.key, "g": $0.value] as [String: Any] }) } label: { Text(title) }
            .buttonStyle(V3PrimaryStyle(height: 54)).padding(.horizontal, 16).padding(.bottom, 8).disabled(busy)
    }
    func addNow(_ items: [[String: Any]]) { guard !busy else { return }; busy = true; Task { await nut.add(items, meal: meal, t: t); dismiss() } }
}

/// Un aliment simple : quantité et valeurs.
struct NFoodSheet: View {
    let food: NutFood
    @State var g: Double
    let done: (Double) -> Void
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HStack(spacing: 12) {
                        NEmoji(e: food.e, size: 52)
                        VStack(alignment: .leading) { Text(food.n).font(.title3.weight(.bold)); Text(food.brand.isEmpty ? food.src : food.brand).font(.footnote).foregroundStyle(.secondary) }
                        Spacer(minLength: 0)
                    }
                    NQty(portion: food.pg, label: food.pl, g: $g)
                    HStack { if !nut.hide { Text("\(Fmt.num(food.kcal * g / 100, 0)) kcal").v3Rounded(20, .bold) }; Spacer(); NMacroText(p: food.p * g / 100, g: food.g * g / 100, l: food.l * g / 100) }.padding(16).v3Card()
                    NScores(score: food.score)
                    Button("Choisir") { done(g); dismiss() }.buttonStyle(V3PrimaryStyle(height: 52)).disabled(g < 1)
                }.padding(20)
            }.background(V3Background())
        }.presentationDetents([.large]).presentationDragIndicator(.visible).preferredColorScheme(V3C.scheme)
    }
}
