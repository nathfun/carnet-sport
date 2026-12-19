import SwiftUI
import MapKit
import Charts

/// Détail d'une course ou d'une sortie vélo : carte (agrandissable), chiffres, temps intermédiaires,
/// graphiques d'allure ou de vitesse, de cardio et d'altitude, meilleurs efforts.
struct V3ActivityDetail: View {
    let r: V3Store.Route
    @State private var bigMap = false
    private var coords: [CLLocationCoordinate2D] { r.ll.compactMap { $0.count >= 2 ? CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) : nil } }
    private var tint: Color { r.run ? .blue : V3C.green }
    func mmss(_ s: Double) -> String { let v = Int(s.rounded()); return v >= 3600 ? "\(v / 3600):\(String(format: "%02d", v % 3600 / 60)):\(String(format: "%02d", v % 60))" : "\(v / 60):\(String(format: "%02d", v % 60))" }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if coords.count > 1 {
                Button { bigMap = true } label: {
                    RouteMap(coords: coords, tint: tint, interactive: false)
                        .frame(height: 230).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(alignment: .bottomTrailing) {
                            Label("Agrandir", systemImage: "arrow.up.left.and.arrow.down.right").font(.caption.weight(.semibold))
                                .padding(.horizontal, 10).frame(height: 30).foregroundStyle(.white).v3Glass(Capsule()).padding(10)
                        }
                }.buttonStyle(V3PressStyle())
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                V3Tile(emoji: "📏", value: Fmt.num(r.dist / 1000, 2), unit: " km", label: "distance")
                V3Tile(emoji: "⏱️", value: mmss(r.moving), label: "en mouvement")
                if r.run { V3Tile(emoji: "⚡️", value: r.dist > 0 ? mmss(r.moving / (r.dist / 1000)) : "—", unit: " /km", label: "allure moyenne") }
                else { V3Tile(emoji: "⚡️", value: r.moving > 0 ? Fmt.num(r.dist / r.moving * 3.6) : "—", unit: " km/h", label: "vitesse moyenne") }
                V3Tile(emoji: "⛰️", value: "\(Int(r.elev))", unit: " m", label: "dénivelé +")
                if r.hrAvg > 0 { V3Tile(emoji: "❤️", value: "\(Int(r.hrAvg))", unit: " bpm", label: "FC moyenne") }
                if r.hrMax > 0 { V3Tile(emoji: "🔥", value: "\(Int(r.hrMax))", unit: " bpm", label: "FC max") }
                if r.cad > 0 { V3Tile(emoji: "🦶", value: "\(Int(r.cad))", unit: r.run ? " pas/min" : " tr/min", label: "cadence") }
                if !r.run && r.vMax > 0 { V3Tile(emoji: "🚀", value: Fmt.num(r.vMax * 3.6), unit: " km/h", label: "vitesse max") }
                if r.watts > 0 { V3Tile(emoji: "⚙️", value: "\(Int(r.watts))", unit: " W", label: "puissance moy.") }
            }
            if !r.splits.isEmpty { splits }
            series
            if !r.efforts.isEmpty {
                V3Header("Meilleurs efforts")
                V3Group {
                    ForEach(Array(r.efforts.enumerated()), id: \.offset) { i, e in
                        if i > 0 { V3Divider() }
                        HStack { Text(e.n).font(.subheadline.weight(.semibold)); if e.pr { Text("PR").font(.caption2.weight(.heavy)).foregroundStyle(V3C.accent) }; Spacer(); Text(mmss(e.sec)).v3Rounded(17) }
                            .padding(.horizontal, 16).frame(minHeight: 46)
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $bigMap) {
            ZStack(alignment: .topTrailing) {
                RouteMap(coords: coords, tint: tint, interactive: true).ignoresSafeArea()
                V3RoundButton(symbol: "xmark") { bigMap = false }.padding(.top, 8).padding(.trailing, 16)
            }
        }
    }

    var splits: some View {
        let sp = r.splits
        let speeds = sp.map { $0.sec > 0 ? $0.km / $0.sec : 0 }
        let top = speeds.max() ?? 1
        let fast = speeds.firstIndex(of: top) ?? -1
        return VStack(alignment: .leading, spacing: 8) {
            V3Header("Temps intermédiaires")
            VStack(spacing: 6) {
                ForEach(Array(sp.enumerated()), id: \.offset) { i, x in
                    HStack(spacing: 10) {
                        Text(r.run ? (x.km < 0.97 ? Fmt.num(x.km, 2) : "\(i + 1)") : Fmt.num(sp.prefix(i + 1).reduce(0) { $0 + $1.km }, 0) + " km").v3Rounded(14).foregroundStyle(.secondary).frame(width: 44, alignment: .leading)
                        Text(r.run ? mmss(x.sec / max(x.km, 0.01)) : Fmt.num(speeds[i] * 3600)).v3Rounded(16).frame(width: 54, alignment: .leading)
                        GeometryReader { g in
                            Capsule().fill(i == fast ? V3C.accent : tint.opacity(0.55)).frame(width: max(6, g.size.width * CGFloat(speeds[i] / max(top, 0.0001))))
                        }.frame(height: 10)
                        if x.elev != 0 { Text("\(x.elev > 0 ? "+" : "")\(Int(x.elev)) m").font(.caption2).foregroundStyle(.secondary).frame(width: 46, alignment: .trailing) }
                        if x.hr > 0 { Text("\(Int(x.hr))").v3Rounded(12, .medium).foregroundStyle(.red.opacity(0.8)).frame(width: 30, alignment: .trailing) }
                    }.frame(height: 24)
                }
            }.padding(16).v3Card()
            if r.run, fast >= 0 { Text("Plus rapide : km \(fast + 1) en \(mmss(sp[fast].sec / max(sp[fast].km, 0.01)))/km.").font(.caption).foregroundStyle(.secondary) }
        }
    }

    struct P: Identifiable { let id: Int; let x: Double; let y: Double }
    func points(_ ys: [Double], transform: (Double) -> Double?) -> [P] {
        var out: [P] = []
        for (i, y) in ys.enumerated() where y >= 0 && i < r.d.count {
            if let v = transform(y) { out.append(P(id: i, x: r.d[i] >= 0 ? r.d[i] / 1000 : Double(i), y: v)) }
        }
        return out
    }
    @ViewBuilder var series: some View {
        let speed = points(r.v) { v in r.run ? (v > 1.2 ? 1000 / v / 60 : nil) : (v > 0.5 ? v * 3.6 : nil) }
        let hr = points(r.hr) { $0 > 40 ? $0 : nil }
        let alt = points(r.alt) { $0 }
        if speed.count > 5 { seriesChart(r.run ? "Allure (min/km)" : "Vitesse (km/h)", speed, tint, invert: r.run) }
        if hr.count > 5 { seriesChart("Fréquence cardiaque (bpm)", hr, .red, invert: false) }
        if alt.count > 5 { seriesChart("Altitude (m)", alt, .gray, invert: false, area: true) }
    }
    func seriesChart(_ title: String, _ pts: [P], _ c: Color, invert: Bool, area: Bool = false) -> some View {
        let ys = pts.map(\.y)
        let lo = (ys.min() ?? 0), hi = (ys.max() ?? 1)
        return VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Chart(pts) { p in
                if area {
                    AreaMark(x: .value("km", p.x), yStart: .value("min", lo), yEnd: .value("y", p.y)).foregroundStyle(c.opacity(0.3).gradient)
                }
                LineMark(x: .value("km", p.x), y: .value("y", p.y)).foregroundStyle(c).lineStyle(StrokeStyle(lineWidth: 1.8)).interpolationMethod(.monotone)
            }
            .chartYScale(domain: invert ? [hi, lo] : [lo, hi])
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) { v in AxisGridLine(); AxisValueLabel { if let d = v.as(Double.self) { Text("\(Fmt.num(d, 0)) km") } } } }
            .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in AxisGridLine(); AxisValueLabel { if let d = v.as(Double.self) { Text(invert ? "\(Int(d)):\(String(format: "%02d", Int((d - floor(d)) * 60)))" : Fmt.num(d, 0)) } } } }
            .frame(height: 150)
        }.padding(16).v3Card()
    }
}

