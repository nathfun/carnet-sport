import SwiftUI
import MapKit
import Charts

/// Palette « plus lent → plus rapide », comme Garmin.
enum V3Heat {
    static let colors: [Color] = [
        Color(red: 0.12, green: 0.25, blue: 0.62), Color(red: 0.16, green: 0.40, blue: 0.85), Color(red: 0.33, green: 0.60, blue: 0.95),
        Color(red: 0.45, green: 0.75, blue: 0.30), Color(red: 0.62, green: 0.80, blue: 0.22), Color(red: 0.96, green: 0.80, blue: 0.30),
        Color(red: 0.93, green: 0.55, blue: 0.20), Color(red: 0.88, green: 0.35, blue: 0.18), Color(red: 0.80, green: 0.18, blue: 0.16)]
    static var legend: LinearGradient { LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing) }
}

/// Mesure affichable sur le tracé et dans les graphiques.
enum V3Metric: String, CaseIterable, Identifiable {
    case speed, hr, alt, power
    var id: String { rawValue }
    func label(_ run: Bool) -> String { switch self { case .speed: return run ? "Allure" : "Vitesse"; case .hr: return "Cardio"; case .alt: return "Altitude"; case .power: return "Puissance" } }
}

/// Toutes les séries d'une sortie, alignées point par point, avec la distance en km.
struct V3Series {
    let r: V3Store.Route
    let km: [Double]
    let n: Int
    init(_ r: V3Store.Route) {
        self.r = r
        n = r.t.count
        km = r.d.count == r.t.count ? r.d.map { max(0, $0) / 1000 } : (0..<r.t.count).map { Double($0) }
    }
    func raw(_ m: V3Metric) -> [Double] { switch m { case .speed: return r.v; case .hr: return r.hr; case .alt: return r.alt; case .power: return r.w } }
    func has(_ m: V3Metric) -> Bool { let a = raw(m); return a.count == n && a.filter { m == .alt ? $0 != -1 : $0 > 0 }.count > n / 3 }
    /// Valeur affichée (allure en s/km, vitesse en km/h), lissée sur quelques points.
    func values(_ m: V3Metric) -> [Double?] {
        let a = raw(m); guard a.count == n else { return [] }
        let ok: (Double) -> Bool = { m == .alt ? $0 != -1 : (m == .speed ? $0 > (r.run ? 1.2 : 0.5) : $0 > (m == .hr ? 40 : 0)) }
        let half = m == .alt ? 0 : (m == .power ? 4 : 2)
        return (0..<n).map { i in
            guard ok(a[i]) else { return nil }
            var s = 0.0, c = 0.0
            for j in max(0, i - half)...min(n - 1, i + half) where ok(a[j]) { s += a[j]; c += 1 }
            let v = s / c
            if m == .speed { return r.run ? 1000 / v : v * 3.6 }
            return v
        }
    }
    func index(at x: Double) -> Int {
        var lo = 0, hi = max(0, km.count - 1)
        while lo < hi { let mid = (lo + hi) / 2; if km[mid] < x { lo = mid + 1 } else { hi = mid } }
        return lo
    }
    var coords: [CLLocationCoordinate2D?] { r.ll.map { $0.count >= 2 && ($0[0] != 0 || $0[1] != 0) ? CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) : nil } }
}

func v3hms(_ s: Double) -> String { let v = Int(s.rounded()); return v >= 3600 ? "\(v / 3600):\(String(format: "%02d", v % 3600 / 60)):\(String(format: "%02d", v % 60))" : "\(v / 60):\(String(format: "%02d", v % 60))" }

