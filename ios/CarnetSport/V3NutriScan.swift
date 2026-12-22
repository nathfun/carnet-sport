import SwiftUI
import VisionKit

// MARK: - Open Food Facts : produits du commerce, par code-barres
// Base libre (licence ODbL). Seul le code-barres ou le mot cherché est envoyé, jamais ton compte ni tes repas.

/// Un produit trouvé ou saisi, pas encore enregistré.
struct NutScanned: Identifiable {
    let dict: [String: Any]
    let food: NutFood
    /// Faux si l'étiquette nutritionnelle manque dans la base.
    var full = true
    /// Famille en français, pour proposer mieux.
    var family = ""
    var id: String { food.code.isEmpty ? food.id : food.code }
    /// Un aliment déjà dans la base de la personne.
    static func known(_ f: NutFood) -> NutScanned {
        var d: [String: Any] = ["code": f.code, "n": f.n, "brand": f.brand, "e": f.e, "pl": f.pl, "pg": f.pg]
        d["kcal"] = f.kcal; d["p"] = f.p; d["g"] = f.g; d["su"] = f.su; d["l"] = f.l; d["ags"] = f.ags; d["fi"] = f.fi; d["sel"] = f.sel; d["poly"] = f.poly
        d["from"] = f.src == "Open Food Facts" ? "off" : "moi"; d["nova"] = f.nova; d["ns"] = f.ns; d["adds"] = f.adds; d["img"] = f.img; d["ing"] = f.nova > 0
        return NutScanned(dict: d, food: f)
    }
}

enum OFF {
    private static let fields = "code,product_name_fr,product_name,brands,serving_size,serving_quantity,nutriments,nutriscore_grade,nova_group,additives_tags,categories_tags,image_front_small_url,ingredients_n"
    private static func fetch(_ url: URL) async throws -> [String: Any] {
        var r = URLRequest(url: url, timeoutInterval: 15)
        r.setValue("Antares-iOS/2.0 (https://github.com/nathfun/carnet-sport)", forHTTPHeaderField: "User-Agent")
        let (d, resp) = try await URLSession.shared.data(for: r)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 404 { return [:] }
        guard code == 200 else { throw URLError(.badServerResponse) }
        return (try JSONSerialization.jsonObject(with: d)) as? [String: Any] ?? [:]
    }
    /// nil : le produit n'est pas dans la base.
    static func product(_ code: String) async throws -> NutScanned? {
        let c = code.filter(\.isNumber)
        guard (6...14).contains(c.count), let u = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(c).json?fields=\(fields)&lc=fr") else { return nil }
        let j = try await fetch(u)
        guard let p = j["product"] as? [String: Any] else { return nil }
        return await make(p, code: c)
    }
    static func search(_ q: String) async throws -> [NutScanned] {
        var c = URLComponents(string: "https://fr.openfoodfacts.org/cgi/search.pl")!
        c.queryItems = [.init(name: "search_terms", value: q), .init(name: "search_simple", value: "1"), .init(name: "action", value: "process"), .init(name: "json", value: "1"), .init(name: "page_size", value: "20"), .init(name: "sort_by", value: "unique_scans_n"), .init(name: "fields", value: fields)]
        guard let u = c.url else { return [] }
        let list = (try await fetch(u))["products"] as? [[String: Any]] ?? []
        var out: [NutScanned] = []
        for p in list { if let s = await make(p, code: str(p["code"])), s.full, !s.food.n.isEmpty { out.append(s) } }
        return out
    }
    static func str(_ v: Any?) -> String { if let s = v as? String { return s }; if let n = v as? NSNumber { return n.stringValue }; return "" }
    static func num(_ v: Any?) -> Double? { if let n = v as? NSNumber { return n.doubleValue }; if let s = v as? String { return Double(s.replacingOccurrences(of: ",", with: ".")) }; return nil }

