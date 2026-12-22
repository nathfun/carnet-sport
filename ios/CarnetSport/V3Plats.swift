import SwiftUI
import PhotosUI

// MARK: - Plats des membres : créer, publier, découvrir (serveur : /social/dish…, moteur : nutri2.js)

struct PItem: Codable, Hashable { var id: String?; var n: String; var g: Double }
struct Plat: Decodable, Identifiable, Hashable {
    var id: String; var srv: String?; var u: String?; var by: String?; var mine: Bool?; var vis: String?; var n: String; var ph: String?
    var min, por, kcal, p, g, l, w: Double?
    var when: [String]?; var items: [PItem]?; var steps: [String]?; var likes: Int?; var liked: Bool?; var hidden: Bool?
    /// Identifiant sur le serveur (vide pour un plat gardé pour soi).
    var remote: String { srv ?? (likes != nil ? id : "") }
    var dict: [String: Any] {
        ["id": srv == nil && likes != nil ? "" : id, "srv": remote, "u": u ?? "", "by": by ?? "", "mine": mine ?? false, "vis": vis ?? "me", "n": n, "ph": ph ?? "", "min": min ?? 0, "por": por ?? 1, "kcal": kcal ?? 0, "p": p ?? 0, "g": g ?? 0, "l": l ?? 0, "w": w ?? 0,
         "when": when ?? [], "items": (items ?? []).map { ["id": $0.id ?? "", "n": $0.n, "g": $0.g] as [String: Any] }, "steps": steps ?? []]
    }
}
struct PlatCard: Decodable, Identifiable, Hashable { let id, u, by, n: String; let kcal, p, min: Double; let ph: String; var likes: Int }
struct PlatFeed: Decodable { let list: [PlatCard]; let more: Bool; var next: Int? }
struct PlatBox: Decodable { let list: [Plat] }
struct PlatRes: Decodable { var plat: Plat?; var err: String? }
struct PlatCalc: Decodable, Equatable { let kcal, p, g, l, w: Double }

