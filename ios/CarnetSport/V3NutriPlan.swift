import SwiftUI
import Charts

// MARK: - Objectif et calories

struct NutGoal: Decodable {
    let kcal, p, g, l, tdee, bmr, rate, max: Double
    let measured, floored, follow, hide: Bool
    let goal, asked, block: String
    let w, h: Double; let age: Int; let sex: String
}

struct V3NutGoalPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var d: NutGoal?
    static let goals: [(String, String, String)] = [("prise", "Prendre du muscle", "Un peu plus que ce que tu dépenses"), ("stable", "Rester stable", "Progresser sans changer de poids"), ("seche", "Sécher", "Perdre du gras en gardant le muscle")]
    func set(_ a: [String: Any]) {
        UISelectionFeedbackGenerator().selectionChanged()
        Task { if let v = await nut.get(NutGoal.self, "setgoal", a) { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { d = v }; nut.hide = v.hide; nut.rev += 1 } }
    }
    var body: some View {
        V3Page(title: "Objectif") {
            if let d { content(d) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 240) }
        }
        .task(id: nut.rev) { if let v = await nut.get(NutGoal.self, "goal") { d = v; nut.hide = v.hide } }
    }
    @ViewBuilder func content(_ d: NutGoal) -> some View {
        VStack(spacing: 10) { ForEach(Self.goals, id: \.0) { o in choice(o, on: d.asked == o.0) } }
        if d.block == "mineur" { note("Avant 18 ans, l'app ne propose pas de sèche : ton corps se construit encore. Tes repères restent sur « stable ». Pour perdre du poids, parles-en à un médecin.") }
        if d.block == "poids" { note("Ton poids est déjà bas pour ta taille : l'app garde des repères stables. Si tu veux quand même sécher, vois un professionnel.") }
        if d.goal != "stable" { rate(d) }
        VStack(alignment: .leading, spacing: 12) {
            Text("Tes repères par jour").font(.subheadline).foregroundStyle(.secondary)
            if !d.hide {
                HStack(alignment: .firstTextBaseline, spacing: 7) { Text(Fmt.num(d.kcal, 0)).font(.system(size: 42, weight: .bold, design: .rounded)).contentTransition(.numericText()); Text("kcal en moyenne").foregroundStyle(.secondary) }
            }
            HStack { stat("Protéines", d.p, NutC.p); stat("Glucides", d.g, NutC.g); stat("Lipides", d.l, NutC.l) }
            if !d.hide { Text(d.measured ? "D'après ta dépense mesurée : \(Fmt.num(d.tdee, 0)) kcal par jour." : "D'après une dépense estimée à \(Fmt.num(d.tdee, 0)) kcal par jour. Le bilan de la semaine l'affinera.").font(.footnote).foregroundStyle(.secondary) }
            if d.floored { Text("On ne descend pas en dessous de ce minimum, même si le rythme choisi le demanderait.").font(.footnote).foregroundStyle(.secondary) }
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        V3Group {
            toggle("Suivre mes séances", "Plus de glucides les jours de séance, un peu moins les autres", d.follow) { set(["follow": $0]) }
            V3Divider()
            toggle("Sans afficher les calories", "Seulement les protéines et les repas", d.hide) { set(["hide": $0]) }
        }
        V3Group {
            NavigationLink(value: V3Route.calories) { V3Row(leading: Image(systemName: "flame").foregroundStyle(V3C.accentSoft).frame(width: 26), title: "Ma dépense", subtitle: "Âge, taille, activité et sport") }.buttonStyle(V3PressStyle())
            V3Divider()
            NavigationLink(value: V3Route.nutReview) { V3Row(leading: Image(systemName: "chart.line.uptrend.xyaxis").foregroundStyle(V3C.accentSoft).frame(width: 26), title: "Bilan de la semaine", subtitle: "Ajuster selon ton poids") }.buttonStyle(V3PressStyle())
            if d.measured { V3Divider(); Button { set(["reset": true]) } label: { V3Row(leading: Image(systemName: "arrow.counterclockwise").foregroundStyle(V3C.accentSoft).frame(width: 26), title: "Repartir de l'estimation", chevron: false) }.buttonStyle(V3PressStyle()) }
        }
        NSourceButton()
        Text("Des repères pour un adulte en bonne santé, pas un avis médical. Enceinte, malade ou en difficulté avec la nourriture : vois d'abord un professionnel.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
    }
    func note(_ s: String) -> some View { Text(s).font(.subheadline).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(20) }
    func choice(_ o: (String, String, String), on: Bool) -> some View {
        Button { set(["goal": o.0]) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) { Text(o.1).font(.system(size: 18, weight: .bold)).foregroundStyle(V3C.ink); Text(o.2).font(.subheadline).foregroundStyle(.secondary) }
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 25)).foregroundStyle(on ? V3C.accent : Color.secondary.opacity(0.5))
            }.padding(.horizontal, 16).frame(minHeight: 70).background(on ? V3C.accent.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).v3Card(22)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(on ? V3C.accent : .clear, lineWidth: 1.5))
        }.buttonStyle(V3PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
    }
    func rate(_ d: NutGoal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text("Rythme").font(.headline); Spacer(); Text("\(d.goal == "seche" ? "−" : "+") \(Fmt.num(d.rate, 2)) kg par semaine").v3Rounded(17, .bold).foregroundStyle(V3C.accentSoft) }
            NRate(value: d.rate, max: Swift.max(0.15, d.max)) { set(["rate": $0]) }
            HStack { Text("Doucement"); Spacer(); Text(d.goal == "seche" ? "Plus vite, plus dur à tenir" : "Plus vite, avec plus de gras") }.font(.footnote).foregroundStyle(.secondary)
        }.padding(18).v3Card()
    }
    func stat(_ n: String, _ v: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text("\(Fmt.num(v, 0)) g").v3Rounded(20, .bold).foregroundStyle(c); Text(n).font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading)
    }
    func toggle(_ t: String, _ s: String, _ v: Bool, _ f: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { v }, set: { f($0) })) { VStack(alignment: .leading, spacing: 1) { Text(t).font(.system(size: 16, weight: .semibold)); Text(s).font(.footnote).foregroundStyle(.secondary) } }.tint(V3C.accent).padding(.horizontal, 16).padding(.vertical, 10)
    }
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
            Text(title(r)).font(.system(size: 26, weight: .bold))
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
        NSourceButton(title: "Comment on calcule ta dépense")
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
            if r.applied { Text("Bilan de la semaine fait ✓").font(.title3.weight(.bold)); Text("Continue comme ça, on refait le point dans quelques jours.").font(.subheadline).foregroundStyle(.secondary) }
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
    func go(_ keep: Bool) { busy = true; Task { await nut.act("apply", ["keep": keep]); UINotificationFeedbackGenerator().notificationOccurred(.success); busy = false } }
}