    static func make(_ p: [String: Any], code: String) async -> NutScanned? {
        let n = p["nutriments"] as? [String: Any] ?? [:]
        func v(_ k: String) -> Double { max(0, num(n[k + "_100g"]) ?? 0) }
        let kcal = num(n["energy-kcal_100g"]) ?? num(n["energy_100g"]).map { $0 / 4.184 }
        let cats = (p["categories_tags"] as? [String] ?? []).joined(separator: " ")
        let kind = family(cats)
        var name = str(p["product_name_fr"]); if name.isEmpty { name = str(p["product_name"]) }
        let q = num(p["serving_quantity"]) ?? 0
        // « 1 barre (60 g) » devient « 1 barre » ; « 60 g » seul devient « 1 portion »
        var label = str(p["serving_size"]).components(separatedBy: "(").first?.trimmingCharacters(in: .whitespaces) ?? ""
        if label.isEmpty || label.range(of: #"^[\d.,]+\s*(g|ml|cl)$"#, options: [.regularExpression, .caseInsensitive]) != nil || label.count > 24 { label = q > 0 ? "1 portion" : "100 g" }
        let brand = str(p["brands"]).components(separatedBy: ",").first?.trimmingCharacters(in: .whitespaces) ?? ""
        let adds = (p["additives_tags"] as? [String] ?? []).map { $0.replacingOccurrences(of: "en:", with: "") }
        let d: [String: Any] = ["code": code, "from": "off", "n": name.isEmpty ? "Produit sans nom" : name, "brand": brand, "e": kind.0, "pg": q > 0 && q <= 1500 ? q : 100, "pl": label,
            "kcal": kcal ?? 0, "p": v("proteins"), "g": v("carbohydrates"), "su": v("sugars"), "l": v("fat"), "ags": v("saturated-fat"), "fi": v("fiber"), "sel": v("salt"), "poly": v("polyols"),
            "ns": str(p["nutriscore_grade"]), "nova": num(p["nova_group"]) ?? 0, "adds": adds, "ing": (num(p["ingredients_n"]) ?? 0) > 0, "img": str(p["image_front_small_url"])]
        guard let f = await Nut.shared.get(NutOne.self, "preview", ["food": d])?.food else { return nil }
        return NutScanned(dict: d, food: f, full: kcal != nil && n["proteins_100g"] != nil && n["fat_100g"] != nil, family: kind.1)
    }
    private static let kinds: [(String, String, String)] = [("protein-bar|cereal-bar|bars", "🍫", "barre"), ("breakfast-cereal|mueslis|granola", "🥣", "céréales"), ("biscuit|cookies|cakes|pastries", "🍪", "biscuit"), ("chocolate-spread|spreads", "🫙", "pâte à tartiner"), ("chocolate|candies|confection", "🍫", "chocolat"), ("skyr|yogurt|dairy-dessert|fromage-blanc", "🥛", "yaourt"), ("cheese", "🧀", "fromage"), ("bread|brioche|viennoiser", "🍞", "pain"), ("ham|sausage|charcuter|nugget|bacon", "🥓", "charcuterie"), ("fish|seafood|tuna|salmon", "🐟", "poisson"), ("meat|poultry|chicken", "🍗", "viande"), ("plant-based-milk|milks", "🥛", "lait"), ("sodas|sweetened-beverages|juices|beverages", "🥤", "boisson"), ("pasta|noodle", "🍝", "pâtes"), ("rice|cereal", "🍚", "riz"), ("pizza", "🍕", "pizza"), ("meals|soups", "🍲", "plat"), ("nuts|seeds", "🥜", "fruits à coque"), ("fruit", "🍎", "fruit"), ("vegetable|legume", "🥦", "légume"), ("egg", "🥚", "œufs"), ("dietary-supplement|protein-powder", "💪", "complément")]
    static func family(_ tags: String) -> (String, String) {
        for k in kinds where tags.range(of: k.0, options: .regularExpression) != nil { return (k.1, k.2) }
        return ("🛒", "")
    }
    static let addNames: [String: String] = ["e100": "Curcumine", "e120": "Carmins", "e133": "Bleu brillant", "e150a": "Caramel", "e150d": "Caramel au sulfite d'ammonium", "e160a": "Carotènes", "e160c": "Extrait de paprika", "e171": "Dioxyde de titane", "e200": "Acide sorbique", "e202": "Sorbate de potassium", "e211": "Benzoate de sodium", "e220": "Anhydride sulfureux", "e250": "Nitrite de sodium", "e252": "Nitrate de potassium", "e270": "Acide lactique", "e300": "Vitamine C", "e301": "Ascorbate de sodium", "e306": "Vitamine E", "e316": "Érythorbate de sodium", "e322": "Lécithines", "e322i": "Lécithine", "e330": "Acide citrique", "e331": "Citrates de sodium", "e338": "Acide phosphorique", "e339": "Phosphates de sodium", "e341": "Phosphates de calcium", "e401": "Alginate de sodium", "e407": "Carraghénanes", "e410": "Farine de caroube", "e412": "Gomme de guar", "e414": "Gomme arabique", "e415": "Gomme xanthane", "e420": "Sorbitol", "e422": "Glycérol", "e440": "Pectines", "e440i": "Pectine", "e450": "Diphosphates", "e451": "Triphosphates", "e460": "Cellulose", "e466": "Carboxyméthylcellulose", "e471": "Mono- et diglycérides d'acides gras", "e500": "Carbonates de sodium", "e503": "Carbonates d'ammonium", "e621": "Glutamate de sodium", "e950": "Acésulfame K", "e951": "Aspartame", "e952": "Cyclamates", "e954": "Saccharines", "e955": "Sucralose", "e960": "Glycosides de stéviol", "e965": "Maltitol", "e967": "Xylitol", "e968": "Érythritol"]
    static func additive(_ c: String) -> String { let n = addNames[c] ?? addNames[c.trimmingCharacters(in: .lowercaseLetters.subtracting(CharacterSet(charactersIn: "e")))]; return c.uppercased() + (n.map { " · " + $0 } ?? "") }
}

// MARK: - Notes

struct NScores: View {
    let score: NutScore
    var body: some View {
        HStack {
            Spacer(); one(score.obj, "Ton objectif", NutC.word(score.obj)); Spacer(); one(score.q, "Qualité", NutC.word(score.q)); Spacer()
        }.padding(.vertical, 18).v3Card()
    }
    func one(_ v: Int, _ t: String, _ s: String) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(V3C.track, lineWidth: 9)
                Circle().trim(from: 0, to: CGFloat(v) / 100).stroke(NutC.score(v), style: StrokeStyle(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("\(v)").v3Rounded(26, .bold)
            }.frame(width: 86, height: 86)
            VStack(spacing: 1) { Text(t).font(.system(size: 16, weight: .bold)); Text(s).font(.footnote).foregroundStyle(.secondary) }
        }.accessibilityElement(children: .ignore).accessibilityLabel("\(t) : \(v) sur 100, \(s)")
    }
}

