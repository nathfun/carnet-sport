import SwiftUI
import Charts

// MARK: - Objectif et calories

struct NutGoal: Decodable {
    let kcal, p, g, l, tdee, bmr, rate, max: Double
    let measured, floored, follow, hide: Bool
    let goal, asked, block: String
    let w, h: Double; let age: Int; let sex: String
    struct Alt: Decodable { let kcal, rate: Double; let block: String }
    struct Pt: Decodable { let t, kg: Double }
    let alts: [String: Alt]; let past, plan: [Pt]
}

/// Curseur du rythme : n'enregistre qu'au moment où on le lâche.
struct NRate: View {
    let value: Double, max: Double
    let done: (Double) -> Void
    @State private var v = 0.25
    var body: some View {
        Slider(value: $v, in: 0.1...max, step: 0.05) { editing in if !editing { done(v) } }.tint(V3C.accent).onAppear { v = value }.onChange(of: value) { _, x in v = x }.accessibilityLabel("Rythme en kilos par semaine")
    }
}

// MARK: - Bilan de la semaine

struct NutReview: Decodable {
    struct Day: Decodable { let t, kcal: Double }
    struct P: Decodable { let d, kg: Double }
    let from, to, avg, cur, rate, delta, tdee, sug: Double
    let days, needDays, weights, needWeights, span: Int
    let ready, hide, applied: Bool
    let goal: String; let week: [Day]; let pts: [P]; let line: [P]
}