// MARK: - Autour de la séance

struct NutRecipe: Decodable, Identifiable, Hashable {
    struct It: Decodable, Hashable { let id, n, e: String; let g: Double }
    let i: Int; let n, e: String; let min: Int; let tags: String; let kcal, p, g, l: Double; let items: [It]; let steps: [String]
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
        NSourceButton()
    }
    func timeline(_ d: NutAround, _ tr: NutTrain) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            step("🍌", tr.at > 0 ? "Vers \(NutC.date(tr.at - 5_400_000, "H 'h'"))" : "1 à 2 h avant", "Banane et 2 galettes de riz", d.preDone ? "Tu as mangé avant ta séance ✓" : tr.done ? "Des glucides faciles à digérer, pour la prochaine fois." : "Des glucides faciles à digérer. Si tu as mangé un vrai repas il y a moins de 3 h, pas besoin.", last: false)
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
            VStack(alignment: .leading, spacing: 3) { Text(s).font(.footnote).foregroundStyle(.secondary); Text(t).font(.system(size: 18, weight: .bold)); Text(b).font(.subheadline).foregroundStyle(.secondary) }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.padding(.bottom, last ? 0 : 20)
        .background(alignment: .leading) { if !last { Rectangle().fill(V3C.line).frame(width: 2).padding(.top, 50).padding(.bottom, 6).padding(.leading, 21) } }
    }
    func stall(_ s: NutAround.Stall) -> some View {
        let label = s.wk.indices.map { $0 == s.wk.count - 1 ? "cette sem." : "−\(s.wk.count - 1 - $0)" }
        return VStack(alignment: .leading, spacing: 12) {
            Text("\(s.n) : \(Fmt.num(s.kg)) kg depuis \(s.weeks) semaines").font(.system(size: 19, weight: .bold))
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

struct NutRecipes: Decodable { struct Left: Decodable { let kcal, p: Double }; let when: String; let left: Left; let list: [NutRecipe] }

struct V3RecipesPage: View {
    @ObservedObject private var nut = Nut.shared
    @State private var when = NutC.mealNow()
    @State private var tag = ""
    @State private var d: NutRecipes?
    @State private var open: NutRecipe?
    @State private var list = false
    static let tags: [(String, String)] = [("", "Toutes"), ("r", "15 min ou moins"), ("e", "Pas cher"), ("v", "Végé")]
    var body: some View {
        V3Page(title: "Recettes") {
            if let d, d.left.kcal > 50 { Text(nut.hide ? "\(Fmt.num(d.left.p, 0)) g de protéines à placer aujourd'hui" : "Il te reste \(Fmt.num(d.left.kcal, 0)) kcal et \(Fmt.num(d.left.p, 0)) g de protéines aujourd'hui").font(.subheadline).foregroundStyle(.secondary) }
            V3Pills(options: NutC.meals, selected: when) { when = $0 }
            V3Pills(options: Self.tags, selected: tag) { tag = $0 }
            if let d {
                if d.list.isEmpty { Text("Aucune recette avec ce filtre.").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(24).v3Card() }
                ForEach(Array(d.list.enumerated()), id: \.element.id) { i, r in Button { open = r } label: { card(r, first: i == 0) }.buttonStyle(V3PressStyle()) }
                Text("Les portions sont calculées pour toi, d'après tes repères et ce que tu as déjà mangé.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
            } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { list = true } label: { Image(systemName: "checklist") }.accessibilityLabel("Liste de courses") } }
        .task(id: "\(when)\(tag)\(nut.rev)") { d = await nut.get(NutRecipes.self, "recipes", ["when": when, "tag": tag]) }
        .sheet(item: $open) { r in NRecipeSheet(r: r, meal: when) }
        .sheet(isPresented: $list) { NShoppingSheet() }
    }
    func card(_ r: NutRecipe, first: Bool) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [V3C.gradient[1].opacity(0.55), V3C.gradient[2].opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(r.e).font(.system(size: 50)).frame(maxWidth: .infinity, maxHeight: .infinity)
                if first { Text("Colle à ta journée").font(.footnote.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 5).background(.black.opacity(0.55), in: Capsule()).padding(12) }
            }.frame(height: 100)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) { Text(r.n).font(.system(size: 18, weight: .bold)).foregroundStyle(V3C.ink).multilineTextAlignment(.leading); Spacer(); Text("\(r.min) min").font(.subheadline).foregroundStyle(.secondary) }
                HStack { if !nut.hide { Text("\(Fmt.num(r.kcal, 0)) kcal").v3Rounded(15).foregroundStyle(V3C.ink) }; Spacer(); NMacroText(p: r.p, g: r.g, l: r.l) }
            }.padding(16)
        }.v3Card().clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