struct V3PlatsPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var tab = 0
    @State private var q = ""
    @State private var when = ""
    @State private var fresh = false
    @State private var feed: [PlatCard]?
    @State private var next = 0
    @State private var more = false
    @State private var mine: [Plat] = []
    @State private var err = ""
    @State private var create = false
    @State private var open: Plat?
    @State private var openCard: PlatCard?
    @State private var stamp = 0
    private let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible())]
    var body: some View {
        V3Page(title: "Plats des membres") {
            V3Segment(options: ["Découvrir", "Amis", "Mes plats"], selected: $tab)
            if tab == 0 {
                HStack { Image(systemName: "magnifyingglass").foregroundStyle(.secondary); TextField("Chercher un plat", text: $q).submitLabel(.search) }.padding(.horizontal, 14).frame(height: 44).v3Glass(Capsule())
                V3Pills(options: [("", "Tous")] + NutC.meals, selected: when) { when = $0 }
                HStack { Text(fresh ? "Les plus récents" : "Les plus aimés en ce moment").font(.footnote).foregroundStyle(.secondary); Spacer(); Button(fresh ? "Voir les plus aimés" : "Voir les récents") { fresh.toggle() }.font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft) }.padding(.horizontal, 4)
            }
            if tab == 2 { own } else { grid }
            if !err.isEmpty { VStack(spacing: 10) { Text(err).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center); Button("Réessayer") { stamp += 1 }.foregroundStyle(V3C.accentSoft) }.frame(maxWidth: .infinity).padding(.vertical, 12) }
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { create = true } label: { Image(systemName: "plus") }.accessibilityLabel("Créer un plat") } }
        .task(id: "\(tab)|\(q)|\(when)|\(fresh)|\(stamp)|\(nut.rev)") {
            if tab == 0, !q.isEmpty { try? await Task.sleep(nanoseconds: 350_000_000); if Task.isCancelled { return } }
            await load(reset: true)
        }
        .sheet(isPresented: $create) { PlatEditor(plat: nil) { stamp += 1; tab = 2 } }
        .sheet(item: $open) { p in PlatSheet(start: p, card: nil) { stamp += 1 } }
        .sheet(item: $openCard) { c in PlatSheet(start: nil, card: c) { stamp += 1 } }
    }
    @ViewBuilder var grid: some View {
        if let feed {
            if feed.isEmpty {
                VStack(spacing: 12) {
                    Text("🍽️").font(.system(size: 40))
                    Text(tab == 1 ? "Tes amis n'ont pas encore partagé de plat." : q.isEmpty && when.isEmpty ? "Aucun plat pour l'instant. Publie le premier !" : "Aucun plat trouvé.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button("Créer un plat") { create = true }.buttonStyle(V3PrimaryStyle(height: 48))
                }.frame(maxWidth: .infinity).padding(24).v3Card()
            }
            LazyVGrid(columns: cols, spacing: 12) {
                ForEach(feed) { c in Button { openCard = c } label: { tile(n: c.n, u: c.u, ph: c.ph, dish: c.id, kcal: c.kcal, p: c.p, sub: "@\(c.u)", likes: c.likes) }.buttonStyle(V3PressStyle()) }
            }
            if more { Button("Voir plus") { Task { await load(reset: false) } }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity).frame(height: 48).v3Card(24) }
        } else if err.isEmpty { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
    }
    @ViewBuilder var own: some View {
        Button { create = true } label: { Label("Créer un plat", systemImage: "plus") }.buttonStyle(V3PrimaryStyle(height: 50))
        if mine.isEmpty { Text("Crée tes plats ou enregistre ceux des autres : ils restent ici, même sans réseau.").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(24).v3Card() }
        LazyVGrid(columns: cols, spacing: 12) {
            ForEach(mine) { p in
                Button { open = p } label: { tile(n: p.n, u: (p.u ?? "").isEmpty ? me : p.u!, ph: p.ph ?? "", dish: p.remote, kcal: p.kcal ?? 0, p: p.p ?? 0, sub: p.mine == true ? (p.vis == "public" ? "🌍 Tout le monde" : p.vis == "friends" ? "👥 Mes amis" : "🔒 Pour moi") : "de \(p.by ?? "")", likes: nil) }.buttonStyle(V3PressStyle())
            }
        }
    }
    private var me: String { V3Store.shared.data?.user.handle ?? "" }
    func tile(n: String, u: String, ph: String, dish: String, kcal: Double, p: Double, sub: String, likes: Int?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PlatImage(u: u, ph: ph, dish: dish).frame(height: 120).frame(maxWidth: .infinity)
                .overlay(alignment: .bottomTrailing) { if let likes, likes > 0 { Label("\(likes)", systemImage: "heart.fill").font(.caption.weight(.bold)).foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 4).background(.black.opacity(0.55), in: Capsule()).padding(8) } }
            VStack(alignment: .leading, spacing: 3) {
                Text(n).font(.system(size: 15, weight: .semibold)).foregroundStyle(V3C.ink).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)
                Text(nut.hide ? "\(Fmt.num(p, 0)) g de protéines" : "\(Fmt.num(kcal, 0)) kcal · \(Fmt.num(p, 0)) g prot.").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }.padding(11)
        }.background(V3C.card).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    func load(reset: Bool) async {
        if tab == 2 { mine = (await nut.get(PlatBox.self, "plats"))?.list ?? []; err = ""; return }
        if reset { feed = nil; next = 0 }; err = ""
        var c = URLComponents(); c.queryItems = [URLQueryItem(name: "scope", value: tab == 1 ? "friends" : "all"), URLQueryItem(name: "q", value: q), URLQueryItem(name: "when", value: when), URLQueryItem(name: "sort", value: fresh ? "new" : "top"), URLQueryItem(name: "off", value: "\(next)")]
        do {
            let r = try await Social.shared.get(PlatFeed.self, "/social/dishes?" + (c.percentEncodedQuery ?? "")); if Task.isCancelled { return }
            let had = Set((feed ?? []).map(\.id)); feed = (feed ?? []) + r.list.filter { !had.contains($0.id) }; more = r.more; next = r.next ?? 0
        } catch { if !Task.isCancelled { err = error.localizedDescription } }
    }
}

/// Photo d'un plat, ou un fond doux s'il n'en a pas.
struct PlatImage: View {
    let u: String
    let ph: String
    var dish = ""
    var body: some View {
        if ph.isEmpty { ZStack { Rectangle().fill(V3C.accentGradient).opacity(0.35); Text("🍽️").font(.system(size: 38)) } } else { SPhotoView(u: u, id: ph, dish: dish) }
    }
}

// MARK: - Fiche d'un plat