struct V3NutReviewPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var r: NutReview?
    @State private var busy = false
    var body: some View {
        V3Page(title: "Bilan") {
            if let r { content(r) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 240) }
        }.task(id: nut.rev) { r = await nut.get(NutReview.self, "review") }
    }
    func title(_ r: NutReview) -> String {
        if !r.ready { return "Encore quelques jours de données" }
        let want = r.goal == "prise" ? r.rate : r.goal == "seche" ? -r.rate : 0, gap = r.delta - want
        if abs(gap) < 0.12 { return "Pile dans ton objectif" }
        switch r.goal {
        case "prise": return gap < 0 ? "Tu prends un peu moins vite que prévu" : "Tu prends un peu plus vite que prévu"
        case "seche": return gap > 0 ? "Tu perds un peu moins vite que prévu" : "Tu perds un peu plus vite que prévu"
        default: return gap < 0 ? "Ton poids descend un peu" : "Ton poids monte un peu"
        }
    }
    @ViewBuilder func content(_ r: NutReview) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(NutC.date(r.from, "d MMM")) au \(NutC.date(r.to, "d MMMM"))").font(.subheadline).foregroundStyle(.secondary)
            Text(title(r)).font(.title.weight(.bold))
        }
        if !r.ready {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pour calculer ta vraie dépense, il faut comparer ce que tu manges et ton poids sur environ deux semaines.").font(.subheadline).foregroundStyle(.secondary)
                need("Jours notés", r.days, r.needDays); need("Pesées en 3 semaines", r.weights, r.needWeights)
                Text("Pèse-toi le matin, à jeun, deux ou trois fois par semaine. Les pesées de ta balance arrivent toutes seules si elle est reliée à Apple Santé. Pas besoin de le faire tous les jours.").font(.footnote).foregroundStyle(.secondary)
            }.padding(18).v3Card()
        }
        if r.pts.count >= 2 { weight(r) }
        if !r.hide { eaten(r) }
        if r.ready { advice(r) }
        NSourceButton(title: "Comment on calcule ta dépense", topic: .review)
        NutStatsSection()
    }
    func need(_ n: String, _ v: Int, _ m: Int) -> some View {
        VStack(spacing: 6) { HStack { Text(n).font(.subheadline.weight(.semibold)); Spacer(); Text("\(min(v, m)) / \(m)").v3Rounded(15) }; NBar(v: Double(v), max: Double(m), color: v >= m ? NutC.good : V3C.accent) }
    }
    func weight(_ r: NutReview) -> some View {
        let all = (r.pts + r.line).map(\.kg), lo = (all.min() ?? 0) - 0.4, hi = (all.max() ?? 1) + 0.4
        return VStack(alignment: .leading, spacing: 10) {
            HStack { Text("Tendance du poids").font(.headline); Spacer(); if r.line.count == 2 { Text("\(r.delta >= 0 ? "+" : "−") \(Fmt.num(abs(r.delta), 2)) kg / sem.").v3Rounded(16, .bold).foregroundStyle(V3C.accentSoft) } }
            Chart {
                ForEach(Array(r.pts.enumerated()), id: \.offset) { _, p in PointMark(x: .value("Jour", p.d), y: .value("Poids", p.kg)).foregroundStyle(Color.secondary.opacity(0.6)).symbolSize(40) }
                ForEach(Array(r.line.enumerated()), id: \.offset) { _, p in LineMark(x: .value("Jour", p.d), y: .value("Poids", p.kg)).foregroundStyle(V3C.accent).lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round)) }
            }.chartYScale(domain: lo...hi).chartXAxis(.hidden).frame(height: 150)
            Text("Les points bougent avec l'eau et le sel. Seule la ligne compte.").font(.footnote).foregroundStyle(.secondary)
        }.padding(18).v3Card()
    }
    func eaten(_ r: NutReview) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) { Text("Tu as mangé").font(.subheadline).foregroundStyle(.secondary); Text(r.avg > 0 ? Fmt.num(r.avg, 0) : "–").v3Rounded(26, .bold); Text("kcal par jour noté").font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading).padding(16)
            Rectangle().fill(V3C.line).frame(width: 0.5).padding(.vertical, 12)
            VStack(alignment: .leading, spacing: 2) { Text("Tu as dépensé").font(.subheadline).foregroundStyle(.secondary); Text(r.ready ? "≈ " + Fmt.num(r.tdee, 0) : "–").v3Rounded(26, .bold); Text("kcal par jour").font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading).padding(16)
        }.v3Card()
    }
    @ViewBuilder func advice(_ r: NutReview) -> some View {
        let up = r.sug > r.cur, gap = abs(r.sug - r.cur)
        VStack(alignment: .leading, spacing: 8) {
            if r.applied { Text("Bilan de la semaine fait").font(.title3.weight(.bold)); Text("Continue comme ça, on refait le point dans quelques jours.").font(.subheadline).foregroundStyle(.secondary) }
            else if r.sug == 0 {
                Text("On ne change rien").font(.title3.weight(.bold)); Text("Tes repères collent à ce que ton corps dépense.").font(.subheadline).foregroundStyle(.secondary)
                Button("Parfait") { go(true) }.buttonStyle(V3PrimaryStyle(height: 48)).disabled(busy)
            } else {
                Text(r.hide ? (up ? "On mange un peu plus ?" : "On mange un peu moins ?") : "On passe à \(Fmt.num(r.sug, 0)) kcal ?").font(.title3.weight(.bold))
                Text(r.hide ? (up ? "Une portion de féculents en plus par jour." : "Une petite portion de féculents en moins par jour.") : "\(Fmt.num(gap, 0)) de \(up ? "plus" : "moins") par jour, surtout des glucides. On avance par petits pas : 200 au plus par semaine.").font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button("Appliquer") { go(false) }.buttonStyle(V3PrimaryStyle(height: 48))
                    Button { go(true) } label: { Text("Garder").font(.headline).frame(maxWidth: .infinity).frame(height: 48) }.buttonStyle(.plain).background(V3C.fill, in: Capsule())
                }.padding(.top, 6).disabled(busy)
            }
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    func go(_ keep: Bool) { busy = true; Task { await nut.act("apply", ["keep": keep]); Haptic.note(.success); busy = false } }
}

// MARK: - Autour de la séance

struct NutRecipe: Decodable, Identifiable, Hashable {
    struct It: Decodable, Hashable { let id, n, e: String; let g: Double }
    let i: Int; let n, e: String; let min: Int; let tags: String; let fav: Bool; let why: String; let kcal, p, g, l: Double; let items: [It]; let steps: [String]
    var id: Int { i }
    var dict: [[String: Any]] { items.map { ["id": $0.id, "g": $0.g] } }
}
struct NutAround: Decodable {
    struct Left: Decodable { let kcal, p: Double }
    struct Wk: Decodable { let kg, kcal: Double }
    struct Stall: Decodable { let n: String; let weeks: Int; let kg: Double; let days: Int; let miss, target: Double; let wk: [Wk] }
    let hide, preDone: Bool; let train: NutTrain?; let pre: [NutItem]; let left: Left; let rec: NutRecipe?; let st: Stall?
}

