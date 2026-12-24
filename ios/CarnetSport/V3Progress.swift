import SwiftUI
import Charts

/// Onglet Progrès : la tendance en grand sur la scène, puis le journal et les performances dans le panneau.
struct V3ProgressTab: View {
    let d: V3
    let open: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    @Binding var seg: Int
    @Binding var cat: Int
    @ObservedObject var ui = PhoneUI.shared
    @State private var detailID: IDBox?
    /// Le graphique choisi sur la scène.
    @State private var metric = 0

    func detail(_ id: String) { Haptic.select(); detailID = IDBox(id: id) }
    func goPerf(_ c: Int) { withAnimation(V3Motion.pass) { cat = c; metric = 0; seg = 1 }; Haptic.select() }

    /// Les sports pratiqués, dans l'ordre de l'app.
    private var sports: [Int] { [0] + (d.hasRun ? [1] : []) + (d.hasBike ? [2] : []) }
    private var sport: Int { sports.contains(cat) ? cat : 0 }
    private var view: V3.PView? { sport == 1 ? d.pv.run : sport == 2 ? d.pv.bike : d.pv.gym }
    private var color: Color { sport == 1 ? .blue : sport == 2 ? V3C.green : V3C.accentSoft }
    /// Tous les graphiques du sport. En muscu, la charge de chaque semaine passe en premier.
    private var charts: [V3.PVChart] {
        let mine = (view?.charts ?? []).filter { $0.v.contains { $0 > 0 } }
        guard sport == 0, d.progress.weekly.contains(where: { $0 > 0 }) else { return mine }
        let n = d.progress.weekly.count
        let names = (0..<n).map { i in i == n - 1 ? "cette semaine" : i == n - 2 ? "la semaine dernière" : "il y a \(n - 1 - i) semaines" }
        return [V3.PVChart(t: "Charge soulevée par semaine", v: d.progress.weekly.map(Double.init), x: names, f: "t", n: "")] + mine
    }

    var body: some View {
        V3StagePage(title: "Progrès") { hero } panel: {
            V3Segment(options: ["Journal", "Performances"], selected: $seg)
            if seg == 0 { journal.transition(.opacity) } else { performances.transition(.opacity) }
        } trailing: {
            V3RoundButton(symbol: "clock.arrow.circlepath", tint: V3C.ink) { Haptic.select(); push(.history) }.accessibilityLabel("Tout l'historique")
        }
        .sheet(item: $detailID) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
    }

    // MARK: La scène

