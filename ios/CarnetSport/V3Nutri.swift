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
        UINotificationFeedbackGenerator().notificationOccurred(.success)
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
        Text(e).font(.system(size: size * 0.55)).frame(width: size, height: size)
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
    struct AddTo: Identifiable { let meal: String; let t: Double; var id: String { meal } }

    var body: some View {
        V3Page(title: "Nutrition") {
            days
            if let d {
                if !d.set { start }
                summary(d)
                quick(d)
                meals(d)
                water(d)
            } else { ProgressView().frame(maxWidth: .infinity, minHeight: 240) }
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { NavigationLink(value: V3Route.nutGoal) { Image(systemName: "slider.horizontal.3") }.accessibilityLabel("Objectif") } }
        .task(id: "\(Int(t))-\(nut.rev)") { if let v = await nut.get(NutDay.self, "day", ["t": t]) { nut.hide = v.hide; withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { d = v } } }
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
        HStack {
            V3RoundButton(symbol: "chevron.left", size: 36, tint: V3C.ink) { move(-1) }.accessibilityLabel("Jour précédent")
            Spacer()
            Text(d?.today == true ? "Aujourd'hui" : NutC.date(t, "EEEE d MMMM").capitalized).font(.headline)
            Spacer()
            V3RoundButton(symbol: "chevron.right", size: 36, tint: V3C.ink) { move(1) }.accessibilityLabel("Jour suivant").disabled(d?.today == true).opacity(d?.today == true ? 0.3 : 1)
        }
    }
    func move(_ n: Int) {
        let x = Calendar.current.date(byAdding: .day, value: n, to: Date(timeIntervalSince1970: t / 1000)) ?? Date()
        t = min(NutC.now, x.timeIntervalSince1970 * 1000); UISelectionFeedbackGenerator().selectionChanged()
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

    func summary(_ d: NutDay) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 18) {
                ring(d)
                VStack(alignment: .leading, spacing: 11) {
                    Text("Il te reste").font(.footnote).foregroundStyle(.secondary)
                    macro("Protéines", d.p, d.tp, NutC.p); macro("Glucides", d.g, d.tg, NutC.g); macro("Lipides", d.l, d.tl, NutC.l)
                }
            }
            if let tr = d.train {
                Rectangle().fill(V3C.line).frame(height: 0.5)
                NavigationLink(value: V3Route.nutTrain) {
                    HStack(spacing: 10) {
                        Image(systemName: "dumbbell.fill").foregroundStyle(V3C.accentSoft)
                        Text(trainText(tr, d.more)).font(.subheadline).foregroundStyle(V3C.ink).multilineTextAlignment(.leading)
                        V3ProStar(size: 14)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                }.buttonStyle(V3PressStyle())
            }
        }.padding(18).v3Card()
    }
    func trainText(_ tr: NutTrain, _ more: Double) -> String {
        var s = tr.n
        if tr.done { s += " : séance faite" } else if tr.at > 0 { s += " à " + NutC.date(tr.at, "H 'h' mm").replacingOccurrences(of: " 00", with: "") }
        return more > 0 ? s + ", \(Fmt.num(more, 0)) g de glucides en plus aujourd'hui" : s
    }
    func ring(_ d: NutDay) -> some View {
        let v = nut.hide ? d.p : d.kcal, m = max(nut.hide ? d.tp : d.tk, 1), left = m - v
        return ZStack {
            Circle().stroke(V3C.track, lineWidth: 12)
            Circle().trim(from: 0, to: CGFloat(min(1, v / m))).stroke(V3C.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round)).rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text(Fmt.num(abs(left), 0)).font(.system(size: 28, weight: .bold, design: .rounded)).contentTransition(.numericText())
                Text(nut.hide ? (left >= 0 ? "g de protéines" : "g en plus") : (left >= 0 ? "kcal restantes" : "kcal en plus")).font(.caption2).foregroundStyle(.secondary)
            }
        }.frame(width: 126, height: 126)
    }
    func macro(_ n: String, _ v: Double, _ m: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack { Text(n).font(.subheadline); Spacer(); Text(m - v > 0.5 ? "\(Fmt.num(m - v, 0)) g" : "✓").v3Rounded(14) }
            NBar(v: v, max: m, color: c)
        }
    }

    func quick(_ d: NutDay) -> some View {
        HStack(spacing: 10) {
            tile("barcode.viewfinder", "Scanner") { scan = true }
            tile("magnifyingglass", "Chercher") { add = AddTo(meal: d.today ? d.next : "midi", t: t) }
            NavigationLink(value: V3Route.recipes) { tileBody("fork.knife", "Recettes") }.buttonStyle(V3PressStyle())
        }
    }
    func tile(_ i: String, _ n: String, _ a: @escaping () -> Void) -> some View {
        Button { UIImpactFeedbackGenerator(style: .light).impactOccurred(); a() } label: { tileBody(i, n) }.buttonStyle(V3PressStyle())
    }
    func tileBody(_ i: String, _ n: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: i).font(.system(size: 22, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(height: 26)
            Text(n).font(.footnote.weight(.semibold)).foregroundStyle(V3C.ink)
        }.frame(maxWidth: .infinity).padding(.vertical, 13).v3Card(22)
    }

    func meals(_ d: NutDay) -> some View {
        ForEach(d.meals) { m in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(m.n.uppercased()).font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    if !m.rows.isEmpty {
                        Text(nut.hide ? "\(Fmt.num(m.p, 0)) g de protéines" : "\(Fmt.num(m.kcal, 0)) kcal").font(.footnote).foregroundStyle(.secondary)
                        Menu {
                            Button { saveName = ""; saving = m } label: { Label("Enregistrer ce repas", systemImage: "bookmark") }
                        } label: { Image(systemName: "ellipsis").font(.footnote.weight(.bold)).foregroundStyle(.secondary).frame(width: 32, height: 24) }.accessibilityLabel("Options du repas")
                    }
                }.padding(.horizontal, 16)
                V3Group {
                    ForEach(m.rows, id: \.self) { r in
                        Button { edit = r } label: {
                            HStack(spacing: 12) {
                                NEmoji(e: r.e, size: 40)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(r.n).font(.system(size: 16, weight: .semibold)).foregroundStyle(V3C.ink).lineLimit(1)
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
                            Text(m.rows.isEmpty ? "Ajouter" : "Ajouter autre chose").font(.system(size: 16, weight: .semibold)).foregroundStyle(V3C.accentSoft)
                            Spacer()
                        }.padding(.horizontal, 14).frame(minHeight: 58).contentShape(Rectangle())
                    }.buttonStyle(V3PressStyle())
                }
            }
        }
    }
    func water(_ d: NutDay) -> some View {
        HStack(spacing: 12) {
            Text("💧").font(.system(size: 24))
            VStack(alignment: .leading) { Text("Eau").font(.headline); Text("\(Fmt.num(Double(d.water) * 0.25, 2)) L").v3Rounded(13, .medium).foregroundStyle(.secondary) }
            Spacer()
            V3RoundButton(symbol: "minus", size: 36, tint: V3C.ink) { Task { await nut.act("water", ["t": t, "d": -1]) } }.accessibilityLabel("Retirer un verre")
            Button { UIImpactFeedbackGenerator(style: .light).impactOccurred(); Task { await nut.act("water", ["t": t, "d": 1]) } } label: { Text("+ 25 cl").font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36) }
                .buttonStyle(.plain).foregroundStyle(V3C.accentSoft).v3Glass(Capsule(), interactive: true)
        }.padding(16).v3Card()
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
    func tick() { UISelectionFeedbackGenerator().selectionChanged(); focus = false }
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
                        VStack(alignment: .leading, spacing: 1) { Text(b.food.n).font(.system(size: 16, weight: .semibold)).foregroundStyle(V3C.ink).lineLimit(1); Text(b.food.brand).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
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
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { if picked[f.id] != nil { picked[f.id] = nil } else { picked[f.id] = f.usual; kc[f.id] = f } }
    }
    func row(_ e: String, _ n: String, _ s: String, on: Bool?) -> some View {
        HStack(spacing: 12) {
            NEmoji(e: e, size: 40)
            VStack(alignment: .leading, spacing: 1) { Text(n).font(.system(size: 16, weight: .semibold)).foregroundStyle(V3C.ink).lineLimit(1); Text(s).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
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