// MARK: - Fiche produit

struct NProductView: View {
    let item: NutScanned
    @State var meal: String
    let t: Double
    let done: () -> Void
    @ObservedObject private var nut = Nut.shared
    @State private var g: Double = 100
    @State private var alt: Alt?
    @State private var kept = false
    @State private var how = false
    @State private var form = false
    @State private var msg = ""
    @State private var busy = false
    struct Alt: Decodable { let n, e: String; let kcal, p: Double; let items: [NutItem] }
    struct AltBox: Decodable { let alt: Alt? }
    private var f: NutFood { item.food }
    private var known: Bool { f.mine }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                head
                if item.full {
                    NScores(score: f.score)
                    Text(verdict).font(.subheadline).padding(.horizontal, 4)
                    addCard
                    points("Points forts", good, NutC.good)
                    points("À surveiller", watch, NutC.mid)
                    if let a = alt, f.score.q < 55 { better(a) }
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Il manque l'étiquette").font(.headline)
                        Text("Ce produit est connu, mais ses valeurs nutritionnelles n'ont pas été remplies. Recopie-les une fois, il sera dans ta base pour toujours.").font(.subheadline).foregroundStyle(.secondary)
                        Button("Compléter l'étiquette") { form = true }.buttonStyle(V3PrimaryStyle(height: 50))
                    }.padding(18).v3Card()
                }
                if !msg.isEmpty { Text(msg).font(.footnote).foregroundStyle(.red) }
                HStack {
                    Button { how = true } label: { Label("Comment on calcule", systemImage: "info.circle") }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    Spacer()
                    if !f.code.isEmpty, f.src == "Open Food Facts", let u = URL(string: "https://fr.openfoodfacts.org/produit/\(f.code)") { Link("Open Food Facts", destination: u).font(.footnote).foregroundStyle(.secondary) }
                }.padding(.horizontal, 4)
            }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 60)
        }
        .scrollIndicators(.hidden).background(V3Background())
        .navigationTitle("Produit").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button { form = true } label: { Image(systemName: "square.and.pencil") }.accessibilityLabel("Corriger l'étiquette") } }
        .preferredColorScheme(V3C.scheme)
        .onAppear { g = f.usual }
        .task { alt = (await nut.get(AltBox.self, "alt", ["q": item.family + " " + f.n]))?.alt }
        .sheet(isPresented: $how) { NSourcesSheet(topic: .product) }
        .sheet(isPresented: $form) { NFoodForm(start: item.dict) { x in if x != nil { done() } } }
    }
    var head: some View {
        HStack(spacing: 14) {
            if let u = URL(string: f.img), !f.img.isEmpty {
                AsyncImage(url: u) { i in i.resizable().scaledToFit() } placeholder: { Text(f.e).font(.system(size: 40)) }
                    .frame(width: 80, height: 80).background(Color.white).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).accessibilityHidden(true)
            } else { NEmoji(e: f.e, size: 80) }
            VStack(alignment: .leading, spacing: 3) {
                Text(f.n).font(.system(size: 22, weight: .bold)).lineLimit(3)
                Text([f.brand, "\(f.pl)\(f.pl.contains(" g") ? "" : " · \(Fmt.num(f.pg, 0)) g")"].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
    var verdict: String {
        let o = f.score.obj, q = f.score.q
        if o >= 60 && q >= 60 { return "Un bon choix, qui peut revenir souvent." }
        if o >= 60 { return "Utile pour ton objectif, mais moyen comme produit : pratique quand tu n'as pas le temps." }
        if q >= 60 { return "Un bon produit. Il aide moins ton objectif à lui seul : complète avec une source de protéines." }
        return "Pour le plaisir, de temps en temps. Aucun aliment n'est interdit."
    }
    var addCard: some View {
        VStack(spacing: 14) {
            NQty(portion: f.pg, label: f.pl == "100 g" ? "100 g" : f.pl, g: $g)
            HStack { if !nut.hide { Text("\(Fmt.num(f.kcal * g / 100, 0)) kcal").v3Rounded(18, .bold) }; Spacer(); NMacroText(p: f.p * g / 100, g: f.g * g / 100, l: f.l * g / 100) }
            V3Pills(options: NutC.meals, selected: meal) { meal = $0 }
            Button { save(add: true) } label: { Text("Ajouter à ma journée") }.buttonStyle(V3PrimaryStyle(height: 52)).disabled(busy || g < 1)
            if !known {
                Button { save(add: false) } label: { Label(kept ? "Dans ta base" : "Garder dans ma base sans l'ajouter", systemImage: kept ? "checkmark" : "bookmark") }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).disabled(busy || kept)
            }
        }.padding(16).v3Card()
    }
    func save(add: Bool) {
        busy = true; msg = ""
        Task {
            var id = f.id
            if !known {
                let r = await nut.get(NutOne.self, "save", ["food": item.dict])
                guard let x = r?.food else { msg = r?.err ?? "Impossible d'enregistrer ce produit."; busy = false; return }
                id = x.id; nut.rev += 1
            }
            if add { await nut.add([["id": id, "g": g]], meal: meal, t: t); done() } else { withAnimation { kept = true }; UINotificationFeedbackGenerator().notificationOccurred(.success) }
            busy = false
        }
    }
    typealias Line = (String, String, String)
    var good: [Line] {
        var a: [Line] = []; let share = f.kcal > 0 ? f.p * 4 / f.kcal * 100 : 0
        if share >= 20 { a.append(("Protéines", "\(Fmt.num(min(100, share), 0)) % des calories", "\(Fmt.num(f.p)) g")) }
        if f.fi >= 3 { a.append(("Fibres", f.fi >= 6 ? "Riche" : "Bonne source", "\(Fmt.num(f.fi)) g")) }
        if f.su <= 5 && f.g > 0 { a.append(("Sucres", "Faible", "\(Fmt.num(f.su)) g")) }
        if f.ags <= 1.5 && f.l > 0 { a.append(("Graisses saturées", "Faible", "\(Fmt.num(f.ags)) g")) }
        if f.nova == 1 { a.append(("Transformation", "Peu ou pas transformé", "NOVA 1")) }
        return a
    }
    var watch: [Line] {
        var a: [Line] = []
        if f.su > 12.5 { a.append(("Sucres", f.su > 22.5 ? "Élevé" : "Modéré", "\(Fmt.num(f.su)) g")) }
        if f.ags > 5 { a.append(("Graisses saturées", "Élevé", "\(Fmt.num(f.ags)) g")) }
        if f.sel > 1.5 { a.append(("Sel", "Élevé", "\(Fmt.num(f.sel)) g")) }
        if f.nova == 4 { a.append(("Transformation", "Produit ultra-transformé", "NOVA 4")) }
        if !f.adds.isEmpty { a.append(("Additifs", f.adds.prefix(4).map(OFF.additive).joined(separator: "\n") + (f.adds.count > 4 ? "\net \(f.adds.count - 4) autre\(f.adds.count > 5 ? "s" : "")" : ""), "\(f.adds.count)")) }
        if f.poly > 10 { a.append(("Polyols", "Peuvent gêner la digestion", "\(Fmt.num(f.poly)) g")) }
        return a
    }
    @ViewBuilder func points(_ t: String, _ L: [Line], _ c: Color) -> some View {
        if !L.isEmpty {
            V3Header(t + " (pour 100 g)")
            V3Group {
                ForEach(Array(L.enumerated()), id: \.offset) { i, x in
                    if i > 0 { V3Divider(inset: 38) }
                    HStack(spacing: 12) {
                        Circle().fill(c).frame(width: 10, height: 10)
                        VStack(alignment: .leading, spacing: 1) { Text(x.0).font(.system(size: 16, weight: .semibold)); Text(x.1).font(.footnote).foregroundStyle(.secondary) }
                        Spacer(); Text(x.2).v3Rounded(15)
                    }.padding(.horizontal, 16).padding(.vertical, 9).frame(minHeight: 54)
                }
            }
        }
    }
    @ViewBuilder func better(_ a: Alt) -> some View {
        V3Header("Une alternative simple")
        Button { busy = true; Task { await nut.add(a.items.map(\.dict), meal: meal, t: t); done() } } label: {
            HStack(spacing: 12) {
                NEmoji(e: a.e)
                VStack(alignment: .leading, spacing: 1) { Text(a.n).font(.system(size: 16, weight: .semibold)).foregroundStyle(V3C.ink); Text(nut.line("", a.kcal, a.p)).font(.footnote).foregroundStyle(.secondary) }
                Spacer(); Image(systemName: "plus.circle.fill").font(.system(size: 28)).foregroundStyle(V3C.accentSoft)
            }.padding(14).v3Card()
        }.buttonStyle(V3PressStyle()).disabled(busy)
    }
}

// MARK: - Scanner

struct NScanSheet: View {
    let meal: String
    let t: Double
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack { NScanView(meal: meal, t: t) { dismiss() }.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } } }.preferredColorScheme(V3C.scheme)
    }
}
/// Outil Scanner : regarder un produit sans forcément le manger.
struct V3ScannerPage: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View { NScanView(meal: NutC.mealNow(), t: NutC.now, stay: true) {} }
}