    private var hero: some View {
        let list = charts, at = min(metric, max(list.count - 1, 0))
        return VStack(alignment: .leading, spacing: 14) {
            if sports.count > 1 {
                V3Segment(options: sports.map { ["Muscu", "Course", "Vélo"][$0] }, selected: Binding(get: { sports.firstIndex(of: sport) ?? 0 }, set: { cat = sports[$0]; metric = 0 }))
            }
            if list.isEmpty { nothing } else {
                Menu {
                    Picker("Graphique", selection: Binding(get: { at }, set: { v in Haptic.select(); withAnimation(V3Motion.pass) { metric = v } })) {
                        ForEach(list.indices, id: \.self) { i in Text(list[i].t).tag(i) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(list[at].t).font(.headline)
                        if list.count > 1 { Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.bold)) }
                    }.foregroundStyle(V3C.light ? V3C.ink.opacity(0.7) : V3C.accentSoft).frame(minHeight: 32).contentShape(Rectangle())
                }.disabled(list.count < 2).padding(.bottom, -14).accessibilityHint("Choisir un autre graphique")
                V3PerfChart(c: list[at], color: V3C.ink, big: true).id("\(sport)-\(at)").transition(.opacity)
            }
        }.padding(.horizontal, 20).padding(.top, 8)
    }
    /// Rien à montrer encore : on dit ce qui va arriver, et comment.
    private var nothing: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: Fmt.symbol(sport == 1 ? "run" : sport == 2 ? "bike" : "gym")).font(.system(size: 64, weight: .light)).accessibilityHidden(true)
            Text(sport == 0 ? "Ta progression se dessine ici dès ta première séance." : "Tes sorties arrivent toutes seules depuis Apple Santé : Apple Watch, Garmin, Polar, Coros…")
                .font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            if sport != 0 && HealthImport.shared.importCardio {
                Button { Task { await HealthImport.shared.sync(request: true) } } label: { Label("Importer depuis Apple Santé", systemImage: "heart.fill") }.buttonStyle(V3SceneButton())
            }
        }.padding(.vertical, 20)
    }

    // MARK: Journal

    @ViewBuilder var journal: some View {
        if let w = d.pv.week { week(w).v3Arrive() }
        V3FormeSection(run: d.hasRun, bike: d.hasBike, stamp: "\(d.me.sessions)-\(d.progress.recent.first?.id ?? "")", push: push).v3Arrive()
        V3GoalsSection(d: d).v3Arrive()
        if let c = d.badges.ch { challenge(c).v3Arrive() }
        if let m = d.pv.month { monthCard(m).v3Arrive() }
        V3RecapsRow(d: d).v3Arrive()
        if let f = d.pv.gym?.frise, !f.isEmpty {
            V3Section("Derniers records", more: "Tout voir") { goPerf(0) }
            V3Group {
                ForEach(Array(f.prefix(4).enumerated()), id: \.offset) { i, r in
                    if i > 0 { V3Divider(inset: 62) }
                    if let id = r.id, !id.isEmpty {
                        Button { Haptic.select(); push(.exercise(id)) } label: { V3Row(leading: V3Badge("🏆"), title: r.t, subtitle: r.d) }
                            .buttonStyle(V3PressStyle()).accessibilityHint("Ouvre l'exercice et son historique")
                    } else { V3Row(leading: V3Badge("🏆"), title: r.t, subtitle: r.d, chevron: false) }
                }
            }.v3Arrive()
        }
        if !d.progress.recent.isEmpty {
            V3Section("Dernières séances", more: "Historique") { push(.history) }
            V3Group {
                ForEach(Array(d.progress.recent.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { V3Divider(inset: 62) }
                    Button { detail(e.id) } label: { V3Row(leading: V3Badge(Fmt.emoji(e.kind)), title: e.name, subtitle: dateText(e.at) + " · " + e.sub) }
                        .buttonStyle(V3PressStyle())
                }
            }.v3Arrive()
        }
        V3Group {
            Button { push(.succes) } label: { V3Row(leading: V3Badge("🏅"), title: "Succès", subtitle: "Ceux gagnés et ceux à débloquer") }.buttonStyle(V3PressStyle())
        }.v3Arrive()
    }

    private func week(_ w: V3.WeekR) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            V3Section("Cette semaine")
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    tap(0) { V3Tile(emoji: "🏋️", value: "\(w.gym)", unit: " / \(w.goal)", label: "séances") }
                    tap(0) { V3Tile(emoji: "💪", value: Fmt.tons(Int(w.vol)), label: "soulevés") }
                    V3Tile(emoji: "⏱️", value: Fmt.minutes(w.minutes), label: "de sport")
                }
                if d.hasRun || d.hasBike {
                    HStack(spacing: 10) {
                        if d.hasRun { tap(1) { V3Tile(emoji: "🏃", value: Fmt.num(w.run), unit: " km", label: "course") } }
                        if d.hasBike { tap(2) { V3Tile(emoji: "🚴", value: Fmt.num(w.bike, 0), unit: " km", label: "vélo") } }
                    }
                }
            }
        }
    }

    private func challenge(_ c: V3.Challenge) -> some View {
        Button { Haptic.select(); push(.succes) } label: {
            HStack(spacing: 16) {
                // Un anneau : on voit d'un coup d'œil ce qu'il reste.
                Gauge(value: min(c.v, c.g), in: 0...max(c.g, 1)) { EmptyView() } currentValueLabel: { V3Glyph("🎯", size: 18, tint: c.done ? V3C.green : V3C.accentSoft) }
                    .gaugeStyle(.accessoryCircularCapacity).tint(c.done ? V3C.green : V3C.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Défi de \(c.month), encore \(c.left) jour\(c.left > 1 ? "s" : "")").font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    Text(c.n).font(.headline).foregroundStyle(V3C.ink).multilineTextAlignment(.leading)
                    Text(c.done ? "Réussi" : "\(Fmt.num(min(c.v, c.g)))\(c.u) sur \(Fmt.num(c.g))\(c.u)").font(.subheadline).monospacedDigit().foregroundStyle(c.done ? V3C.green : .secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [V3C.accent.opacity(0.22), .clear], startPoint: .topLeading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .v3Card()
        }.buttonStyle(V3PressStyle())
    }

    func tap<V: View>(_ c: Int, @ViewBuilder _ v: () -> V) -> some View {
        Button { goPerf(c) } label: { v() }.buttonStyle(V3PressStyle()).foregroundStyle(V3C.ink)
    }
    func dateText(_ ms: Double) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "EEE d MMM"
        return f.string(from: Date(timeIntervalSince1970: ms / 1000)).capitalized
    }

    func monthCard(_ m: V3.MonthR) -> some View {
        let delta = m.volPrev > 0 ? Int(((m.vol - m.volPrev) / m.volPrev * 100).rounded()) : 0
        return VStack(alignment: .leading, spacing: 14) {
            Button { goPerf(0) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bilan de \(m.name)").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    Text("\(m.gym) séance\(m.gym > 1 ? "s" : ""), \(Fmt.tons(Int(m.vol)))").font(.title.weight(.bold)).monospacedDigit().foregroundStyle(V3C.ink)
                    if m.volPrev > 0 {
                        // La flèche dit le sens sans compter sur la couleur seule.
                        Text(symbol: delta >= 0 ? "arrow.up.right" : "arrow.down.right", "\(abs(delta)) % par rapport au mois dernier, à la même date").font(.subheadline)
                            .foregroundStyle(delta >= 0 ? V3C.green : .orange).fixedSize(horizontal: false, vertical: true)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle())
            Chart(Array(m.weeks.enumerated()), id: \.offset) { i, v in
                BarMark(x: .value("Semaine", "Sem. \(i + 1)"), y: .value("Kilos", v), width: .ratio(0.6)).foregroundStyle(V3C.accent.gradient).cornerRadius(6)
                    .accessibilityLabel("Semaine \(i + 1)").accessibilityValue(Fmt.tons(Int(v)))
            }
            .chartYAxis(.hidden).chartXAxis { AxisMarks { _ in AxisValueLabel().font(.caption2) } }.frame(height: 110)
            HStack(spacing: 8) {
                mini("🏆", "\(m.prs)", m.prs > 1 ? "records" : "record") { goPerf(0) }
                if d.hasRun { mini("🏃", Fmt.num(m.run) + " km", "course") { goPerf(1) } }
                if d.hasBike { mini("🚴", Fmt.num(m.bike, 0) + " km", "vélo") { goPerf(2) } }
                mini("⏱️", Fmt.minutes(m.minutes), "de sport") { goPerf(0) }
            }
            if m.w0 > 0 && m.w1 > 0 && m.w0 != m.w1 {
                Text(symbol: "scalemass", "Poids ce mois : de \(Fmt.num(m.w0)) à \(Fmt.num(m.w1)) kg").font(.footnote).foregroundStyle(.secondary)
            }
        }.padding(18).v3Card()
    }
    func mini(_ e: String, _ v: String, _ l: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                V3Glyph(e, size: 16).frame(height: 20)
                Text(v).v3Rounded(15, .bold).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(V3C.ink)
                Text(l).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }.frame(maxWidth: .infinity).padding(.vertical, 10).background(V3C.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }.buttonStyle(V3PressStyle())
    }

    // MARK: Performances

    @ViewBuilder var performances: some View {
        if let v = view, !v.empty {
            if sport == 0 { V3StuckSection(push: push) }
            else { V3PredictSection(k: sport == 1 ? "run" : "bike", color: color, push: push).id(sport) }
            pview(v)
        }
        else {
            ContentUnavailableView("Rien à montrer pour l'instant", systemImage: Fmt.symbol(sport == 1 ? "run" : sport == 2 ? "bike" : "gym"),
                                   description: Text(sport == 0 ? "Tes chiffres apparaîtront après ta première séance." : "Tes sorties apparaîtront ici dès qu'elles seront dans Apple Santé."))
                .padding(.vertical, 20).v3Card()
        }
    }

    @ViewBuilder func pview(_ v: V3.PView) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            ForEach(Array(v.tiles.enumerated()), id: \.offset) { _, t in
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.l).font(.subheadline.weight(.semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.8)
                    Text(t.v).v3Rounded(26, .bold).lineLimit(1).minimumScaleFactor(0.6)
                    Text(t.s).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }.padding(14).frame(maxWidth: .infinity, alignment: .leading).v3Card(22).accessibilityElement(children: .combine)
            }
        }
        // Le graphique de la scène n'est pas répété ici.
        ForEach(Array(v.charts.enumerated()), id: \.offset) { _, c in
            if charts.indices.contains(metric), charts[metric].t != c.t { V3PerfChart(c: c, color: color).v3Arrive() }
        }
        if let ex = v.exos, !ex.isEmpty {
            V3Section("Par exercice", more: "Les \(ex.count)") { push(.exercises) }
            V3Group {
                ForEach(Array(ex.prefix(4).enumerated()), id: \.element.id) { i, e in
                    if i > 0 { V3Divider(inset: 70) }
                    Button { Haptic.select(); push(.exercise(e.id)) } label: { exo(e) }.buttonStyle(V3PressStyle())
                }
            }.v3Arrive()
        }
        if !v.rows.isEmpty {
            V3Section("Mes 1RM estimés")
            V3Group {
                ForEach(Array(v.rows.enumerated()), id: \.offset) { i, r in
                    if i > 0 { V3Divider() }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) { Text(r.t).font(.body.weight(.semibold)).lineLimit(1); Text(r.s).font(.footnote).foregroundStyle(.secondary) }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) { Text(r.v).v3Rounded(17); Text(r.v2).font(.caption).foregroundStyle(.secondary) }
                    }.padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 58)
                }
            }.v3Arrive()
        }
        if !v.recs.isEmpty {
            V3Section("Mes records")
            V3Group {
                ForEach(Array(v.recs.enumerated()), id: \.offset) { i, r in
                    if i > 0 { V3Divider(inset: 62) }
                    if let id = r.id, !id.isEmpty { Button { detail(id) } label: { best(r, link: true) }.buttonStyle(V3PressStyle()) }
                    else { best(r, link: false) }
                }
            }.v3Arrive()
        }
        if let f = v.frise, !f.isEmpty {
            V3Section("Mes records de l'année")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(f.enumerated()), id: \.offset) { i, r in
                    if let id = r.id, !id.isEmpty { Button { Haptic.select(); push(.exercise(id)) } label: { step(r, last: i == f.count - 1, link: true) }.buttonStyle(V3PressStyle()) }
                    else { step(r, last: i == f.count - 1, link: false) }
                }
            }.padding(18).v3Card().v3Arrive()
        }
        if !v.last.isEmpty {
            V3Section(sport == 0 ? "Dernières séances" : "Dernières sorties", more: "Historique") { push(.history) }
            V3Group {
                ForEach(Array(v.last.enumerated()), id: \.offset) { i, l in
                    if i > 0 { V3Divider(inset: 62) }
                    Button { detail(l.id) } label: { V3Row(leading: V3Badge(l.e), title: l.t, subtitle: l.s) }.buttonStyle(V3PressStyle())
                }
            }.v3Arrive()
        }
    }
    /// Un record de course ou de vélo : touché, il ouvre la sortie où il a été battu.
    private func best(_ r: V3.PVRec, link: Bool) -> some View {
        HStack(spacing: 12) {
            V3Badge(r.e)
            VStack(alignment: .leading, spacing: 2) { Text(r.l).font(.footnote).foregroundStyle(.secondary); Text(r.v).v3Rounded(20, .bold).foregroundStyle(V3C.ink) }
            Spacer()
            Text(r.s).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
            if link { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) }
        }.padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 62).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    /// Une étape de la frise des records de muscu : touchée, elle ouvre l'exercice.
    private func step(_ r: V3.PVFrise, last: Bool, link: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Circle().fill(color).frame(width: 10, height: 10).padding(.top, 5)
                if !last { Rectangle().fill(color.opacity(0.3)).frame(width: 2).frame(maxHeight: .infinity) }
            }.frame(width: 10).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(r.d).font(.footnote).foregroundStyle(.secondary)
                Text(r.t).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink).multilineTextAlignment(.leading)
            }.padding(.bottom, 14)
            Spacer()
            if link { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).padding(.top, 12).accessibilityHidden(true) }
        }.contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    private func exo(_ e: V3.ExoItem) -> some View {
        HStack(spacing: 12) {
            BodyPair(muscles: e.m.isEmpty ? [] : [e.m], height: 44).frame(width: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.n).font(.body.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(1)
                Text(e.rec.isEmpty ? "\(e.count) séance\(e.count > 1 ? "s" : "")" : "Record \(e.rec)").font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            if e.spark.count > 1 { V3Spark(values: e.spark).frame(width: 60, height: 24).accessibilityHidden(true) }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }.padding(.horizontal, 14).frame(minHeight: 66).contentShape(Rectangle())
    }
}

