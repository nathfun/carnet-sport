import SwiftUI
import Charts

/// Onglet Progrès : Journal et Performances au même endroit (on bascule sans changer de page).
struct V3ProgressTab: View {
    let d: V3
    let open: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    @Binding var seg: Int
    @Binding var cat: Int
    var goTab: (String) -> Void = { _ in }
    @ObservedObject var ui = PhoneUI.shared
    @State private var detailID: IDBox?

    private var stamp: String { "\(d.home.sessions)-\(d.home.done?.count ?? 0)-\(d.home.planned?.id ?? "")" }
    func detail(_ id: String) { detailID = IDBox(id: id) }
    func goPerf(_ c: Int) { withAnimation(V3Motion.pass) { cat = c; seg = 1 }; Haptic.select() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                V3Title(title: "Progrès")
                V3Segment(options: ["Journal", "Performances"], selected: $seg)
                if seg == 0 { journal.transition(.opacity.combined(with: .move(edge: .leading))) }
                else { performances.transition(.opacity.combined(with: .move(edge: .trailing))) }
            }
            .padding(.horizontal, 16).padding(.bottom, 140)
            .animation(V3Motion.pass, value: seg)
            .animation(V3Motion.pass, value: cat)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
        .sheet(item: $detailID) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
    }

    // MARK: Journal

    @ViewBuilder var journal: some View {
        // D'abord la tendance, puis ce qu'en dit le coach, puis le détail.
        V3VolumeChart(weeks: d.progress.weekly) { goPerf(0) }
        V3FlameCard(home: d.home)
        V3CoachBlock(stamp: stamp, push: push, detail: detail)
        V3ForYouSection(push: push, goTab: goTab, stamp: stamp)
        V3RecapsRow(d: d)
        V3GoalsSection(d: d)
        if let w = d.pv.week {
            V3Header("Cette semaine")
            HStack(spacing: 10) {
                tap(0) { V3Tile(emoji: "🏋️", value: "\(w.gym)", unit: " / \(w.goal)", label: "séances") }
                tap(1) { V3Tile(emoji: "🏃", value: Fmt.num(w.run), unit: " km", label: "course") }
                tap(2) { V3Tile(emoji: "🚴", value: Fmt.num(w.bike, 0), unit: " km", label: "vélo") }
            }
            HStack(spacing: 10) {
                tap(0) { V3Tile(emoji: "💪", value: Fmt.tons(Int(w.vol)), label: "soulevés cette semaine") }
                V3Tile(emoji: "⏱️", value: Fmt.minutes(w.minutes), label: "de sport")
            }
        }
        if let c = d.badges.ch {
            Button { push(.succes) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text("Défi de \(c.month) · encore \(c.left) j").font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft); Spacer(); Image(systemName: "chevron.right").foregroundStyle(.tertiary) }
                    Text("🎯 \(c.n)").font(.title3.weight(.bold)).foregroundStyle(V3C.ink)
                    ProgressView(value: min(c.v, c.g), total: max(c.g, 1)).tint(V3C.accent)
                    Text("\(Fmt.num(min(c.v, c.g)))\(c.u) sur \(Fmt.num(c.g))\(c.u)\(c.done ? " · réussi !" : "")").v3Rounded(13, .medium).foregroundStyle(.secondary)
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [V3C.accent.opacity(0.25), V3C.card], startPoint: .topLeading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            }.buttonStyle(V3PressStyle())
        }
        if let m = d.pv.month { monthCard(m) }
        if let f = d.pv.gym?.frise, !f.isEmpty {
            V3Header("Derniers records")
            V3Group {
                ForEach(Array(f.prefix(4).enumerated()), id: \.offset) { i, r in
                    if i > 0 { V3Divider(inset: 62) }
                    Button { goPerf(0) } label: { V3Row(leading: Text("🏆").font(.system(size: 22)).frame(width: 34), title: r.t, subtitle: r.d) }.buttonStyle(V3PressStyle())
                }
            }
        }
        if !d.progress.recent.isEmpty {
            V3Header("Dernières séances")
            V3Group {
                ForEach(Array(d.progress.recent.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { V3Divider(inset: 62) }
                    Button { detail(e.id) } label: {
                        V3Row(leading: Text(Fmt.emoji(e.kind)).font(.system(size: 24)).frame(width: 34), title: e.name, subtitle: dateText(e.at) + " · " + e.sub)
                    }.buttonStyle(V3PressStyle())
                }
                V3Divider(inset: 62)
                Button { push(.history) } label: { V3Row(leading: Image(systemName: "list.bullet").foregroundStyle(V3C.accentSoft).frame(width: 34), title: "Tout l'historique") }.buttonStyle(V3PressStyle())
            }
        }
        V3Group {
            Button { push(.succes) } label: { V3Row(leading: Text("🏅").font(.system(size: 22)).frame(width: 34), title: "Succès", subtitle: "Ceux gagnés et ceux à débloquer") }.buttonStyle(V3PressStyle())
        }
    }

    func tap<V: View>(_ c: Int, @ViewBuilder _ v: () -> V) -> some View {
        Button { goPerf(c) } label: { v() }.buttonStyle(V3PressStyle())
    }
    func dateText(_ ms: Double) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "EEE d MMM"
        return f.string(from: Date(timeIntervalSince1970: ms / 1000)).capitalized
    }

    func monthCard(_ m: V3.MonthR) -> some View {
        let delta = m.volPrev > 0 ? Int(((m.vol - m.volPrev) / m.volPrev * 100).rounded()) : 0
        return VStack(alignment: .leading, spacing: 10) {
            Text("Bilan de \(m.name)".uppercased()).font(.caption.weight(.bold)).tracking(1).foregroundStyle(V3C.accentSoft)
            Button { goPerf(0) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(m.gym) séance\(m.gym > 1 ? "s" : "") · \(Fmt.tons(Int(m.vol)))").v3Rounded(24, .bold).foregroundStyle(V3C.ink)
                    HStack(spacing: 6) {
                        if m.volPrev > 0 { Text("\(delta >= 0 ? "+" : "−") \(abs(delta)) % de volume").foregroundStyle(delta >= 0 ? V3C.green : .orange) }
                        Text("vs même période du mois dernier").foregroundStyle(.secondary)
                    }.font(.footnote)
                }
            }.buttonStyle(V3PressStyle())
            Chart(Array(m.weeks.enumerated()), id: \.offset) { i, v in
                BarMark(x: .value("j", "J\(7 * i + 1)"), y: .value("kg", v), width: .ratio(0.6)).foregroundStyle(V3C.accent.gradient).cornerRadius(5)
            }.chartYAxis(.hidden).frame(height: 80)
            HStack(spacing: 8) {
                mini("🏆", "\(m.prs)", "records") { goPerf(0) }
                mini("🏃", Fmt.num(m.run) + " km", "course") { goPerf(1) }
                mini("🚴", Fmt.num(m.bike, 0) + " km", "vélo") { goPerf(2) }
                mini("⏱️", Fmt.minutes(m.minutes), "de sport") { goPerf(0) }
            }
            if m.w0 > 0 && m.w1 > 0 && m.w0 != m.w1 {
                Text("⚖️ Poids ce mois : \(Fmt.num(m.w0)) → \(Fmt.num(m.w1)) kg").font(.footnote).foregroundStyle(.secondary)
            }
        }.padding(16).v3Card()
    }
    func mini(_ e: String, _ v: String, _ l: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(e).font(.system(size: 16))
                Text(v).v3Rounded(14, .bold).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(V3C.ink)
                Text(l).font(.caption2).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity).padding(.vertical, 8).background(V3C.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
        }.buttonStyle(V3PressStyle())
    }

    // MARK: Performances

    @ViewBuilder var performances: some View {
        let sports: [(String, String, Color, V3.PView?)] = [("🏋️", "Muscu", V3C.accent, d.pv.gym), ("🏃", "Course", .blue, d.pv.run), ("🚴", "Vélo", V3C.green, d.pv.bike)]
        let shown = sports.indices.filter { $0 == 0 || ($0 == 1 && d.hasRun) || ($0 == 2 && d.hasBike) }
        if shown.count > 1 { HStack(spacing: 8) {
            ForEach(shown, id: \.self) { i in
                Button { withAnimation(V3Motion.pass) { cat = i }; Haptic.select() } label: {
                    VStack(spacing: 2) {
                        Text(sports[i].0).font(.system(size: 22))
                        Text(sports[i].1).font(.subheadline.weight(.semibold))
                    }.frame(maxWidth: .infinity).frame(height: 66).foregroundStyle(V3C.ink)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(i == cat ? sports[i].2.opacity(0.3) : V3C.card))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(i == cat ? sports[i].2 : V3C.ink.opacity(0.08), lineWidth: i == cat ? 1.5 : 0.5))
                }.buttonStyle(V3PressStyle())
            }
        } }
        if let v = sports[shown.contains(cat) ? cat : 0].3 {
            if v.empty {
                VStack(alignment: .leading, spacing: 12) {
                    Text(cat == 0 ? "Tes chiffres de muscu apparaîtront après ta première séance en mode salle." : "Tes sorties apparaîtront ici. Elles arrivent toutes seules depuis Apple Santé : Apple Watch, Garmin, Polar, Coros…")
                        .foregroundStyle(.secondary)
                    if cat != 0 && HealthImport.shared.importCardio {
                        Button { Task { await HealthImport.shared.sync(request: true) } } label: { Label("Importer depuis Apple Santé", systemImage: "heart.fill") }
                            .buttonStyle(V3PrimaryStyle(height: 46))
                    }
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            } else {
                pview(v, color: sports[shown.contains(cat) ? cat : 0].2)
            }
        }
    }

    @ViewBuilder func pview(_ v: V3.PView, color: Color) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            ForEach(Array(v.tiles.enumerated()), id: \.offset) { _, t in
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.l).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Text(t.v).v3Rounded(24, .bold).lineLimit(1).minimumScaleFactor(0.6)
                    Text(t.s).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
            }
        }
        ForEach(Array(v.charts.enumerated()), id: \.offset) { _, c in chart(c, color: color) }
        if let ex = v.exos, !ex.isEmpty {
            NavigationLink(value: V3Route.exercises) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("🏋️ Par exercice").font(.headline)
                        Spacer()
                        Text("\(ex.count) exercices").font(.footnote).foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    ForEach(ex.prefix(3)) { e in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(e.n).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text(e.rec.isEmpty ? "\(e.count) séance\(e.count > 1 ? "s" : "")" : "record \(e.rec)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if e.spark.count > 1 { V3Spark(values: e.spark).frame(width: 60, height: 22) }
                        }
                    }
                    Text("Courbe, record, 1RM estimé et toutes tes séances pour chaque exercice.").font(.caption2).foregroundStyle(.secondary)
                }.padding(16).v3Card().foregroundStyle(V3C.ink)
            }.buttonStyle(V3PressStyle())
        }
        if !v.rows.isEmpty {
            V3Header("Mes 1RM estimés")
            V3Group {
                ForEach(Array(v.rows.enumerated()), id: \.offset) { i, r in
                    if i > 0 { V3Divider() }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) { Text(r.t).font(.system(size: 16, weight: .semibold)).lineLimit(1); Text(r.s).font(.footnote).foregroundStyle(.secondary) }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) { Text(r.v).v3Rounded(17); Text(r.v2).font(.caption2).foregroundStyle(.secondary) }
                    }.padding(.horizontal, 16).frame(minHeight: 58)
                }
            }
        }
        if !v.recs.isEmpty {
            V3Header("Mes records")
            V3Group {
                ForEach(Array(v.recs.enumerated()), id: \.offset) { i, r in
                    if i > 0 { V3Divider(inset: 62) }
                    HStack(spacing: 12) {
                        Text(r.e).font(.system(size: 22)).frame(width: 34)
                        VStack(alignment: .leading, spacing: 2) { Text(r.l).font(.footnote).foregroundStyle(.secondary); Text(r.v).v3Rounded(19, .bold) }
                        Spacer()
                        Text(r.s).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                    }.padding(.horizontal, 16).frame(minHeight: 60)
                }
            }
        }
        if let f = v.frise, !f.isEmpty {
            V3Header("Mes PR de l'année")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(f.enumerated()), id: \.offset) { i, r in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            Circle().fill(color).frame(width: 10, height: 10).padding(.top, 4)
                            if i < f.count - 1 { Rectangle().fill(color.opacity(0.3)).frame(width: 2).frame(maxHeight: .infinity) }
                        }.frame(width: 10)
                        VStack(alignment: .leading, spacing: 2) { Text(r.d).font(.caption).foregroundStyle(.secondary); Text(r.t).font(.subheadline.weight(.semibold)) }.padding(.bottom, 14)
                        Spacer()
                    }
                }
            }.padding(16).v3Card()
        }
        if !v.last.isEmpty {
            V3Header(cat == 0 ? "Dernières séances" : "Dernières sorties")
            V3Group {
                ForEach(Array(v.last.enumerated()), id: \.offset) { i, l in
                    if i > 0 { V3Divider(inset: 62) }
                    Button { detail(l.id) } label: { V3Row(leading: Text(l.e).font(.system(size: 24)).frame(width: 34), title: l.t, subtitle: l.s) }.buttonStyle(V3PressStyle())
                }
            }
        }
    }

    func fmt(_ v: Double, _ f: String) -> String {
        switch f {
        case "pace": return v > 0 ? "\(Int(v) / 60):\(String(format: "%02d", Int(v) % 60))" : ""
        case "km1": return Fmt.num(v, v < 10 ? 1 : 0)
        case "kmh": return Fmt.num(v, 1)
        case "t": return v >= 1000 ? Fmt.num(v / 1000) + " t" : Fmt.num(v, 0)
        default: return Fmt.num(v, 0)
        }
    }
    func chart(_ c: V3.PVChart, color: Color) -> some View {
        let inv = c.inv ?? false
        let vals = c.v.filter { $0 > 0 }
        let top = (vals.max() ?? 1), low = (vals.min() ?? 0)
        func h(_ v: Double) -> Double { guard v > 0 else { return 0 }; return inv ? (top - v) + (top - low) * 0.35 + 1 : v }
        return VStack(alignment: .leading, spacing: 8) {
            Text(c.t).font(.headline)
            Chart {
                ForEach(Array(c.v.enumerated()), id: \.offset) { i, v in
                    BarMark(x: .value("x", "\(i)·\(c.x.indices.contains(i) ? c.x[i] : "")"), y: .value("y", h(v)), width: .ratio(0.62))
                        .foregroundStyle(i == c.v.count - 1 ? color : color.opacity(0.4)).cornerRadius(4)
                        .annotation(position: .top) { if v > 0 { Text(fmt(v, c.f)).font(.system(size: 9, weight: .medium, design: .rounded)).foregroundStyle(.secondary) } }
                }
                if let g = c.goal, g > 0 { RuleMark(y: .value("objectif", g)).foregroundStyle(V3C.green).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3])) }
            }
            .chartYAxis(.hidden)
            .chartXAxis { AxisMarks { v in AxisValueLabel { if let s = v.as(String.self) { Text(String(s.split(separator: "·").last ?? "")).font(.system(size: 9)) } } } }
            .frame(height: 120)
            if !c.n.isEmpty { Text(c.n).font(.caption).foregroundStyle(.secondary) }
        }.padding(16).v3Card()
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
                            if !gear.isEmpty { Text("\(gear.count)").font(.system(size: 11, weight: .heavy)).foregroundStyle(.white).frame(width: 18, height: 18).background(V3C.accent, in: Circle()).offset(x: 4, y: -4) }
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