struct PlatSheet: View {
    let start: Plat?
    let card: PlatCard?
    let changed: () -> Void
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var d: Plat?
    @State private var meal = NutC.mealNow()
    @State private var q = 1.0
    @State private var saved = false
    @State private var warn: [String] = []
    @State private var err = ""
    @State private var busy = false
    @State private var report: SReportTarget?
    @State private var edit = false
    @State private var ask = false
    private var me: String { V3Store.shared.data?.user.handle ?? "" }
    var body: some View {
        NavigationStack {
            ScrollView {
                if let d { content(d) } else if !err.isEmpty { Text(err).foregroundStyle(.secondary).padding(40) } else { ProgressView().padding(60) }
            }.background(V3Background())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { menu }
            }
        }
        .preferredColorScheme(V3C.scheme).task { await load() }
        .sheet(item: $report) { SReportSheet(t: $0) }
        .sheet(isPresented: $edit) { PlatEditor(plat: d) { changed(); dismiss() } }
        .confirmationDialog("Supprimer ce plat ? Il disparaîtra aussi pour les autres.", isPresented: $ask, titleVisibility: .visible) { Button("Supprimer", role: .destructive) { remove() } }
    }
    @ViewBuilder var menu: some View {
        if let d {
            Menu {
                if d.mine == true { Button { edit = true } label: { Label("Modifier", systemImage: "pencil") }; Button(role: .destructive) { ask = true } label: { Label("Supprimer", systemImage: "trash") } }
                else {
                    if saved { Button { unsave() } label: { Label("Retirer de mes plats", systemImage: "bookmark.slash") } }
                    if !d.remote.isEmpty { Button { report = SReportTarget(u: d.u ?? "", name: d.by ?? "", type: "dish", owner: d.u ?? "", id: d.remote, cid: "") } label: { Label("Signaler", systemImage: "flag") } }
                }
            } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("Options du plat")
        }
    }
    func content(_ d: Plat) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            PlatImage(u: (d.u ?? "").isEmpty ? me : d.u!, ph: d.ph ?? "", dish: d.remote).frame(height: 240).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(d.n).font(.system(size: 26, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                Text([d.mine == true ? "Ton plat" : "Par \(d.by ?? "") · @\(d.u ?? "")", (d.min ?? 0) > 0 ? "\(Int(d.min!)) min" : ""].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
            }
            if d.hidden == true { note("eye.slash.fill", "Masqué après plusieurs signalements, en attendant une vérification.") }
            if !warn.isEmpty { note("exclamationmark.triangle.fill", "Ne correspond pas à tes goûts ou à ton régime : \(warn.joined(separator: ", ").lowercased()).") }
            HStack(spacing: 10) {
                if !nut.hide { V3Tile(emoji: "🔥", value: Fmt.num((d.kcal ?? 0) * q, 0), unit: " kcal", label: "ta part") }
                V3Tile(emoji: "💪", value: Fmt.num((d.p ?? 0) * q, 0), unit: " g", label: "protéines")
            }
            NMacroText(p: (d.p ?? 0) * q, g: (d.g ?? 0) * q, l: (d.l ?? 0) * q)
            HStack(spacing: 10) {
                if d.mine != true, !d.remote.isEmpty, d.likes != nil {
                    Button { like() } label: { Label("\(d.likes ?? 0)", systemImage: d.liked == true ? "heart.fill" : "heart").frame(maxWidth: .infinity).frame(height: 46) }
                        .buttonStyle(.plain).font(.subheadline.weight(.semibold)).foregroundStyle(d.liked == true ? V3C.accentSoft : V3C.ink).background(V3C.fill, in: Capsule()).accessibilityLabel(d.liked == true ? "Je n'aime plus" : "J'aime")
                }
                if d.mine != true { Button { save() } label: { Label(saved ? "Enregistré" : "Enregistrer", systemImage: saved ? "bookmark.fill" : "bookmark").frame(maxWidth: .infinity).frame(height: 46) }.buttonStyle(.plain).font(.subheadline.weight(.semibold)).foregroundStyle(saved ? V3C.accentSoft : V3C.ink).background(V3C.fill, in: Capsule()).disabled(saved) }
            }
            HStack { Text("Ingrédients").font(.headline); Spacer(); Text((d.por ?? 1) > 1 ? "pour \(Int(d.por!)) parts" : "pour 1 part").font(.footnote).foregroundStyle(.secondary) }
            V3Group { ForEach(Array((d.items ?? []).enumerated()), id: \.offset) { i, x in if i > 0 { V3Divider() }; HStack { Text(x.n); Spacer(); Text("\(Fmt.num(x.g, 0)) g").v3Rounded(16) }.padding(.horizontal, 16).frame(minHeight: 48) } }
            if let s = d.steps, !s.isEmpty {
                Text("Préparation").font(.headline)
                ForEach(Array(s.enumerated()), id: \.offset) { i, t in HStack(alignment: .top, spacing: 12) { Text("\(i + 1)").v3Rounded(15, .bold).foregroundStyle(.white).frame(width: 28, height: 28).background(V3C.accent, in: Circle()); Text(t).fixedSize(horizontal: false, vertical: true).padding(.top, 3) } }
            }
            V3Pills(options: NutC.meals, selected: meal) { meal = $0 }
            Stepper(value: $q, in: 0.5...4, step: 0.5) { Text("\(Fmt.num(q)) part\(q > 1 ? "s" : "")").v3Rounded(17) }.padding(.horizontal, 16).frame(height: 54).v3Card(20)
            Button("J'ai mangé ça") { eat() }.buttonStyle(V3PrimaryStyle(height: 52)).disabled(busy)
            if d.mine != true { Text("Recette écrite par un membre : les valeurs sont une estimation. En cas d'allergie, vérifie chaque ingrédient.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            if !err.isEmpty { Text(err).font(.footnote).foregroundStyle(.red) }
        }.padding(18).padding(.bottom, 30)
    }
    func note(_ s: String, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 10) { Image(systemName: s).foregroundStyle(NutC.mid); Text(t).font(.subheadline).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }.padding(14).v3Card(18)
    }
    func load() async {
        let local = (await nut.get(PlatBox.self, "plats"))?.list ?? []
        if let start { d = start; saved = start.mine != true }
        let rid = card?.id ?? start?.remote ?? ""
        if !rid.isEmpty {
            saved = local.contains { $0.srv == rid && $0.mine != true }
            do {
                var r = try await Social.shared.get(Plat.self, "/social/dish/\(rid)")
                if r.mine == true, let l = local.first(where: { $0.srv == rid }) { r.items = l.items; r.srv = rid; r.id = l.id }   // garde les liens vers mes aliments
                d = r
            } catch { if d == nil { err = error.localizedDescription } }
        }
        if let d, let w = await nut.get(WarnBox.self, "platcheck", ["names": (d.items ?? []).map(\.n)]) { warn = w.list }
    }
    struct WarnBox: Decodable { let list: [String] }
    func like() {
        guard let x = d else { return }; UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        struct L: Decodable { let likes: Int; let liked: Bool }
        Task { do { let r = try await Social.shared.get(L.self, "/social/dishlike", "POST", ["id": x.remote]); d?.likes = r.likes; d?.liked = r.liked; changed() } catch { err = error.localizedDescription } }
    }
    func save() { guard var x = d else { return }; if x.srv == nil { x.srv = x.id }; Task { if let r = await nut.get(PlatRes.self, "platsave", ["d": x.dict]), r.err == nil { withAnimation { saved = true }; nut.rev += 1; UINotificationFeedbackGenerator().notificationOccurred(.success) } } }
    func unsave() { guard let x = d else { return }; Task { await nut.act("platdel", ["srv": x.remote]); changed(); dismiss() } }
    func eat() { guard let x = d else { return }; busy = true; Task { await nut.act("plateat", ["d": x.dict, "meal": meal, "q": q]); UINotificationFeedbackGenerator().notificationOccurred(.success); dismiss() } }
    func remove() {
        guard let x = d else { return }
        Task {
            do {
                if !x.remote.isEmpty { _ = try await Social.shared.call("/social/dishdel", "POST", ["id": x.remote]) } else if let p = x.ph, !p.isEmpty { _ = try? await Social.shared.call("/social/photodel", "POST", ["id": p]) }
                await nut.act("platdel", ["id": x.id, "srv": x.remote]); changed(); dismiss()
            } catch { err = error.localizedDescription }
        }
    }
}