struct NScanView: View {
    let meal: String
    let t: Double
    /// Reste sur le scanner après un ajout (outil Scanner).
    var stay = false
    let done: () -> Void
    @ObservedObject private var nut = Nut.shared
    @State private var state: Phase = .aim
    @State private var typed = ""
    @State private var item: NutScanned?
    @State private var form: FormBox?
    enum Phase: Equatable { case aim, loading, missing(String), failed(String) }
    struct FormBox: Identifiable { let code: String; var id: String { code } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                camera
                switch state {
                case .aim:
                    Text("Vise le code-barres d'un produit. Tu verras ses deux notes, puis tu pourras l'ajouter à ta journée ou à ta base.").font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 4)
                case .loading:
                    HStack(spacing: 10) { ProgressView(); Text("Je cherche ce produit…") }.frame(maxWidth: .infinity).padding(18).v3Card()
                case .missing(let c):
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Produit inconnu").font(.headline)
                        Text("Il n'est pas encore dans la base. Recopie son étiquette une fois : le prochain scan le reconnaîtra tout de suite.").font(.subheadline).foregroundStyle(.secondary)
                        Button("Créer ce produit") { form = FormBox(code: c) }.buttonStyle(V3PrimaryStyle(height: 50))
                        Button("Scanner autre chose") { state = .aim }.frame(maxWidth: .infinity).foregroundStyle(V3C.accentSoft)
                    }.padding(18).v3Card()
                case .failed(let c):
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Pas de réseau").font(.headline)
                        Text("Tes produits déjà enregistrés marchent sans connexion, pas les nouveaux.").font(.subheadline).foregroundStyle(.secondary)
                        Button("Réessayer") { look(c) }.buttonStyle(V3PrimaryStyle(height: 50))
                    }.padding(18).v3Card()
                }
                HStack(spacing: 10) {
                    TextField("Ou tape le code-barres", text: $typed).keyboardType(.numberPad)
                    Button("Chercher") { look(typed); typed = "" }.disabled(typed.filter(\.isNumber).count < 6).foregroundStyle(V3C.accentSoft)
                }.padding(.horizontal, 16).frame(height: 52).v3Card()
            }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 120)
        }
        .scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately).background(V3Background())
        .navigationTitle("Scanner").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $item, onDismiss: { state = .aim }) { p in
            NavigationStack { NProductView(item: p, meal: meal, t: t) { item = nil; if !stay { done() } }.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { item = nil } } } }
        }
        .sheet(item: $form) { b in NFoodForm(start: ["code": b.code]) { f in
            state = .aim
            // on attend que la feuille du formulaire soit fermée avant d'en ouvrir une autre
            if let f { Task { try? await Task.sleep(nanoseconds: 600_000_000); item = .known(f) } }
        } }
    }
    @ViewBuilder var camera: some View {
        if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
            NBarcode(active: state == .aim && item == nil && form == nil) { look($0) }
                .frame(height: 300).clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(.white.opacity(0.9), lineWidth: 3).padding(.horizontal, 44).padding(.vertical, 66).allowsHitTesting(false) }
        } else {
            Text("L'appareil photo n'est pas disponible. Autorise-le dans Réglages, ou tape le code ci-dessous.").multilineTextAlignment(.center).foregroundStyle(.secondary).padding(30).frame(maxWidth: .infinity).v3Card()
        }
    }
    func look(_ code: String) {
        guard state != .loading else { return }
        state = .loading; UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        Task {
            // d'abord ta base (marche sans réseau), ensuite Open Food Facts
            if let f = await nut.get(NutOne.self, "code", ["code": code])?.food { item = .known(f); return }
            do { if let p = try await OFF.product(code) { item = p } else { state = .missing(code) } } catch { state = .failed(code) }
        }
    }
}