/// Carte du parcours (Apple Plans). En grand : zoom, déplacement et rotation libres.
struct RouteMap: View {
    let coords: [CLLocationCoordinate2D]
    let tint: Color
    let interactive: Bool
    var body: some View {
        Map(initialPosition: .automatic, interactionModes: interactive ? .all : []) {
            MapPolyline(coordinates: coords).stroke(tint, style: StrokeStyle(lineWidth: interactive ? 5 : 4, lineCap: .round, lineJoin: .round))
            if let a = coords.first { Annotation("Départ", coordinate: a) { Circle().fill(V3C.green).frame(width: 14, height: 14).overlay(Circle().stroke(.white, lineWidth: 2)) } }
            if let b = coords.last { Annotation("Arrivée", coordinate: b) { Circle().fill(.red).frame(width: 14, height: 14).overlay(Circle().stroke(.white, lineWidth: 2)) } }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControls { if interactive { MapCompass(); MapScaleView(); MapPitchToggle() } }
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
            HStack { V3Header("Mensurations"); Spacer(); Button { editing = IDBox(id: "new") } label: { Text("+ Mesure").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft) }.buttonStyle(.plain).padding(.trailing, 4) }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                ForEach([("💪", "Bras", latest { $0.bras }), ("〰️", "Taille", latest { $0.taille }), ("🦵", "Cuisses", latest { $0.cuisses }), ("🫁", "Poitrine", latest { $0.poitrine })], id: \.1) { m in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(m.0) \(m.1)").font(.caption).foregroundStyle(.secondary)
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
                                    Text(Date(timeIntervalSince1970: x.t / 1000).formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year().locale(Locale(identifier: "fr_FR"))).capitalized).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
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
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        save(v); dismiss()
                    }.fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if let x = day {
                date = Date(timeIntervalSince1970: x.t / 1000); kg = x.kg > 0 ? x.kg : (lastKg > 0 ? lastKg : 70)
                for (k, v) in [("bras", x.bras), ("taille", x.taille), ("cuisses", x.cuisses), ("poitrine", x.poitrine)] where v > 0 { vals[k] = Fmt.num(v) }
            } else { kg = lastKg > 0 ? lastKg : 70 }
        }
    }
}