struct NRecipeSheet: View {
    let r: NutRecipe
    @State var meal: String
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var people = 1
    @State private var listed = false
    @State private var busy = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) { NEmoji(e: r.e, size: 72); VStack(alignment: .leading, spacing: 3) { Text(r.n).font(.system(size: 23, weight: .bold)); Text("\(r.min) min" + (nut.hide ? "" : " · \(Fmt.num(r.kcal, 0)) kcal")).foregroundStyle(.secondary) }; Spacer(minLength: 0) }
                    NMacroText(p: r.p, g: r.g, l: r.l)
                    peopleRow
                    ingredients
                    Text("Poids une fois cuit quand c'est indiqué. 100 g de riz ou de pâtes cuits, c'est environ 40 g cru.").font(.footnote).foregroundStyle(.secondary)
                    Text("Préparation").font(.headline)
                    steps
                    actions
                }.padding(18).padding(.bottom, 30)
            }.background(V3Background())
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
        }.preferredColorScheme(V3C.scheme)
    }
    private var peopleRow: some View {
        HStack { Text("Ingrédients").font(.headline); Spacer(); Text("\(people) pers.").v3Rounded(15); V3RoundButton(symbol: "minus", size: 32, tint: V3C.ink) { people = max(1, people - 1) }.accessibilityLabel("Moins de personnes"); V3RoundButton(symbol: "plus", size: 32, tint: V3C.ink) { people = min(8, people + 1) }.accessibilityLabel("Plus de personnes") }
    }
    private var ingredients: some View {
        V3Group { ForEach(Array(r.items.enumerated()), id: \.offset) { i, x in
            if i > 0 { V3Divider(inset: 60) }
            HStack(spacing: 12) { Text(x.e).font(.system(size: 22)).frame(width: 32); Text(x.n); Spacer(); Text("\(Fmt.num(x.g * Double(people), 0)) g").v3Rounded(16) }.padding(.horizontal, 16).frame(minHeight: 48)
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
        Button { UISelectionFeedbackGenerator().selectionChanged(); run("coursesok", ["i": x.i]) } label: {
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