/// Détail d'une course ou d'une sortie vélo : carte colorée (agrandissable), chiffres, graphiques à parcourir au doigt,
/// zones, temps intermédiaires et meilleurs efforts.
struct V3ActivityDetail: View {
    let r: V3Store.Route
    let S: V3Series
    @State private var sel: Double?
    @State private var bigMap = false
    @State private var overlay: V3Metric = .speed
    init(r: V3Store.Route) { self.r = r; S = V3Series(r) }
    private var tint: Color { r.run ? .blue : V3C.green }
    private var selIdx: Int? { sel.map { S.index(at: $0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if S.coords.compactMap({ $0 }).count > 1 {
                Button { bigMap = true } label: {
                    RouteMap(S: S, metric: S.has(overlay) ? overlay : .speed, sel: selIdx, interactive: false)
                        .frame(height: 260).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(alignment: .bottomLeading) { legend.padding(10) }
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right").font(.footnote.weight(.bold))
                                .frame(width: 34, height: 34).foregroundStyle(V3C.ink).v3Glass(Circle()).padding(10)
                        }
                }.buttonStyle(V3PressStyle())
                overlayPicker
            }
            tiles
            V3Header("Glisse ton doigt sur une courbe")
            if S.has(.speed) { V3RouteChart(S: S, metric: .speed, sel: $sel) }
            if S.has(.hr) { V3RouteChart(S: S, metric: .hr, sel: $sel, avg: r.hrAvg) }
            if S.has(.alt) { V3RouteChart(S: S, metric: .alt, sel: $sel) }
            if S.has(.power) { V3RouteChart(S: S, metric: .power, sel: $sel, avg: r.watts) }
            zones
            if !r.splits.isEmpty { splits }
            if !r.efforts.isEmpty {
                V3Header("Meilleurs efforts")
                V3Group {
                    ForEach(Array(r.efforts.enumerated()), id: \.offset) { i, e in
                        if i > 0 { V3Divider() }
                        HStack { Text(e.n).font(.subheadline.weight(.semibold)); if e.pr { Text(symbol: "trophy.fill", "Record").font(.caption2.weight(.heavy)).foregroundStyle(V3C.accent) }; Spacer()
                            if (e.dist ?? 0) > 0 { Text(v3hms(e.sec / ((e.dist ?? 1) / 1000)) + " /km").font(.footnote).foregroundStyle(.secondary).monospacedDigit() }
                            Text(v3hms(e.sec)).v3Rounded(17) }
                            .padding(.horizontal, 16).frame(minHeight: 46)
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $bigMap) { V3BigMap(S: S, overlay: $overlay, sel: $sel) }
    }

    var legend: some View {
        HStack(spacing: 6) {
            Text(overlay == .alt ? "Bas" : "Plus lent").font(.caption2.weight(.semibold))
            Capsule().fill(V3Heat.legend).frame(width: 70, height: 6)
            Text(overlay == .alt ? "Haut" : overlay == .speed ? "Plus rapide" : "Plus intense").font(.caption2.weight(.semibold))
        }.padding(.horizontal, 10).frame(height: 26).foregroundStyle(V3C.ink).v3Glass(Capsule())
    }
    var overlayPicker: some View {
        let ms = V3Metric.allCases.filter { S.has($0) }
        return Group { if ms.count > 1 {
            Picker("Couleurs du tracé", selection: $overlay) { ForEach(ms) { Text($0.label(r.run)).tag($0) } }.pickerStyle(.segmented)
        } }
    }

    var tiles: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            V3Tile(emoji: "📏", value: Fmt.num(r.dist / 1000, 2), unit: " km", label: "distance")
            V3Tile(emoji: "⏱️", value: v3hms(r.moving), label: "en mouvement")
            if r.run { V3Tile(emoji: "⚡️", value: r.dist > 0 ? v3hms(r.moving / (r.dist / 1000)) : "—", unit: " /km", label: "allure moyenne") }
            else { V3Tile(emoji: "⚡️", value: r.moving > 0 ? Fmt.num(r.dist / r.moving * 3.6) : "—", unit: " km/h", label: "vitesse moyenne") }
            V3Tile(emoji: "⛰️", value: "\(Int(r.elev))", unit: " m", label: "dénivelé +")
            if r.hrAvg > 0 { V3Tile(emoji: "❤️", value: "\(Int(r.hrAvg))", unit: " bpm", label: "FC moyenne") }
            if r.hrMax > 0 { V3Tile(emoji: "🔥", value: "\(Int(r.hrMax))", unit: " bpm", label: "FC max") }
            if r.cad > 0 { V3Tile(emoji: "🦶", value: "\(Int(r.cad))", unit: r.run ? " pas/min" : " tr/min", label: "cadence") }
            if !r.run && r.vMax > 0 { V3Tile(emoji: "🚀", value: Fmt.num(r.vMax * 3.6), unit: " km/h", label: "vitesse max") }
            if r.watts > 0 { V3Tile(emoji: "⚙️", value: "\(Int(r.watts))", unit: " W", label: "puissance moy.") }
            if r.cal > 0 { V3Tile(emoji: "🍽️", value: "\(Int(r.cal))", unit: " kcal", label: "dépensées") }
            if r.elapsed > r.moving + 30 { V3Tile(emoji: "⏱️", value: v3hms(r.elapsed), label: "temps total") }
        }
    }

    @ViewBuilder var zones: some View {
        ForEach(Array(r.zones.enumerated()), id: \.offset) { _, z in V3ZoneCard(z: z) }
        if !r.run && !S.has(.power) {
            Text(symbol: "gearshape.fill", "Pas de puissance sur cette sortie : les zones de puissance apparaissent avec un capteur de puissance.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
        } else if !r.run && r.ftp <= 0 {
            Text(symbol: "gearshape.fill", "Règle ta FTP dans Réglages › Profil sportif pour voir tes zones de puissance.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
    }

    /// Première moitié contre deuxième moitié, sur les kilomètres entiers d'une course.
    private var verdict: String? {
        let full = r.splits.filter { $0.km > 0.95 && $0.sec > 0 }
        guard r.run, full.count >= 4 else { return nil }
        func pace(_ l: ArraySlice<V3Store.Split>) -> Double { l.reduce(0) { $0 + $1.sec } / max(0.01, l.reduce(0) { $0 + $1.km }) }
        let half = full.count / 2, gain = Int((pace(full.prefix(half)) - pace(full.suffix(from: half))).rounded())
        if gain > 3 { return "Deuxième moitié plus rapide de \(gain) s/km : bien géré." }
        if gain < -8 { return "Tu as ralenti de \(-gain) s/km en deuxième moitié : pars un peu moins vite la prochaine fois." }
        return "Allure régulière du début à la fin."
    }

    var splits: some View {
        let sp = r.splits
        let speeds = sp.map { $0.sec > 0 ? $0.km / $0.sec : 0 }
        let top = speeds.max() ?? 1
        let fast = speeds.firstIndex(of: top) ?? -1
        let slow = speeds.firstIndex(of: speeds.filter { $0 > 0 }.min() ?? 0) ?? -1
        return VStack(alignment: .leading, spacing: 8) {
            V3Header("Temps intermédiaires")
            VStack(spacing: 6) {
                ForEach(Array(sp.enumerated()), id: \.offset) { i, x in
                    HStack(spacing: 10) {
                        Text(r.run ? (x.km < 0.97 ? Fmt.num(x.km, 2) : "\(i + 1)") : Fmt.num(sp.prefix(i + 1).reduce(0) { $0 + $1.km }, 0) + " km").v3Rounded(14).foregroundStyle(.secondary).frame(width: 44, alignment: .leading)
                        Text(r.run ? v3hms(x.sec / max(x.km, 0.01)) : Fmt.num(speeds[i] * 3600)).v3Rounded(16).frame(width: 54, alignment: .leading)
                        GeometryReader { g in
                            Capsule().fill(i == fast ? V3C.accent : i == slow ? Color.gray : tint.opacity(0.55)).frame(width: max(6, g.size.width * CGFloat(speeds[i] / max(top, 0.0001))))
                        }.frame(height: 10)
                        if x.elev != 0 { Text("\(x.elev > 0 ? "+" : "")\(Int(x.elev)) m").font(.caption2).foregroundStyle(.secondary).frame(width: 46, alignment: .trailing) }
                        if x.hr > 0 { Text("\(Int(x.hr))").v3Rounded(12, .medium).foregroundStyle(.red.opacity(0.8)).frame(width: 30, alignment: .trailing) }
                    }.frame(height: 24)
                }
            }.padding(16).v3Card()
            if fast >= 0 { Text("En orange le plus rapide, en gris le plus lent.").font(.caption).foregroundStyle(.secondary) }
            if let v = verdict { Text(v).font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
        }
    }
}

/// Graphique d'une série en fonction de la distance, à parcourir au doigt.
struct V3RouteChart: View {
    let S: V3Series
    let metric: V3Metric
    @Binding var sel: Double?
    var avg: Double = 0
    var height: CGFloat = 150
    var compact = false
    struct P: Identifiable { let id: Int; let x: Double; let y: Double }
    var color: Color { switch metric { case .speed: return S.r.run ? .blue : V3C.green; case .hr: return .red; case .alt: return .gray; case .power: return .yellow } }
    var unit: String { switch metric { case .speed: return S.r.run ? " /km" : " km/h"; case .hr: return " bpm"; case .alt: return " m"; case .power: return " W" } }
    var title: String { switch metric { case .speed: return S.r.run ? "Allure" : "Vitesse"; case .hr: return "Fréquence cardiaque"; case .alt: return "Altitude"; case .power: return "Puissance" } }
    func fmt(_ v: Double) -> String { metric == .speed && S.r.run ? v3hms(v) : metric == .speed ? Fmt.num(v) : "\(Int(v.rounded()))" }
    /// Mon allure visée, en pointillé vert sur les courses.
    private var goal: Double { metric == .speed && S.r.run && !compact ? S.r.goal : 0 }
    /// Les zones cardiaques en fond, de Z1 (gris) à Z5 (rouge).
    @ChartContentBuilder private func bands(_ low: Double, _ high: Double) -> some ChartContent {
        ForEach(zoneBands(low, high)) { b in
            RectangleMark(yStart: .value("bas", b.from), yEnd: .value("haut", b.to)).foregroundStyle(V3ZoneCard.hrC[b.id].opacity(0.13))
        }
    }
    struct Band: Identifiable { let id: Int; let from: Double; let to: Double }
    private func zoneBands(_ low: Double, _ high: Double) -> [Band] {
        guard metric == .hr, !compact, let b = S.r.zones.first(where: { $0.k == "hr" })?.b, b.count == 4 else { return [] }
        let edges = [0] + b + [300]
        return (0..<5).compactMap { i in
            let from = max(edges[i], low), to = min(edges[i + 1], high)
            return to > from ? Band(id: i, from: from, to: to) : nil
        }
    }
    var pts: [P] {
        let vals = S.values(metric); guard !vals.isEmpty else { return [] }
        let step = max(1, vals.count / 320)
        return stride(from: 0, to: vals.count, by: step).compactMap { i in vals[i].map { P(id: i, x: S.km[i], y: $0) } }
    }
    var body: some View {
        let p = pts
        let ys = p.map(\.y).sorted()
        let lo = ys.isEmpty ? 0 : ys[Int(Double(ys.count - 1) * (metric == .speed && S.r.run ? 0.02 : 0))]
        let hi = ys.isEmpty ? 1 : ys[Int(Double(ys.count - 1) * (metric == .speed && S.r.run ? 0.98 : 1))]
        let pad = max((hi - lo) * 0.08, 1)
        let invert = metric == .speed && S.r.run
        let at: P? = sel.flatMap { x in p.min { abs($0.x - x) < abs($1.x - x) } }
        let mean = p.isEmpty ? 0 : (avg > 0 ? (metric == .speed && !S.r.run ? avg * 3.6 : avg) : p.map(\.y).reduce(0, +) / Double(p.count))
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(compact ? .subheadline.weight(.semibold) : .headline)
                Spacer()
                if let a = at {
                    Text(fmt(a.y) + unit).v3Rounded(compact ? 15 : 18, .bold).foregroundStyle(color == .gray ? .white : color)
                    Text("· \(Fmt.num(a.x, 2)) km").font(.caption).foregroundStyle(.secondary)
                } else if !compact {
                    Text("moy. " + fmt(mean) + unit).font(.caption).foregroundStyle(.secondary)
                }
            }
            Chart {
                bands(lo - pad, hi + pad)
                if goal > lo - pad && goal < hi + pad {
                    RuleMark(y: .value("objectif", goal)).foregroundStyle(V3C.green).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .annotation(position: .top, alignment: .trailing) { Text("objectif").font(.caption2.weight(.bold)).foregroundStyle(V3C.green) }
                }
                ForEach(p) { q in
                    if metric == .alt {
                        AreaMark(x: .value("km", q.x), yStart: .value("bas", lo - pad), yEnd: .value("v", q.y)).foregroundStyle(color.opacity(0.35).gradient)
                    }
                    LineMark(x: .value("km", q.x), y: .value("v", min(max(q.y, lo - pad), hi + pad))).foregroundStyle(color).lineStyle(StrokeStyle(lineWidth: 1.6)).interpolationMethod(.monotone)
                }
                if metric != .alt && !compact { RuleMark(y: .value("moy", mean)).foregroundStyle(V3C.ink.opacity(0.35)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])) }
                if let a = at {
                    RuleMark(x: .value("sel", a.x)).foregroundStyle(V3C.ink.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 1))
                    PointMark(x: .value("sel", a.x), y: .value("v", min(max(a.y, lo - pad), hi + pad))).foregroundStyle(color == .gray ? .white : color).symbolSize(60)
                }
            }
            .chartXSelection(value: $sel)
            .chartXScale(domain: 0...(S.km.last ?? 1))
            .chartYScale(domain: invert ? [hi + pad, lo - pad] : [lo - pad, hi + pad])
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) { v in AxisGridLine(); if !compact { AxisValueLabel { if let d = v.as(Double.self) { Text("\(Fmt.num(d, 0)) km") } } } } }
            .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: compact ? 2 : 4)) { v in AxisGridLine(); AxisValueLabel { if let d = v.as(Double.self) { Text(fmt(d)) } } } }
            .frame(height: height)
            .sensoryFeedback(.selection, trigger: at?.id)
        }
        .padding(compact ? 12 : 16).v3Card()
    }
}