// MARK: - Créer ou modifier un plat

struct PlatEditor: View {
    let plat: Plat?
    let done: () -> Void
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var n = ""
    @State private var ph = ""
    @State private var items: [PItem] = []
    @State private var steps: [String] = [""]
    @State private var por = 1
    @State private var min = 20
    @State private var when: Set<String> = ["midi", "soir"]
    @State private var vis = "public"
    @State private var rights = false
    @State private var calc: PlatCalc?
    @State private var pick: PhotosPickerItem?
    @State private var adding = false
    @State private var busy = false
    @State private var err = ""
    @State private var ready = false
    private var me: String { V3Store.shared.data?.user.handle ?? "" }
    private var needRights: Bool { !ph.isEmpty && vis == "public" }
    private var can: Bool { !busy && n.trimmingCharacters(in: .whitespaces).count >= 3 && !items.isEmpty && !when.isEmpty && (!needRights || rights) }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    photo
                    TextField("Nom du plat", text: $n).font(.system(size: 19, weight: .bold)).padding(.horizontal, 16).frame(height: 56).v3Card(20)
                    ingredients
                    if let c = calc, !items.isEmpty { VStack(alignment: .leading, spacing: 6) { Text(nut.hide ? "Une part" : "Une part : \(Fmt.num(c.kcal, 0)) kcal").font(.headline); NMacroText(p: c.p, g: c.g, l: c.l); Text("Calculé depuis tes ingrédients.").font(.footnote).foregroundStyle(.secondary) }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(20) }
                    V3Group {
                        Stepper("\(por) part\(por > 1 ? "s" : "")", value: $por, in: 1...12).padding(.horizontal, 16).frame(height: 52); V3Divider()
                        Stepper("\(min) minutes", value: $min, in: 5...180, step: 5).padding(.horizontal, 16).frame(height: 52)
                    }
                    V3Header("Pour quel repas ?")
                    V3Flow(spacing: 8) { ForEach(NutC.meals, id: \.0) { m in chip(m.1, when.contains(m.0)) { if when.contains(m.0) { when.remove(m.0) } else { when.insert(m.0) } } } }
                    prep
                    share
                    if !err.isEmpty { Text(err).font(.footnote).foregroundStyle(.red) }
                    Button(vis == "me" ? "Enregistrer" : "Publier") { save() }.buttonStyle(V3PrimaryStyle(height: 54)).disabled(!can).opacity(can ? 1 : 0.5)
                }.padding(16).padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively).background(V3Background())
            .navigationTitle(plat == nil ? "Nouveau plat" : "Modifier").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { cancel() } } }
        }
        .preferredColorScheme(V3C.scheme).interactiveDismissDisabled(busy || !items.isEmpty)
        .onAppear(perform: fill)
        .onChange(of: pick) { _, v in if let v { upload(v) } }
        .task(id: "\(items.hashValue)-\(por)") { calc = await nut.get(PlatCalc.self, "platcalc", ["items": items.map { ["id": $0.id ?? "", "g": $0.g] as [String: Any] }, "por": por]) }
        .sheet(isPresented: $adding) { PlatAddItem { items.append($0) } }
    }
    var photo: some View {
        PhotosPicker(selection: $pick, matching: .images) {
            Group {
                if ph.isEmpty { VStack(spacing: 8) { if busy { ProgressView() } else { Image(systemName: "camera.fill").font(.system(size: 28)) }; Text("Ajouter une photo").font(.subheadline.weight(.semibold)) }.foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity).frame(height: 170).background(V3C.fill) }
                else { SPhotoView(u: me, id: ph).frame(height: 220).overlay(alignment: .bottomTrailing) { Text("Changer").font(.footnote.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 7).background(.black.opacity(0.55), in: Capsule()).padding(12) } }
            }.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }.buttonStyle(.plain).disabled(busy)
    }
    @ViewBuilder var ingredients: some View {
        V3Header("Ingrédients, pour toute la recette")
        V3Group {
            ForEach(Array(items.enumerated()), id: \.offset) { i, x in
                HStack(spacing: 10) {
                    Text(x.n).lineLimit(2)
                    Spacer(minLength: 4)
                    TextField("g", value: Binding(get: { i < items.count ? items[i].g : 0 }, set: { if i < items.count { items[i].g = $0 } }), format: .number.precision(.fractionLength(0))).keyboardType(.numberPad).multilineTextAlignment(.trailing).v3Rounded(17).frame(width: 64)
                    Text("g").foregroundStyle(.secondary)
                    Button { if i < items.count { items.remove(at: i) } } label: { Image(systemName: "minus.circle.fill").foregroundStyle(.secondary).frame(width: 36, height: 44) }.buttonStyle(.plain).accessibilityLabel("Retirer \(x.n)")
                }.padding(.leading, 16).padding(.trailing, 8).frame(minHeight: 52)
                V3Divider()
            }
            Button { adding = true } label: { Label("Ajouter un ingrédient", systemImage: "plus").foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 52) }
        }
    }
    @ViewBuilder var prep: some View {
        V3Header("Préparation")
        V3Group {
            ForEach(steps.indices, id: \.self) { i in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(i + 1)").v3Rounded(15, .bold).foregroundStyle(V3C.accentSoft).frame(width: 22).padding(.top, 2)
                    TextField("Une étape", text: Binding(get: { i < steps.count ? steps[i] : "" }, set: { if i < steps.count { steps[i] = $0 } }), axis: .vertical).lineLimit(1...5)
                    if steps.count > 1 { Button { if i < steps.count { steps.remove(at: i) } } label: { Image(systemName: "minus.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain).accessibilityLabel("Retirer l'étape \(i + 1)") }
                }.padding(14)
                V3Divider()
            }
            if steps.count < 15 { Button { steps.append("") } label: { Label("Ajouter une étape", systemImage: "plus").foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 52) } }
        }
    }
    @ViewBuilder var share: some View {
        V3Header("Qui peut le voir ?")
        V3Group {
            opt("public", "🌍", "Tout le monde", "Il rejoint la base commune, avec ton pseudo"); V3Divider(inset: 58)
            opt("friends", "👥", "Mes amis", ""); V3Divider(inset: 58)
            opt("me", "🔒", "Moi seulement", "")
        }
        if needRights {
            Toggle(isOn: $rights) { VStack(alignment: .leading, spacing: 2) { Text("J'ai le droit d'utiliser cette photo").font(.system(size: 16, weight: .semibold)); Text("Je l'ai prise, ou elle est libre de droits.").font(.footnote).foregroundStyle(.secondary) } }.tint(V3C.accent).padding(16).v3Card(20)
        }
    }
    func opt(_ k: String, _ e: String, _ t: String, _ s: String) -> some View {
        Button { UISelectionFeedbackGenerator().selectionChanged(); withAnimation { vis = k } } label: {
            HStack(spacing: 12) { Text(e).font(.system(size: 22)).frame(width: 30); VStack(alignment: .leading, spacing: 1) { Text(t).foregroundStyle(V3C.ink); if !s.isEmpty { Text(s).font(.footnote).foregroundStyle(.secondary) } }; Spacer(); Image(systemName: vis == k ? "checkmark.circle.fill" : "circle").foregroundStyle(vis == k ? V3C.accent : Color.secondary) }.padding(.horizontal, 16).frame(minHeight: 54).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(vis == k ? .isSelected : [])
    }
    func chip(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button { UISelectionFeedbackGenerator().selectionChanged(); f() } label: { Text(t).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36).foregroundStyle(on ? Color.white : V3C.ink).background(Capsule().fill(on ? V3C.accent : V3C.fill)) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    func fill() {
        guard !ready else { return }; ready = true
        guard let p = plat else { return }
        n = p.n; ph = p.ph ?? ""; items = p.items ?? []; steps = (p.steps ?? []).isEmpty ? [""] : p.steps!; por = max(1, Int(p.por ?? 1)); min = max(5, Int(p.min ?? 20)); when = Set(p.when ?? []); vis = p.vis ?? "me"; rights = !ph.isEmpty
    }
    func upload(_ v: PhotosPickerItem) {
        busy = true; err = ""
        Task { @MainActor in
            do {
                guard let d = try await v.loadTransferable(type: Data.self), let im = UIImage(data: d) else { throw Social.Err(msg: "Impossible de lire cette photo.") }
                let new = try await SPhotos.shared.upload(im, as: me); dropNew(); withAnimation { ph = new }; rights = false
            } catch { err = error.localizedDescription }
            pick = nil; busy = false
        }
    }
    /// Une photo envoyée puis abandonnée ne reste pas sur le serveur.
    func dropNew() { let p = ph; if !p.isEmpty, p != plat?.ph { Task { _ = try? await Social.shared.call("/social/photodel", "POST", ["id": p]) } } }
    func cancel() { dropNew(); dismiss() }
    func save() {
        busy = true; err = ""
        Task { @MainActor in
            defer { busy = false }
            do {
                let old = plat?.remote ?? "", st = steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                guard let c = await nut.get(PlatCalc.self, "platcalc", ["items": items.map { ["id": $0.id ?? "", "g": $0.g] as [String: Any] }, "por": por]) else { throw Social.Err(msg: "Le calcul n'a pas marché. Réessaie.") }
                // plat repris d'un autre appareil sans lien vers mes aliments : on garde ses valeurs
                let known = c.kcal > 0
                let v: [Double] = known ? [c.kcal, c.p, c.g, c.l, c.w] : [plat?.kcal ?? 0, plat?.p ?? 0, plat?.g ?? 0, plat?.l ?? 0, plat?.w ?? 0]
                let its: [[String: Any]] = items.filter { $0.g > 0 }.map { ["id": $0.id ?? "", "n": $0.n, "g": $0.g] }
                var b: [String: Any] = ["n": n, "ph": ph, "min": min, "por": por, "when": Array(when), "vis": vis, "steps": st, "mine": true, "u": me, "items": its]
                for (k, x) in zip(["kcal", "p", "g", "l", "w"], v) { b[k] = x }
                var srv = ""
                if vis != "me" {
                    var s = b; s["rights"] = rights; if !old.isEmpty { s["id"] = old }
                    srv = try await Social.shared.get(Plat.self, "/social/dish", "POST", s).id
                } else if !old.isEmpty {
                    // repassé en privé : on renvoie d'abord la photo, car le retrait du plat partagé l'efface
                    if !ph.isEmpty { if let im = SPhotos.shared.image(me, ph) { b["ph"] = try await SPhotos.shared.upload(im, as: me) } else { b["ph"] = "" } }
                    _ = try await Social.shared.call("/social/dishdel", "POST", ["id": old])
                }
                b["srv"] = srv; if let i = plat?.id, i != old { b["id"] = i }
                if let r = await nut.get(PlatRes.self, "platsave", ["d": b]), let e = r.err { throw Social.Err(msg: e) }
                nut.rev += 1; UINotificationFeedbackGenerator().notificationOccurred(.success); done(); dismiss()
            } catch { err = error.localizedDescription }
        }
    }
}

struct PlatAddItem: View {
    let add: (PItem) -> Void
    struct Box: Decodable { let list: [NutFood] }
    @Environment(\.dismiss) private var dismiss
    @State private var q = ""
    @State private var list: [NutFood] = []
    @State private var sel: NutFood?
    @State private var g = 100.0
    @FocusState private var focus: Bool
    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack { Image(systemName: "magnifyingglass").foregroundStyle(.secondary); TextField("Riz, poulet, tomate…", text: $q).focused($focus) }.padding(.horizontal, 14).frame(height: 46).v3Glass(Capsule()).padding(.horizontal, 16)
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(list) { f in
                            Button { sel = f; g = f.pg > 0 ? f.pg : 100 } label: { HStack(spacing: 12) { Text(f.e).font(.system(size: 22)); VStack(alignment: .leading, spacing: 1) { Text(f.n).foregroundStyle(V3C.ink).multilineTextAlignment(.leading); Text("\(Fmt.num(f.kcal, 0)) kcal pour 100 g").font(.footnote).foregroundStyle(.secondary) }; Spacer() }.padding(.horizontal, 16).frame(minHeight: 54).contentShape(Rectangle()) }.buttonStyle(.plain)
                            V3Divider(inset: 54)
                        }
                    }.v3Card().padding(16)
                }
            }
            .padding(.top, 10).background(V3Background())
            .navigationTitle("Ajouter un ingrédient").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } }
        }
        .preferredColorScheme(V3C.scheme).onAppear { focus = true }
        .task(id: q) { try? await Task.sleep(nanoseconds: 120_000_000); if Task.isCancelled { return }; list = (await Nut.shared.get(Box.self, "search", ["q": q]))?.list ?? [] }
        .alert(sel?.n ?? "", isPresented: Binding(get: { sel != nil }, set: { if !$0 { sel = nil } })) {
            TextField("Quantité en grammes", value: $g, format: .number.precision(.fractionLength(0))).keyboardType(.numberPad)
            Button("Annuler", role: .cancel) { sel = nil }
            Button("Ajouter") { if let f = sel, g > 0 { add(PItem(id: f.id, n: f.n, g: Swift.min(g, 5000))); dismiss() } }
        } message: { Text("Quantité en grammes, pour toute la recette") }
    }
}