// MARK: - Bibliothèque d'exercices (filtre animé : les exercices glissent à leur nouvelle place)

struct V3ExerciseLibrary: View {
    let d: V3
    let open: (String) -> Void
    @State private var muscle = "Tous"
    @State private var query = ""
    @State private var picked: V3.LibEx?
    @State private var gear: Set<String> = []
    @AppStorage("libMine") private var mine = true
    @ObservedObject var ui = PhoneUI.shared
    /// Familles de matériel pour le filtre.
    static let gears: [(String, String, [String])] = [
        ("machines", "Machines guidées", ["Machine", "Smith"]), ("poulie", "Poulies", ["Poulie"]),
        ("libres", "Poids libres", ["Haltères", "Barre", "Kettlebell"]), ("corps", "Poids du corps", ["Poids du corps"]), ("elastique", "Élastique", ["Élastique"])]
    private var gearEq: Set<String> { Set(Self.gears.filter { gear.contains($0.0) }.flatMap { $0.2 }) }
    @Namespace private var chipNS
    private var muscles: [String] { ["Tous"] + V3.LibEx.muscles.filter { m in d.lib.contains { $0.m == m } } }
    private var list: [V3.LibEx] {
        d.lib.filter { (!mine || $0.ok != false) && (muscle == "Tous" || $0.m == muscle) && (gear.isEmpty || gearEq.contains($0.eq)) && (query.isEmpty || $0.n.localizedCaseInsensitiveContains(query)) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 18) {
                BodyPair(muscles: muscle == "Tous" ? [] : [muscle], height: 150).animation(V3Motion.pass, value: muscle)
                VStack(alignment: .leading, spacing: 4) {
                    Text(muscle == "Tous" ? "Tous les muscles" : muscle).font(.title3.weight(.bold)).contentTransition(.opacity)
                    Text("\(list.count) exercice\(list.count > 1 ? "s" : "")").v3Rounded(15).foregroundStyle(.secondary).contentTransition(.numericText())
                }
                Spacer(minLength: 0)
            }.padding(16).v3Card()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(muscles, id: \.self) { m in
                        Button { Haptic.select(); withAnimation(V3Motion.pass) { muscle = m } } label: {
                            Text(m).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36).foregroundStyle(m == muscle ? Color.white : V3C.ink)
                                .background {
                                    if m == muscle { Capsule().fill(V3C.accent).matchedGeometryEffect(id: "chip", in: chipNS) }
                                    else { Capsule().fill(V3C.fill) }
                                }
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Rechercher un exercice", text: $query).textInputAutocapitalization(.never)
                }.padding(.horizontal, 14).frame(height: 44).v3Glass(Capsule())
                Menu {
                    Section("Matériel") {
                        ForEach(Self.gears, id: \.0) { g in
                            Button {
                                withAnimation(V3Motion.pass) { if gear.contains(g.0) { gear.remove(g.0) } else { gear.insert(g.0) } }
                            } label: { if gear.contains(g.0) { Label(g.1, systemImage: "checkmark") } else { Text(g.1) } }
                        }
                    }
                    if !gear.isEmpty { Button("Tout le matériel", role: .destructive) { withAnimation(V3Motion.pass) { gear = [] } } }
                } label: {
                    Image(systemName: gear.isEmpty ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill").font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(gear.isEmpty ? V3C.ink : V3C.accent).frame(width: 44, height: 44).v3Glass(Circle(), interactive: true)
                        .overlay(alignment: .topTrailing) {
                            if !gear.isEmpty { Text("\(gear.count)").font(.caption2.weight(.heavy)).foregroundStyle(.white).frame(width: 18, height: 18).background(V3C.accent, in: Circle()).offset(x: 4, y: -4) }
                        }
                }.menuActionDismissBehavior(.disabled)
            }
            HStack(spacing: 8) {
                if d.lib.contains(where: { $0.ok == false }) { V3SalleChip(on: $mine) }
                NavigationLink(value: V3Route.salle) {
                    Label("Ma salle", systemImage: "mappin.and.ellipse").font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(height: 34).foregroundStyle(V3C.ink).background(V3C.fill, in: Capsule())
                }.buttonStyle(.plain)
            }
            if !gear.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Self.gears.filter { gear.contains($0.0) }, id: \.0) { g in
                            Button { withAnimation(V3Motion.pass) { _ = gear.remove(g.0) } } label: {
                                HStack(spacing: 4) { Text(g.1); Image(systemName: "xmark").font(.caption2.weight(.bold)) }
                                    .font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(height: 30).foregroundStyle(V3C.accentSoft).background(V3C.accent.opacity(0.16), in: Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                }.transition(.opacity.combined(with: .move(edge: .top)))
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(list) { e in
                    Button { Haptic.select(); picked = e } label: { V3ExCard(e: e) }
                        .buttonStyle(V3PressStyle())
                        .transition(.asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .scale(scale: 0.85).combined(with: .opacity)))
                }
            }
        }
        .onAppear { ui.command("medialist") }
        .sheet(item: $picked) { e in V3ExerciseSheet(e: e).presentationDragIndicator(.visible) }
    }
}