/// Carte du parcours (Apple Plans) avec le tracé coloré selon la vitesse, le cardio, l'altitude ou la puissance.
struct RouteMap: View {
    let S: V3Series
    let metric: V3Metric
    var sel: Int?
    let interactive: Bool
    struct Seg { let pts: [CLLocationCoordinate2D]; let c: Int }
    var segs: [Seg] {
        let cs = S.coords
        let vals = S.values(metric)
        guard vals.count == cs.count, cs.count > 1 else {
            return [Seg(pts: cs.compactMap { $0 }, c: 4)]
        }
        let ys = vals.compactMap { $0 }.sorted()
        guard ys.count > 10 else { return [Seg(pts: cs.compactMap { $0 }, c: 4)] }
        let lo = ys[Int(Double(ys.count - 1) * 0.05)], hi = ys[Int(Double(ys.count - 1) * 0.95)]
        let invert = metric == .speed && S.r.run // allure : plus petit = plus rapide
        func bucket(_ v: Double?) -> Int {
            guard let v, hi > lo else { return 4 }
            var f = (v - lo) / (hi - lo); if invert { f = 1 - f }
            return min(8, max(0, Int(f * 9)))
        }
        var out: [Seg] = []; var cur: [CLLocationCoordinate2D] = []; var cb = -1
        for i in 0..<cs.count {
            guard let c = cs[i] else { continue }
            let b = bucket(vals[i])
            if b != cb && !cur.isEmpty { cur.append(c); out.append(Seg(pts: cur, c: cb)); cur = [] }
            cur.append(c); cb = b
        }
        if cur.count > 1 { out.append(Seg(pts: cur, c: cb)) }
        return out
    }
    var body: some View {
        let ss = segs
        let cs = S.coords
        Map(initialPosition: .automatic, interactionModes: interactive ? .all : []) {
            ForEach(Array(ss.enumerated()), id: \.offset) { _, s in
                MapPolyline(coordinates: s.pts).stroke(V3C.ink.opacity(0.9), style: StrokeStyle(lineWidth: interactive ? 8 : 6.5, lineCap: .round, lineJoin: .round))
            }
            ForEach(Array(ss.enumerated()), id: \.offset) { _, s in
                MapPolyline(coordinates: s.pts).stroke(V3Heat.colors[s.c], style: StrokeStyle(lineWidth: interactive ? 5 : 4, lineCap: .round, lineJoin: .round))
            }
            if let a = cs.compactMap({ $0 }).first { Annotation("", coordinate: a) { Image(systemName: "play.circle.fill").font(.title3).foregroundStyle(.white, V3C.green) } }
            if let b = cs.compactMap({ $0 }).last { Annotation("", coordinate: b) { Image(systemName: "flag.checkered.circle.fill").font(.title3).foregroundStyle(.white, .black) } }
            if let i = sel, i < cs.count, let c = cs[i] {
                Annotation("", coordinate: c) { Circle().fill(V3C.accent).frame(width: 18, height: 18).overlay(Circle().stroke(.white, lineWidth: 3)).shadow(radius: 3) }
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControls { if interactive { MapCompass(); MapScaleView(); MapPitchToggle() } }
    }
}

/// Carte en plein écran : zoom, déplacement, couleurs au choix, et une courbe en bas pour se balader sur le parcours.
struct V3BigMap: View {
    let S: V3Series
    @Binding var overlay: V3Metric
    @Binding var sel: Double?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let ms = V3Metric.allCases.filter { S.has($0) }
        ZStack {
            RouteMap(S: S, metric: S.has(overlay) ? overlay : .speed, sel: sel.map { S.index(at: $0) }, interactive: true).ignoresSafeArea()
            VStack(spacing: 10) {
                HStack {
                    if ms.count > 1 {
                        Menu {
                            Picker("Couleurs du tracé", selection: $overlay) { ForEach(ms) { Text($0.label(S.r.run)).tag($0) } }
                        } label: {
                            Label(overlay.label(S.r.run), systemImage: "square.3.layers.3d").font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14).frame(height: 40).foregroundStyle(.white).v3Glass(Capsule(), interactive: true)
                        }
                    }
                    Spacer()
                    V3RoundButton(symbol: "xmark") { dismiss() }
                }
                Spacer()
                HStack(spacing: 6) {
                    Text(overlay == .alt ? "Bas" : "Plus lent").font(.caption2.weight(.semibold))
                    Capsule().fill(V3Heat.legend).frame(width: 110, height: 7)
                    Text(overlay == .alt ? "Haut" : overlay == .speed ? "Plus rapide" : "Plus intense").font(.caption2.weight(.semibold))
                }.padding(.horizontal, 12).frame(height: 30).foregroundStyle(.white).v3Glass(Capsule())
                if S.has(overlay) || S.has(.speed) {
                    V3RouteChart(S: S, metric: S.has(overlay) ? overlay : .speed, sel: $sel, height: 80, compact: true)
                }
            }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 4)
        }
        .preferredColorScheme(.dark)
    }
}

