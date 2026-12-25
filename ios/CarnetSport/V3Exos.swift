import SwiftUI
import Charts

/// Liste de tous les exercices de muscu déjà faits, avec la courbe de progression et le record.
struct V3ExosPage: View {
    let d: V3
    @State private var q = ""
    var list: [V3.ExoItem] {
        let all = d.pv.gym?.exos ?? []
        let s = q.trimmingCharacters(in: .whitespaces).folding(options: .diacriticInsensitive, locale: .current).lowercased()
        return s.isEmpty ? all : all.filter { ($0.n + " " + $0.m).folding(options: .diacriticInsensitive, locale: .current).lowercased().contains(s) }
    }
    var body: some View {
        V3Page(title: "Par exercice") {
            if (d.pv.gym?.exos ?? []).isEmpty {
                Text("Ici, tu retrouveras chaque exercice de muscu que tu as fait, avec ta courbe de progression et ton record. Ça se remplit tout seul à chaque séance.")
                    .foregroundStyle(.secondary).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            } else {
                V3Group {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { V3Divider(inset: 70) }
                        NavigationLink(value: V3Route.exercise(e.id)) { row(e) }.buttonStyle(V3PressStyle())
                    }
                }
            }
        }
        .searchable(text: $q, prompt: "Chercher un exercice")
    }
    func row(_ e: V3.ExoItem) -> some View {
        HStack(spacing: 12) {
            BodyPair(muscles: e.m.isEmpty ? [] : [e.m], height: 46).frame(width: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.n).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(1)
                Text("\(Fmt.shortDate(e.at)) · \(e.count) séance\(e.count > 1 ? "s" : "")\(e.rec.isEmpty ? "" : " · record " + e.rec)").font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 6)
            if e.spark.count > 1 { V3Spark(values: e.spark).frame(width: 64, height: 26) }
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
        }.padding(.horizontal, 14).frame(minHeight: 66).contentShape(Rectangle())
    }
}

struct V3Spark: View {
    let values: [Double]
    var body: some View {
        Chart(Array(values.enumerated()), id: \.offset) { i, v in
            LineMark(x: .value("i", i), y: .value("v", v)).foregroundStyle(V3C.accent).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round)).interpolationMethod(.monotone)
        }
        .chartXAxis(.hidden).chartYAxis(.hidden)
        .chartYScale(domain: (values.min() ?? 0)...max((values.max() ?? 1), (values.min() ?? 0) + 0.1))
    }
}

/// Détail d'un exercice : meilleure série, courbe à parcourir au doigt, record et 1RM estimé, toutes les séances.
struct V3ExoPage: View {
    let id: String
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var sel: Date?
    @State private var detail: IDBox?
    var body: some View {
        Group {
            if let e = store.exos[id] { content(e) }
            else { ProgressView().frame(maxWidth: .infinity, minHeight: 300) }
        }
        .navigationTitle(store.exos[id]?.n ?? "Exercice").navigationBarTitleDisplayMode(.inline)
        .onAppear { ui.command("exo", id) }
        .sheet(item: $detail) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
    }