struct V3NutTrainPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var d: NutAround?
    @State private var recipe: NutRecipe?
    var body: some View {
        V3Page(title: "Autour de ta séance") {
            if let d { content(d) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 240) }
        }
        .task(id: nut.rev) { d = await nut.get(NutAround.self, "around") }
        .sheet(item: $recipe) { r in NRecipeSheet(r: r, meal: "soir") }
    }
    @ViewBuilder func content(_ d: NutAround) -> some View {
        if let tr = d.train { timeline(d, tr) }
        else {
            VStack(alignment: .leading, spacing: 6) { Text("Pas de séance aujourd'hui").font(.headline); Text("Les jours de repos comptent autant : garde tes protéines, elles servent à reconstruire le muscle.").font(.subheadline).foregroundStyle(.secondary) }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        }
        V3Header("Ce que tes séances disent")
        if let s = d.st { stall(s) }
        else { VStack(alignment: .leading, spacing: 6) { Text("Rien à signaler").font(.headline); Text("Aucun exercice ne stagne depuis trois semaines. Si ça arrive, on regardera ensemble si ton alimentation peut l'expliquer.").font(.subheadline).foregroundStyle(.secondary) }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card() }
    }
    func timeline(_ d: NutAround, _ tr: NutTrain) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            step("🍌", tr.at > 0 ? "Vers \(NutC.date(tr.at - 5_400_000, "H 'h'"))" : "1 à 2 h avant", "Banane et 2 galettes de riz", d.preDone ? "Tu as mangé avant ta séance" : tr.done ? "Des glucides faciles à digérer, pour la prochaine fois." : "Des glucides faciles à digérer. Si tu as mangé un vrai repas il y a moins de 3 h, pas besoin.", last: false)
            if !d.preDone && !tr.done { Button("Ajouter") { Task { await nut.add(d.pre.map(\.dict), meal: "collation", t: NutC.now) } }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).padding(.leading, 58).padding(.bottom, 14).padding(.top, -8) }
            step("🏋️", trainSub(tr), tr.n, tr.done ? "Bien joué. Pense à boire." : "Pense à boire pendant la séance.", last: d.rec == nil)
            if let r = d.rec {
                step(r.e, "Ensuite", r.n, d.left.p > 5 ? "\(Fmt.num(r.p, 0)) g de protéines sur les \(Fmt.num(d.left.p, 0)) qu'il te reste. Pas besoin de courir : quelques heures après, ça marche aussi." : "Tes protéines du jour sont déjà là. Mange à ta faim.", last: true)
                Button("Voir la recette") { recipe = r }.buttonStyle(V3PrimaryStyle(height: 48)).padding(.top, 16)
            }
        }.padding(18).v3Card()
    }
    func trainSub(_ tr: NutTrain) -> String {
        var a: [String] = []
        if tr.at > 0 { a.append(NutC.date(tr.at, "H 'h' mm")) }; if tr.min > 0 { a.append(Fmt.minutes(tr.min)) }; if tr.sets > 0 { a.append("\(tr.sets) séries") }
        return a.isEmpty ? "Aujourd'hui" : a.joined(separator: " · ")
    }
    func step(_ e: String, _ s: String, _ t: String, _ b: String, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            NEmoji(e: e)
            VStack(alignment: .leading, spacing: 3) { Text(s).font(.footnote).foregroundStyle(.secondary); Text(t).font(.body.weight(.bold)); Text(b).font(.subheadline).foregroundStyle(.secondary) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.padding(.bottom, last ? 0 : 20)
        .background(alignment: .leading) { if !last { Rectangle().fill(V3C.line).frame(width: 2).padding(.top, 50).padding(.bottom, 6).padding(.leading, 21) } }
    }
    func stall(_ s: NutAround.Stall) -> some View {
        let label = s.wk.indices.map { $0 == s.wk.count - 1 ? "cette sem." : "−\(s.wk.count - 1 - $0)" }
        return VStack(alignment: .leading, spacing: 12) {
            Text("\(s.n) : \(Fmt.num(s.kg)) kg depuis \(s.weeks) semaines").font(.title3.weight(.bold))
            Chart { ForEach(Array(s.wk.enumerated()), id: \.offset) { i, w in if w.kg > 0 { LineMark(x: .value("Semaine", label[i]), y: .value("kg", w.kg)).foregroundStyle(V3C.accent).lineStyle(StrokeStyle(lineWidth: 3)); PointMark(x: .value("Semaine", label[i]), y: .value("kg", w.kg)).foregroundStyle(V3C.accent) } } }
                .chartYScale(domain: .automatic(includesZero: false)).chartXScale(domain: label).chartXAxis(.hidden).frame(height: 90).accessibilityLabel("Charge par semaine")
            if !nut.hide && s.days >= 8 {
                Chart {
                    ForEach(Array(s.wk.enumerated()), id: \.offset) { i, w in BarMark(x: .value("Semaine", label[i]), y: .value("kcal", w.kcal), width: .ratio(0.6)).foregroundStyle(NutC.l.opacity(w.kcal < s.target - 100 ? 1 : 0.45)).cornerRadius(5) }
                    RuleMark(y: .value("Repère", s.target)).foregroundStyle(V3C.ink.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                }.chartXScale(domain: label).frame(height: 100).accessibilityLabel("Calories par semaine")
                HStack(spacing: 14) { Label("Charge", systemImage: "circle.fill").foregroundStyle(V3C.accentSoft); Label("Calories", systemImage: "circle.fill").foregroundStyle(NutC.l); Text("┄ Repère").foregroundStyle(.secondary) }.font(.caption.weight(.semibold))
            }
            Text(why(s)).font(.subheadline).foregroundStyle(.secondary)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    func why(_ s: NutAround.Stall) -> String {
        if s.days < 8 { return "Note tes repas quelques jours de plus : on pourra dire si l'alimentation y est pour quelque chose." }
        if s.miss >= 150 { return nut.hide ? "Sur la même période, tu as mangé moins que tes repères. Ce n'est peut-être pas la seule cause, mais c'est une des plus simples à corriger." : "Ces trois dernières semaines, tu as mangé en moyenne \(Fmt.num(s.miss, 0)) kcal de moins que tes repères. Ce n'est peut-être pas la seule cause, mais c'est une des plus simples à corriger." }
        return "Ton alimentation suit tes repères : cherche plutôt du côté du sommeil, du repos ou du programme."
    }
}

// MARK: - Recettes

struct NutRecipes: Decodable { struct Left: Decodable { let kcal, p: Double }; let when: String; let left: Left; let total: Int; let filtered: Bool; let list: [NutRecipe] }

struct V3RecipesPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var when = NutC.mealNow()
    @State private var src = ""
    @State private var tags: Set<String> = []
    @State private var fresh = false
    @State private var q = ""
    @State private var d: MixRes?
    /// Plats des membres : ceux qui ont assez de « j'aime » pour « Tout », ou la page en cours de « Membres » et « Amis ».
    @State private var mem: [PlatCard] = []
    @State private var next = 0
    @State private var more = false
    @State private var err = ""
    @State private var open: NutRecipe?
    @State private var plat: PlatCard?
    @State private var create = false
    @State private var list = false
    @State private var stamp = 0
    static let sources: [(String, String)] = AppMode.solo ? [("", "Tout"), ("f", "❤️ Préférées"), ("mine", "Mes plats")] : [("", "Tout"), ("f", "❤️ Préférées"), ("members", "Membres"), ("friends", "Amis"), ("mine", "Mes plats")]
    private static let noFav: String = AppMode.solo ? "Touche le cœur d'une recette pour la garder ici." : "Touche le cœur d'une recette, ou enregistre le plat d'un membre, pour le garder ici."
    static let tagNames: [(String, String)] = [("r", "15 min ou moins"), ("e", "Pas cher"), ("v", "Végé")]
    /// Nombre de « j'aime » à partir duquel un plat de membre rejoint la liste « Tout ».
    static let minLikes = 3
    var body: some View {
        V3Page(title: "Recettes") {
            if let d, d.left.kcal > 50 { Text(nut.hide ? "\(Fmt.num(d.left.p, 0)) g de protéines à placer aujourd'hui" : "Il te reste \(Fmt.num(d.left.kcal, 0)) kcal et \(Fmt.num(d.left.p, 0)) g de protéines aujourd'hui").font(.subheadline).foregroundStyle(.secondary) }
            HStack(spacing: 10) {
                HStack { Image(systemName: "magnifyingglass").foregroundStyle(.secondary); TextField("Un plat ou un ingrédient", text: $q).submitLabel(.search); if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain).accessibilityLabel("Effacer") } }.padding(.horizontal, 14).frame(height: 44).v3Glass(Capsule())
                filterMenu
            }
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Self.sources, id: \.0) { s in sourceChip(s.0, s.1) } } }.scrollIndicators(.hidden)
            if q.isEmpty && src != "mine" { V3Pills(options: NutC.meals, selected: when) { when = $0 } }
            if src.isEmpty { prefsRow }
            content
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button { list = true } label: { Image(systemName: "checklist") }.accessibilityLabel("Liste de courses") }
            ToolbarItem(placement: .topBarTrailing) { Button { create = true } label: { Image(systemName: "plus") }.accessibilityLabel("Créer un plat") }
        }
        .task(id: "\(when)|\(src)|\(tags.sorted().joined())|\(fresh)|\(q)|\(stamp)|\(nut.rev)") {
            if !q.isEmpty { try? await Task.sleep(nanoseconds: 300_000_000); if Task.isCancelled { return } }
            await load()
        }
        .sheet(item: $open) { r in NRecipeSheet(r: r, meal: when) }
        .sheet(item: $plat) { c in PlatSheet(start: nil, card: c) { stamp += 1 } }
        .sheet(isPresented: $create) { PlatEditor(plat: nil) { src = "mine"; stamp += 1 } }
        .sheet(isPresented: $list) { NShoppingSheet() }
    }
    @ViewBuilder var content: some View {
        if let d {
            if d.list.isEmpty { emptyCard }
            LazyVStack(spacing: 16) {
                ForEach(d.list) { x in
                    if let r = x.r { Button { open = r } label: { card(r) }.buttonStyle(V3PressStyle()) }
                    else if let c = x.c { Button { plat = c } label: { card(c) }.buttonStyle(V3PressStyle()) }
                }
            }
            if more, src == "members" { Button("Voir plus") { Task { await fetch(reset: false); await mix() } }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity).frame(height: 48).v3Card(24) }
            if !err.isEmpty { VStack(spacing: 8) { Text(err).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center); Button("Réessayer") { stamp += 1 }.foregroundStyle(V3C.accentSoft) }.frame(maxWidth: .infinity) }
            if src.isEmpty { Text(AppMode.solo ? "Les portions des recettes sont calculées pour toi." : "Les portions des recettes sont calculées pour toi. Celles des membres sont affichées pour une part.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4) }
        } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
    }
    var emptyCard: some View {
        VStack(spacing: 12) {
            Text(!q.isEmpty ? "Rien trouvé pour « \(q) »." : src == "f" ? Self.noFav : src == "friends" ? "Tes amis n'ont pas encore partagé de plat." : src == "members" ? "Aucun plat de membre ici pour l'instant. Publie le premier !" : src == "mine" ? "Crée ton premier plat : photo, ingrédients, et les calories se calculent toutes seules." : "Aucune recette avec ces filtres.").foregroundStyle(.secondary).multilineTextAlignment(.center)
            if src != "f" { Button("Créer un plat") { create = true }.buttonStyle(V3PrimaryStyle(height: 48)) }
        }.frame(maxWidth: .infinity).padding(24).v3Card()
    }
    var filterMenu: some View {
        Menu {
            Section("Filtres") { ForEach(Self.tagNames, id: \.0) { t in Button { if tags.contains(t.0) { tags.remove(t.0) } else { tags.insert(t.0) } } label: { if tags.contains(t.0) { Label(t.1, systemImage: "checkmark") } else { Text(t.1) } } } }
            if src == "members" { Section("Ordre") { Button { fresh = false } label: { if fresh { Text("Les plus aimés") } else { Label("Les plus aimés", systemImage: "checkmark") } }; Button { fresh = true } label: { if fresh { Label("Les plus récents", systemImage: "checkmark") } else { Text("Les plus récents") } } } }
            if !tags.isEmpty { Button("Retirer les filtres", role: .destructive) { tags = [] } }
        } label: {
            Image(systemName: tags.isEmpty ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(tags.isEmpty ? V3C.ink : V3C.accent).frame(width: 44, height: 44).v3Glass(Circle(), interactive: true)
        }.accessibilityLabel("Filtres")
    }
    var prefsRow: some View {
        NavigationLink(value: V3Route.nutPrefs) {
            HStack(spacing: 10) {
                Image(systemName: "heart.text.square").font(.system(size: 20)).foregroundStyle(V3C.accentSoft)
                Text(d?.filtered == true ? "Triées selon tes goûts" : "Dis-moi ce que tu aimes, je trie pour toi").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink)
                Spacer(); Text("Modifier").font(.footnote).foregroundStyle(.secondary); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }.padding(.horizontal, 16).frame(minHeight: 50).v3Card(20)
        }.buttonStyle(V3PressStyle())
    }
    func sourceChip(_ k: String, _ t: String) -> some View {
        Button { Haptic.select(); withAnimation(.snappy) { src = k; d = nil } } label: {
            Text(t).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36).foregroundStyle(src == k ? Color.white : V3C.ink).background(Capsule().fill(src == k ? V3C.accent : V3C.fill))
        }.buttonStyle(.plain).accessibilityAddTraits(src == k ? .isSelected : [])
    }
    func badge(_ t: String) -> some View { Text(t).font(.footnote.weight(.semibold)).foregroundStyle(.white).lineLimit(1).padding(.horizontal, 11).padding(.vertical, 6).background(.black.opacity(0.6), in: Capsule()).padding(10) }
    func card(_ r: NutRecipe) -> some View {
        VStack(spacing: 0) {
            NDish(i: r.i, height: 160)
                .overlay(alignment: .topTrailing) { if r.fav { heart } }
                .overlay(alignment: .bottomLeading) { if !r.why.isEmpty { badge(r.why) } }
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) { Text(r.n).font(.body.weight(.bold)).foregroundStyle(V3C.ink).multilineTextAlignment(.leading); Spacer(); Text("\(r.min) min").font(.subheadline).foregroundStyle(.secondary) }
                HStack { if !nut.hide { Text("\(Fmt.num(r.kcal, 0)) kcal").v3Rounded(15).foregroundStyle(V3C.ink) }; Spacer(); NMacroText(p: r.p, g: r.g, l: r.l) }
            }.padding(16)
        }.v3Card().clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
    var heart: some View { Image(systemName: "heart.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(.white).frame(width: 34, height: 34).background(V3C.accent, in: Circle()).padding(10) }
    func card(_ c: PlatCard) -> some View {
        let me = V3Store.shared.data?.user.handle ?? "", dish = (c.srv ?? "").isEmpty ? c.id : c.srv!
        return VStack(spacing: 0) {
            PlatImage(u: c.u.isEmpty ? me : c.u, ph: c.ph, dish: dish, art: c.art ?? -1).frame(height: 160).frame(maxWidth: .infinity)
                .overlay(alignment: .topTrailing) { if c.saved == true { heart } else if c.likes > 0 { badge("♥ \(c.likes)") } }
                .overlay(alignment: .bottomLeading) { badge(c.mine == true ? "Ton plat" : "par @\(c.u)") }
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) { Text(c.n).font(.body.weight(.bold)).foregroundStyle(V3C.ink).multilineTextAlignment(.leading); Spacer(); if c.min > 0 { Text("\(Int(c.min)) min").font(.subheadline).foregroundStyle(.secondary) } }
                HStack { if !nut.hide { Text("\(Fmt.num(c.kcal, 0)) kcal").v3Rounded(15).foregroundStyle(V3C.ink) }; Spacer(); Text("P \(Fmt.num(c.p, 0)) g").v3Rounded(14).foregroundStyle(NutC.p) }
                if let w = c.warn, !w.isEmpty, c.mine != true { Label("Contient : \(w.joined(separator: ", ").lowercased())", systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(NutC.mid).lineLimit(1) }
            }.padding(16)
        }.v3Card().clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
    func mix() async {
        let a: [String: Any] = ["when": when, "src": src == "friends" ? "members" : src, "tag": tags.sorted().joined(), "q": q, "members": mem.map(\.dict)]
        if let v = await nut.get(MixRes.self, "mix", a), !Task.isCancelled { d = v }
    }
    func load() async {
        if AppMode.solo { mem = []; await mix(); return }   // seulement les recettes de l'app et les tiennes
        err = ""; let social = src == "members" || src == "friends"
        // les recettes de l'app s'affichent tout de suite, même sans réseau ; les plats des membres s'ajoutent ensuite
        if !social { if src != "" { mem = [] }; await mix(); if src != "" { return } }
        await fetch(reset: true); if Task.isCancelled { return }; await mix()
    }
    func fetch(reset: Bool) async {
        if reset { next = 0 }
        var c = URLComponents(); c.queryItems = [URLQueryItem(name: "scope", value: src == "friends" ? "friends" : "all"), URLQueryItem(name: "q", value: q), URLQueryItem(name: "when", value: q.isEmpty ? when : ""), URLQueryItem(name: "sort", value: fresh && src == "members" ? "new" : "top"), URLQueryItem(name: "off", value: "\(next)")]
        // une recherche dans « Tout » trouve aussi les plats récents, sans attendre les « j'aime »
        if src.isEmpty && q.isEmpty { c.queryItems?.append(URLQueryItem(name: "min", value: "\(Self.minLikes)")) }
        do {
            let r = try await Social.shared.get(PlatFeed.self, "/social/dishes?" + (c.percentEncodedQuery ?? "")); if Task.isCancelled { return }
            let had = Set(reset ? [] : mem.map(\.id)); mem = (reset ? [] : mem) + r.list.filter { !had.contains($0.id) }; more = r.more; next = r.next ?? 0
        } catch { if !Task.isCancelled { if reset { mem = [] }; more = false; if src == "members" || src == "friends" { err = error.localizedDescription } } }
    }
}

struct NRecipeSheet: View {
    let r: NutRecipe
    @State var meal: String
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var people = 1
    @State private var listed = false
    @State private var fav = false
    @State private var busy = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    NDish(i: r.i, height: 220).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).overlay(alignment: .bottomTrailing) { NDishPhotoButton(i: r.i).padding(12) }
                    HStack(spacing: 14) { VStack(alignment: .leading, spacing: 3) { Text(r.n).font(.system(size: 25, weight: .bold)); Text("\(r.min) min" + (nut.hide ? "" : " · \(Fmt.num(r.kcal, 0)) kcal")).foregroundStyle(.secondary) }; Spacer(minLength: 0) }
                    NMacroText(p: r.p, g: r.g, l: r.l)
                    peopleRow
                    ingredients
                    Text("Poids une fois cuit quand c'est indiqué. 100 g de riz ou de pâtes cuits, c'est environ 40 g cru.").font(.footnote).foregroundStyle(.secondary)
                    Text("Préparation").font(.headline)
                    steps
                    actions
                }.padding(18).padding(.bottom, 30)
            }.background(V3Background())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button { withAnimation(V3Motion.land) { fav.toggle() }; Haptic.hit(.medium); Task { await nut.act("setprefs", ["fav": r.n]) } } label: { Image(systemName: fav ? "heart.fill" : "heart").foregroundStyle(V3C.accentSoft) }.accessibilityLabel(fav ? "Retirer des préférées" : "Ajouter aux préférées")
                }
            }
        }.preferredColorScheme(V3C.scheme).onAppear { fav = r.fav }
    }
    private var peopleRow: some View {
        HStack { Text("Ingrédients").font(.headline); Spacer(); Text("\(people) pers.").v3Rounded(15); V3RoundButton(symbol: "minus", size: 32, tint: V3C.ink) { people = max(1, people - 1) }.accessibilityLabel("Moins de personnes"); V3RoundButton(symbol: "plus", size: 32, tint: V3C.ink) { people = min(8, people + 1) }.accessibilityLabel("Plus de personnes") }
    }
    private var ingredients: some View {
        V3Group { ForEach(Array(r.items.enumerated()), id: \.offset) { i, x in
            if i > 0 { V3Divider(inset: 60) }
            HStack(spacing: 12) { V3Badge(x.e); Text(x.n); Spacer(); Text("\(Fmt.num(x.g * Double(people), 0)) g").v3Rounded(16) }.padding(.horizontal, 16).frame(minHeight: 48)
        } }
    }
    private var steps: some View {
        ForEach(Array(r.steps.enumerated()), id: \.offset) { i, s in
            HStack(alignment: .top, spacing: 12) { Text("\(i + 1)").v3Rounded(15, .bold).foregroundStyle(.white).frame(width: 28, height: 28).background(V3C.accent, in: Circle()); Text(s).fixedSize(horizontal: false, vertical: true).padding(.top, 3) }
        }
    }
    @ViewBuilder private var actions: some View {
        V3Pills(options: NutC.meals, selected: meal) { meal = $0 }
        Button("J'ai mangé ça") { busy = true; Task { await nut.add(r.dict, meal: meal, t: NutC.now); dismiss() } }.buttonStyle(V3PrimaryStyle(height: 52)).disabled(busy)
        Button { listed = true; Task { await nut.act("coursesadd", ["items": r.items.map { ["id": $0.id, "g": $0.g * Double(people)] as [String: Any] }]) } } label: { Label(listed ? "Dans ta liste de courses" : "Ajouter à ma liste de courses", systemImage: listed ? "checkmark" : "checklist").frame(maxWidth: .infinity) }.foregroundStyle(V3C.accentSoft).font(.subheadline.weight(.semibold)).disabled(listed)
    }
}