/// Temps passé dans chaque zone (cardio, allure ou puissance).
struct V3ZoneCard: View {
    let z: V3Store.Zone
    static let hrC: [Color] = [.gray, .blue, V3C.green, .orange, .red]
    static let sixC: [Color] = [.gray, .blue, V3C.green, .yellow, .orange, .red]
    var title: String { switch z.k { case "hr": return "Zones de fréquence cardiaque"; case "pace": return "Zones d'allure"; default: return "Zones de puissance" } }
    var names: [String] {
        switch z.k {
        case "hr": return ["Récupération", "Endurance", "Tempo", "Seuil", "Anaérobie"]
        case "pace": return ["Endurance", "Modéré", "Tempo", "Seuil", "VO2 max", "Anaérobie"]
        default: return ["Récup. active", "Endurance", "Tempo", "Seuil", "VO2 max", "Anaérobie"]
        }
    }
    func range(_ i: Int) -> String {
        let b = z.b
        switch z.k {
        case "pace":
            guard b.count >= 5 else { return "" }
            if i == 0 { return "> \(v3hms(b[0]))" }; if i == 5 { return "< \(v3hms(b[4]))" }
            return "\(v3hms(b[i]))–\(v3hms(b[i - 1]))"
        default:
            let u = z.k == "hr" ? " bpm" : " W"
            guard b.count >= names.count - 1 else { return "" }
            if i == 0 { return "≤ \(Int(b[0]))\(u)" }; if i == names.count - 1 { return "> \(Int(b[i - 1]))\(u)" }
            return "\(Int(b[i - 1]) + 1)–\(Int(b[i]))\(u)"
        }
    }
    var body: some View {
        let tot = max(1, z.sec.reduce(0, +)), mx = max(1, z.sec.max() ?? 1)
        let cs = z.sec.count == 5 ? Self.hrC : Self.sixC
        VStack(alignment: .leading, spacing: 8) {
            V3Header(title)
            VStack(spacing: 10) {
                ForEach(Array(z.sec.enumerated()), id: \.offset) { i, s in
                    HStack(spacing: 10) {
                        Text("Z\(i + 1)").font(.caption.weight(.heavy)).foregroundStyle(.black).frame(width: 28, height: 22).background(cs[min(i, cs.count - 1)], in: RoundedRectangle(cornerRadius: 6))
                        VStack(alignment: .leading, spacing: 0) {
                            Text(i < names.count ? names[i] : "").font(.caption.weight(.semibold))
                            Text(range(i)).font(.caption2).foregroundStyle(.secondary)
                        }.frame(width: 96, alignment: .leading)
                        GeometryReader { g in Capsule().fill(cs[min(i, cs.count - 1)].opacity(0.85)).frame(width: max(4, g.size.width * CGFloat(s / max(mx, 0.0001)))) }.frame(height: 10)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("\(Int((s / tot * 100).rounded())) %").v3Rounded(14, .bold)
                            Text(v3hms(s)).font(.caption2).foregroundStyle(.secondary)
                        }.frame(width: 52, alignment: .trailing)
                    }
                }
            }.padding(16).v3Card()
            if !z.src.isEmpty { Text(z.src).font(.caption2).foregroundStyle(.secondary).padding(.horizontal, 4) }
        }
    }
}