struct NBarcode: UIViewControllerRepresentable {
    let active: Bool
    let onCode: (String) -> Void
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let v = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])], qualityLevel: .balanced, isHighlightingEnabled: true)
        v.delegate = context.coordinator
        return v
    }
    func updateUIViewController(_ v: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
        if active, !v.isScanning { try? v.startScanning() } else if !active, v.isScanning { v.stopScanning() }
    }
    static func dismantleUIViewController(_ v: DataScannerViewController, coordinator: C) { v.stopScanning() }
    func makeCoordinator() -> C { C(onCode) }
    final class C: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Void
        init(_ f: @escaping (String) -> Void) { onCode = f }
        func dataScanner(_ s: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            for i in items { if case .barcode(let b) = i, let t = b.payloadStringValue { s.stopScanning(); onCode(t); return } }
        }
    }
}

// MARK: - Créer ou corriger un aliment

struct NFoodForm: View {
    let start: [String: Any]
    let done: (NutFood?) -> Void
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var v: [String: String] = [:]
    @State private var err = ""
    @State private var busy = false
    static let nums: [(String, String, String)] = [("kcal", "Calories", "kcal"), ("p", "Protéines", "g"), ("g", "Glucides", "g"), ("su", "dont sucres", "g"), ("l", "Lipides", "g"), ("ags", "dont saturés", "g"), ("fi", "Fibres", "g"), ("sel", "Sel", "g")]
    func b(_ k: String) -> Binding<String> { Binding(get: { v[k] ?? "" }, set: { v[k] = $0 }) }
    var body: some View {
        NavigationStack {
            Form {
                Section("Produit") {
                    TextField("Nom", text: b("n")); TextField("Marque (facultatif)", text: b("brand"))
                    HStack { Text("Une portion"); Spacer(); TextField("1 pot", text: b("pl")).multilineTextAlignment(.trailing) }
                    num("pg", "Poids de la portion", "g")
                }.listRowBackground(V3C.card)
                Section { ForEach(Self.nums, id: \.0) { k in num(k.0, k.1, k.2) } } header: { Text("Valeurs pour 100 g") } footer: { Text("Recopie la colonne « pour 100 g » de l'étiquette.") }.listRowBackground(V3C.card)
                if !err.isEmpty { Text(err).foregroundStyle(.red).listRowBackground(V3C.card) }
            }
            .scrollContentBackground(.hidden).background(V3Background())
            .navigationTitle("Aliment").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { done(nil); dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { save() }.disabled(busy || (v["n"] ?? "").trimmingCharacters(in: .whitespaces).isEmpty || (v["kcal"] ?? "").isEmpty) }
            }
        }
        .preferredColorScheme(V3C.scheme)
        .onAppear {
            guard v.isEmpty else { return }
            for k in ["n", "brand", "pl"] { v[k] = start[k] as? String ?? "" }
            for k in Self.nums.map(\.0) + ["pg"] { if let x = OFF.num(start[k]), x > 0 { v[k] = Fmt.num(x).replacingOccurrences(of: "\u{202F}", with: "") } }
        }
    }
    func num(_ k: String, _ t: String, _ u: String) -> some View {
        HStack { Text(t); Spacer(); TextField("0", text: b(k)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90); Text(u).foregroundStyle(.secondary).frame(width: 36, alignment: .leading) }
    }
    func save() {
        busy = true; err = ""
        var d = start; for (k, x) in v { d[k] = x }
        // des valeurs corrigées à la main ne viennent plus d'Open Food Facts
        d["from"] = "moi"; d["ns"] = ""
        Task {
            let r = await nut.get(NutOne.self, "save", ["food": d])
            if let f = r?.food { nut.rev += 1; UINotificationFeedbackGenerator().notificationOccurred(.success); dismiss(); done(f) } else { err = r?.err ?? "Impossible d'enregistrer."; busy = false }
        }
    }
}