    func content(_ e: V3.Exo) -> some View {
        let pts = e.pts ?? []
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.n).font(.title.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
                    if let s = e.since { Text("\(pts.count) séance\(pts.count > 1 ? "s" : "") notée\(pts.count > 1 ? "s" : "") depuis le \(Fmt.shortDate(s))").foregroundStyle(.secondary) }
                }
                hero(e, pts)
                V3ProgressionLink(id: id)
                if let r = e.rec { record(r) }
                if let h = e.hist, !h.isEmpty { sessions(h) }
            }.padding(.horizontal, 16).padding(.bottom, 120)
        }.scrollIndicators(.hidden)
    }

    func hero(_ e: V3.Exo, _ pts: [V3.ExoPt]) -> some View {
        let dates = pts.map { Date(timeIntervalSince1970: $0.t / 1000) }
        let at: Int? = sel.flatMap { s in dates.indices.min { abs(dates[$0].timeIntervalSince(s)) < abs(dates[$1].timeIntervalSince(s)) } }
        let kgs = pts.map(\.kg)
        let lo = (kgs.min() ?? 0), hi = (kgs.max() ?? 1)
        let pad = max((hi - lo) * 0.15, 2)
        return VStack(alignment: .leading, spacing: 10) {
            Text(at == nil ? "MEILLEURE SÉRIE" : "LE \(Fmt.shortDate(pts[at!].t).uppercased())").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline) {
                if let i = at { Text("\(Fmt.num(pts[i].kg)) kg × \(pts[i].r)").font(.system(size: 40, weight: .heavy, design: .rounded)) }
                else if let b = e.best { Text("\(Fmt.num(b.kg)) kg × \(b.r)").font(.system(size: 40, weight: .heavy, design: .rounded)) }
                Spacer()
                if let dl = e.delta, pts.count > 1, at == nil {
                    Text("\(dl >= 0 ? "+" : "−")\(Fmt.num(abs(dl))) kg").font(.subheadline.weight(.bold)).foregroundStyle(dl >= 0 ? V3C.green : .red)
                        .padding(.horizontal, 12).frame(height: 32).background((dl >= 0 ? V3C.green : .red).opacity(0.15), in: Capsule())
                }
            }
            if pts.count > 1 {
                Chart {
                    ForEach(Array(pts.enumerated()), id: \.offset) { i, p in
                        AreaMark(x: .value("date", dates[i]), yStart: .value("bas", lo - pad), yEnd: .value("kg", p.kg))
                            .foregroundStyle(LinearGradient(colors: [V3C.accent.opacity(0.32), V3C.accent.opacity(0)], startPoint: .top, endPoint: .bottom)).interpolationMethod(.monotone)
                        LineMark(x: .value("date", dates[i]), y: .value("kg", p.kg)).foregroundStyle(V3C.accent).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round)).interpolationMethod(.monotone)
                        PointMark(x: .value("date", dates[i]), y: .value("kg", p.kg)).foregroundStyle(V3C.accent).symbolSize(at == i ? 110 : 36)
                    }
                    if let i = at { RuleMark(x: .value("sel", dates[i])).foregroundStyle(V3C.ink.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1)) }
                }
                .chartXSelection(value: $sel)
                .chartYScale(domain: (lo - pad)...(hi + pad))
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) { v in AxisValueLabel { if let d = v.as(Date.self) { Text(Fmt.shortDate(d.timeIntervalSince1970 * 1000)) } } } }
                .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { v in AxisGridLine(); AxisValueLabel { if let d = v.as(Double.self) { Text("\(Int(d))") } } } }
                .frame(height: 210)
                .sensoryFeedback(.selection, trigger: at)
                Text("Meilleure série à chaque séance (kg). Glisse ton doigt sur la courbe.").font(.caption2).foregroundStyle(.secondary)
            }
        }.padding(18).v3Card()
    }

    func record(_ r: V3.ExoRec) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                V3Glyph("🏆", size: 38).v3Cheer()
                VStack(alignment: .leading, spacing: 3) {
                    Text("Record : \(Fmt.num(r.kg)) kg × \(r.r)").font(.title3.weight(.heavy))
                    Text("le \(Fmt.shortDate(r.t))").font(.subheadline).foregroundStyle(V3C.ink.opacity(0.8))
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(V3C.light ? Color(red: 1, green: 0.95, blue: 0.8) : Color(red: 0.31, green: 0.22, blue: 0.07), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color(red: 0.93, green: 0.75, blue: 0.3), lineWidth: 1.5))
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("1RM estimé").font(.caption).foregroundStyle(.secondary)
                    Text("\(Fmt.num(r.e1)) kg").v3Rounded(24, .bold)
                    Text("ta charge max sur 1 répétition").font(.caption2).foregroundStyle(.secondary)
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
                if r.bw > 0 {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Par rapport à ton poids").font(.caption).foregroundStyle(.secondary)
                        Text("× \(Fmt.num(r.bw, 2))").v3Rounded(24, .bold)
                        Text("record ÷ ton poids").font(.caption2).foregroundStyle(.secondary)
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
                }
            }
        }
    }

    func sessions(_ h: [V3.ExoSess]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            V3Header("Toutes les séances")
            V3Group {
                ForEach(Array(h.enumerated()), id: \.offset) { i, s in
                    if i > 0 { V3Divider() }
                    Button { detail = IDBox(id: s.lid) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(Fmt.shortDate(s.t)).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink)
                                Spacer()
                                Text("\(Fmt.num(s.vol, 0)) kg").v3Rounded(16, .bold).foregroundStyle(V3C.ink)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            V3Flow(spacing: 6) {
                                ForEach(Array(s.sets.enumerated()), id: \.offset) { _, x in
                                    Text("\(Fmt.num(x.kg))×\(x.r)").v3Rounded(15, .medium).foregroundStyle(x.w ? .secondary : .primary)
                                        .padding(.horizontal, 10).frame(height: 30).background(V3C.ink.opacity(x.w ? 0.05 : 0.1), in: RoundedRectangle(cornerRadius: 9))
                                }
                            }
                        }.padding(14).contentShape(Rectangle())
                    }.buttonStyle(V3PressStyle())
                }
            }
            Text("En gris : les séries d'échauffement. Touche une séance pour la voir en entier.").font(.caption2).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
    }
}

/// Mise en page qui passe à la ligne (pour les séries).
struct V3Flow: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320; var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews { let z = s.sizeThatFits(.unspecified); if x + z.width > w && x > 0 { x = 0; y += row + spacing; row = 0 }; x += z.width + spacing; row = max(row, z.height) }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, row: CGFloat = 0
        for s in subviews { let z = s.sizeThatFits(.unspecified); if x + z.width > b.maxX && x > b.minX { x = b.minX; y += row + spacing; row = 0 }; s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(z)); x += z.width + spacing; row = max(row, z.height) }
    }
}