/// Comparaison avec les sorties précédentes du même sport.
struct V3CardioCompare: View {
    let c: V3Store.Cmp
    struct B: Identifiable { let id: Int; let label: String; let v: Double; let me: Bool }
    var body: some View {
        let bars = c.rows.enumerated().map { i, r in B(id: i, label: Date(timeIntervalSince1970: r.t / 1000).formatted(.dateTime.day().month(.defaultDigits).locale(Locale(identifier: "fr_FR"))), v: r.v, me: r.me) }
        let vs = bars.map(\.v) + (c.goal > 0 ? [c.goal] : [])
        let lo = c.run ? (vs.min() ?? 0) - 15 : 0, hi = c.run ? (vs.max() ?? 1) + 10 : (vs.max() ?? 1) * 1.15
        VStack(alignment: .leading, spacing: 8) {
            V3Header("Par rapport à tes autres sorties")
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(c.notes.enumerated()), id: \.offset) { _, n in
                    HStack(alignment: .top, spacing: 10) { Text(n.first ?? "").font(.title3); Text(n.count > 1 ? n[1] : "").font(.subheadline).fixedSize(horizontal: false, vertical: true) }
                }
                Chart {
                    ForEach(bars) { b in
                        // pour l'allure, barre plus haute = plus rapide
                        BarMark(x: .value("date", b.label), y: .value("v", c.run ? hi - b.v : b.v), width: .ratio(0.62))
                            .foregroundStyle(b.me ? V3C.accent : V3C.ink.opacity(0.22)).cornerRadius(5)
                            .annotation(position: .top) { if b.me { Text(c.run ? v3hms(b.v) : Fmt.num(b.v)).font(.caption2.weight(.bold)).foregroundStyle(V3C.accent) } }
                    }
                    if c.run && c.goal > 0 { RuleMark(y: .value("objectif", hi - c.goal)).foregroundStyle(V3C.green).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4])) }
                }
                .chartYScale(domain: 0...(c.run ? hi - lo : hi))
                .chartYAxis(.hidden)
                .chartXAxis { AxisMarks { _ in AxisValueLabel().font(.caption2) } }
                .frame(height: 150)
                Text(c.run ? "Allure moyenne de tes dernières courses : plus la barre est haute, plus tu étais rapide.\(c.goal > 0 ? " En vert, ton objectif." : "") En orange : cette sortie." : "Vitesse moyenne de tes dernières sorties. En orange : cette sortie.").font(.caption2).foregroundStyle(.secondary)
            }.padding(16).v3Card()
        }
    }
}