// MARK: - Sources

/// Chaque écran ne montre que ses deux ou trois sources. La liste complète est dans Réglages.
enum NTopic { case goal, review, product, all
    var rows: [Int] { switch self { case .goal: return [2, 0, 3]; case .review: return [4, 2]; case .product: return [5, 6, 8]; case .all: return Array(0..<NSourcesSheet.rows.count) } }
}
struct NSourcesSheet: View {
    var topic: NTopic = .all
    @Environment(\.dismiss) private var dismiss
    static let rows: [(String, String, String, String)] = [
        ("Protéines", "1,8 g par kilo et par jour, 2,2 g en sèche. Les études situent l'essentiel du bénéfice autour de 1,6 g par kilo, un peu plus quand on mange moins que sa dépense.", "Morton et al., 2018", "https://pubmed.ncbi.nlm.nih.gov/28698222/"),
        ("Protéines et sport", "Position de la société savante ISSN sur les quantités et la répartition dans la journée.", "ISSN, 2017", "https://pubmed.ncbi.nlm.nih.gov/28642676/"),
        ("Dépense de base", "Formule de Mifflin-St Jeor, d'après ton âge, ta taille, ton poids et ton sexe. On y ajoute ta journée et tes séances.", "Mifflin et al., 1990", "https://pubmed.ncbi.nlm.nih.gov/2305711/"),
        ("Rythme de sèche", "Au plus 0,7 % de ton poids par semaine : perdre lentement garde mieux le muscle et la force.", "Garthe et al., 2011", "https://pubmed.ncbi.nlm.nih.gov/21558571/"),
        ("Bilan de la semaine", "On compare ce que tu as mangé et la tendance de ton poids. Un kilo correspond à environ 7 700 kcal : c'est une approximation, d'où les petits ajustements.", "Hall et al., 2011", "https://pubmed.ncbi.nlm.nih.gov/21872751/"),
        ("Note « Ton objectif »", "Notre calcul : part de protéines, sucres, graisses saturées, fibres et densité en calories, pesés selon ton objectif.", "", ""),
        ("Note « Qualité »", "Notre calcul : 60 % valeurs nutritionnelles (Nutri-Score s'il est connu), 25 % transformation (NOVA), 15 % nombre d'additifs. Un additif compté n'est pas forcément mauvais.", "Nutri-Score, Santé publique France", "https://www.santepubliquefrance.fr/determinants-de-sante/nutrition-et-activite-physique/articles/nutri-score"),
        ("Aliments de base", "Table Ciqual 2025 de l'Anses, sous Licence Ouverte.", "ciqual.anses.fr", "https://ciqual.anses.fr/"),
        ("Produits du commerce", "© Contributeurs Open Food Facts, base sous licence ODbL, photos sous CC BY-SA. Des erreurs sont possibles : vérifie l'étiquette en cas d'allergie.", "openfoodfacts.org", "https://fr.openfoodfacts.org/"),
    ]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Des estimations pour des adultes en bonne santé, pas un avis médical. En cas de maladie, de grossesse ou de rapport difficile à la nourriture, parles-en à un médecin ou à un diététicien.").font(.subheadline).foregroundStyle(.secondary)
                    ForEach(topic.rows.map { Self.rows[$0] }, id: \.0) { r in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(r.0).font(.headline); Text(r.1).font(.subheadline).foregroundStyle(.secondary)
                            if let u = URL(string: r.3), !r.3.isEmpty { Link(destination: u) { Label(r.2, systemImage: "arrow.up.right") }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft) }
                        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(20)
                    }
                }.padding(16)
            }.background(V3Background()).navigationTitle("D'où ça vient ?").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }.preferredColorScheme(V3C.scheme)
    }
}
struct NSourceButton: View {
    var title = "D'où ça vient ?"
    var topic: NTopic = .all
    @State private var on = false
    var body: some View { Button { on = true } label: { Label(title, systemImage: "info.circle") }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).padding(.horizontal, 4).sheet(isPresented: $on) { NSourcesSheet(topic: topic) } }
}