struct NShoppingSheet: View {
    struct Item: Decodable, Identifiable { let i: Int; let n: String; let g: Double; let ok: Bool; var id: Int { i } }
    struct Box: Decodable { let list: [Item] }
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var L: [Item]?
    func line(_ x: Item) -> some View {
        Button { Haptic.select(); run("coursesok", ["i": x.i]) } label: {
            HStack(spacing: 12) {
                Image(systemName: x.ok ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(x.ok ? V3C.accent : Color.secondary)
                Text(x.n).strikethrough(x.ok).foregroundStyle(x.ok ? Color.secondary : V3C.ink)
                Spacer()
                Text("\(Fmt.num(x.g, 0)) g").v3Rounded(15).foregroundStyle(.secondary)
            }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle())
    }
    func run(_ f: String, _ a: [String: Any] = [:]) { Task { if let b = await nut.get(Box.self, f, a) { withAnimation { L = b.list } } } }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let L {
                        if L.isEmpty { Text("Ta liste est vide. Ouvre une recette et touche « Ajouter à ma liste de courses ».").foregroundStyle(.secondary).multilineTextAlignment(.center).padding(30) }
                        else {
                            V3Group { ForEach(L) { x in line(x); V3Divider(inset: 50) } }
                            HStack { Button("Retirer les cochés") { run("coursesclear") }; Spacer(); Button("Tout vider", role: .destructive) { run("coursesclear", ["all": true]) } }.font(.subheadline)
                            ShareLink(item: L.filter { !$0.ok }.map { "• \($0.n) : \(Fmt.num($0.g, 0)) g" }.joined(separator: "\n")) { Label("Partager la liste", systemImage: "square.and.arrow.up") }.foregroundStyle(V3C.accentSoft)
                        }
                    } else { ProgressView().padding(40) }
                }.padding(16)
            }.background(V3Background()).navigationTitle("Courses").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }.preferredColorScheme(V3C.scheme).task { run("courses") }
    }
}