// MARK: - Mensurations et pesées dans Moi

struct V3BodySection: View {
    let d: V3
    @ObservedObject var ui = PhoneUI.shared
    @State private var editing: IDBox?
    struct Day: Identifiable { let t: Double; var kg: Double = 0; var bras = 0.0, taille = 0.0, cuisses = 0.0, poitrine = 0.0; var id: String { String(Int(t)) } }
    private var days: [Day] {
        var map: [String: Day] = [:]
        let k: (Double) -> String = { Calendar.current.startOfDay(for: Date(timeIntervalSince1970: $0 / 1000)).description }
        for w in d.body.weights { var x = map[k(w.t)] ?? Day(t: w.t); x.kg = w.kg; map[k(w.t)] = x }
        for m in d.body.meas { var x = map[k(m.t)] ?? Day(t: m.t); if m.bras > 0 { x.bras = m.bras }; if m.taille > 0 { x.taille = m.taille }; if m.cuisses > 0 { x.cuisses = m.cuisses }; if m.poitrine > 0 { x.poitrine = m.poitrine }; map[k(m.t)] = x }
        return map.values.sorted { $0.t > $1.t }
    }
    func latest(_ f: (V3.Meas) -> Double) -> (Double, Double)? {
        let L = d.body.meas.filter { f($0) > 0 }.sorted { $0.t < $1.t }
        guard let last = L.last else { return nil }
        return (f(last), L.count > 1 ? f(last) - f(L[0]) : 0)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { V3Header("Mensurations"); Spacer(); Button { editing = IDBox(id: "new") } label: { Label("Mesure", systemImage: "plus").font(.subheadline.weight(.semibold)).frame(minHeight: 32).foregroundStyle(V3C.accentSoft) }.buttonStyle(.plain).padding(.trailing, 4) }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                ForEach([("💪", "Bras", latest { $0.bras }), ("〰️", "Taille", latest { $0.taille }), ("🦵", "Cuisses", latest { $0.cuisses }), ("🫁", "Poitrine", latest { $0.poitrine })], id: \.1) { m in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(glyph: "\(m.0) \(m.1)").font(.footnote).foregroundStyle(.secondary)
                        Text(m.2.map { Fmt.num($0.0) + " cm" } ?? "—").v3Rounded(22, .bold)
                        if let v = m.2, v.1 != 0 { Text("\(v.1 > 0 ? "+" : "−") \(Fmt.num(abs(v.1))) cm depuis le début").font(.caption2).foregroundStyle(.secondary) }
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading).v3Card(20)
                }
            }
            if !days.isEmpty {
                V3Header("Historique des pesées et mesures")
                V3Group {
                    ForEach(Array(days.prefix(12).enumerated()), id: \.element.id) { i, x in
                        if i > 0 { V3Divider() }
                        Button { editing = IDBox(id: x.id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Date(timeIntervalSince1970: x.t / 1000).formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year().locale(Locale(identifier: "fr_FR"))).capitalized).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink)
                                    let parts = [("bras", x.bras), ("taille", x.taille), ("cuisses", x.cuisses), ("poitrine", x.poitrine)].filter { $0.1 > 0 }.map { "\($0.0) \(Fmt.num($0.1))" }
                                    Text(parts.isEmpty ? "Poids seul" : parts.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(x.kg > 0 ? Fmt.num(x.kg) + " kg" : "—").v3Rounded(17)
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
                            }.padding(.horizontal, 16).frame(minHeight: 56).contentShape(Rectangle())
                        }.buttonStyle(V3PressStyle())
                    }
                }
            }
        }
        .sheet(item: $editing) { b in
            V3MeasureEditor(day: days.first { $0.id == b.id }, lastKg: d.me.weight) { v in ui.command("meas", "", extra: v) }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }
}

struct V3MeasureEditor: View {
    let day: V3BodySection.Day?
    let lastKg: Double
    let save: ([String: Any]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var kg: Double = 70
    @State private var vals: [String: String] = [:]
    @State private var sure = false
    let fields = [("bras", "Tour de bras"), ("taille", "Tour de taille"), ("cuisses", "Tour de cuisses"), ("poitrine", "Tour de poitrine")]
    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                Section("Poids") {
                    HStack {
                        V3RoundButton(symbol: "minus", size: 36) { kg = max(30, (kg * 10 - 1).rounded() / 10) }
                        Spacer()
                        Text("\(Fmt.num(kg)) kg").v3Rounded(30, .bold)
                        Spacer()
                        V3RoundButton(symbol: "plus", size: 36) { kg = min(300, (kg * 10 + 1).rounded() / 10) }
                    }
                    Stepper("Par 0,5 kg", value: $kg, in: 30...300, step: 0.5).font(.footnote)
                }
                Section {
                    ForEach(fields, id: \.0) { f in
                        HStack { Text(f.1); Spacer(); TextField("—", text: Binding(get: { vals[f.0] ?? "" }, set: { vals[f.0] = $0 })).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80); Text("cm").foregroundStyle(.secondary) }
                    }
                } header: { Text("Mensurations (facultatif)") } footer: { Text("Laisse vide ce que tu n'as pas mesuré.") }
                if day != nil {
                    Section {
                        Button(sure ? "Toucher encore pour supprimer" : "Supprimer cette mesure", role: .destructive) {
                            if !sure { sure = true; return }
                            save(["del": true, "orig": day!.t]); dismiss()
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden).background(V3Background())
            .navigationTitle(day == nil ? "Nouvelle mesure" : "Corriger").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        var v: [String: Any] = ["t": date.timeIntervalSince1970 * 1000, "kg": kg]
                        if let o = day?.t { v["orig"] = o }
                        for f in fields { if let x = Double((vals[f.0] ?? "").replacingOccurrences(of: ",", with: ".")), x > 0 { v[f.0] = x } }
                        Haptic.note(.success)
                        save(v); dismiss()
                    }.fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(V3C.scheme)
        .onAppear {
            if let x = day {
                date = Date(timeIntervalSince1970: x.t / 1000); kg = x.kg > 0 ? x.kg : (lastKg > 0 ? lastKg : 70)
                for (k, v) in [("bras", x.bras), ("taille", x.taille), ("cuisses", x.cuisses), ("poitrine", x.poitrine)] where v > 0 { vals[k] = Fmt.num(v) }
            } else { kg = lastKg > 0 ? lastKg : 70 }
        }
    }
}

// MARK: - Composition du corps (balance connectée via Apple Santé)

struct V3CompCard: View {
    let d: V3
    @ObservedObject var ui = PhoneUI.shared
    var body: some View {
        let c = (d.body.comp ?? []).sorted { $0.t < $1.t }
        VStack(alignment: .leading, spacing: 8) {
            V3Header("Composition")
            if let last = c.last {
                let first = c.first { $0.t > last.t - 90 * 864e5 } ?? c[0]
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        cell("Masse grasse", Fmt.num(last.fat) + " %", last.fat - first.fat, unit: " pt", goodDown: true)
                        if last.lean > 0 { cell("Masse maigre", Fmt.num(last.lean) + " kg", last.lean - first.lean, unit: " kg", goodDown: false) }
                        if last.bmi > 0 { cell("IMC", Fmt.num(last.bmi), 0, unit: "", goodDown: true) }
                    }
                    if c.count > 1 { V3Spark(values: c.suffix(30).map(\.fat)).frame(height: 54) }
                    Text("Dernière mesure le \(Fmt.shortDate(last.t)) · écarts sur 3 mois · depuis ta balance, via Apple Santé").font(.caption2).foregroundStyle(.secondary)
                }.padding(16).v3Card()
            } else {
                Button { ui.openSettings = true } label: {
                    HStack(spacing: 12) {
                        V3Glyph("⚖️", size: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Relie ta balance").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink)
                            Text("Masse grasse et masse maigre de Renpho, via Apple Santé").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }.padding(16).v3Card()
                }.buttonStyle(V3PressStyle())
            }
        }
    }
    func cell(_ t: String, _ v: String, _ delta: Double, unit: String, goodDown: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Text(v).v3Rounded(20, .bold).lineLimit(1).minimumScaleFactor(0.7)
            if abs(delta) >= 0.05 {
                Text("\(delta > 0 ? "+" : "−")\(Fmt.num(abs(delta)))\(unit)").font(.caption2.weight(.bold))
                    .foregroundStyle((delta < 0) == goodDown ? V3C.green : .orange)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
