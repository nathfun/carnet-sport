import SwiftUI

// MARK: - Démonstrations dessinées des exercices (iPhone et Apple Watch)
// Pas de GIF ni de vidéo : chaque point du dessin suit une courbe rangée dans Demos/demos.bin (préparé par
// tools/demos/demos.py, même format), et SwiftUI dessine le personnage à la taille voulue.

/// Une démonstration prête à dessiner.
final class ExoDrawing {
    /// Tracé : ses commandes et, pour chaque point, ses coefficients de Tchebychev (degré par degré).
    struct Geo { let cmds: [UInt8]; let base, effort, speed: Series }
    struct Series {
        let degree, count: Int
        let c: [Float]
        /// Ajoute la valeur de chaque coordonnée, avec T = les polynômes à l'avancée voulue.
        func add(to p: inout [Float], _ T: [Float], _ k: Float = 1) {
            for m in 0..<degree {
                let t = T[m] * k, o = m * count
                if t == 0 { continue }
                for i in 0..<count { p[i] += c[o + i] * t }
            }
        }
    }
    struct Op { let geo: Int; let clips: [Int]; let stroke, dashed: Bool; let eyes, color: Int; let width, alpha, alphaEffort: Double }
    let name: String, box: CGRect
    /// Durées de l'aller et du retour ; `lowers` : l'aller est la descente, l'effort est au retour ;
    /// `loops` : mouvement continu (marche, vélo...), sans retour.
    let go, back: Double, lowers, loops: Bool
    fileprivate let geos: [Geo], ops: [Op]
    private let blink: Double, light, dark: [Color?]
    private var still: [Path?]
    private let maxDegree: Int

    fileprivate init(_ h: ExoDemos.Head, _ d: ExoDemos.Reader, forms: [[UInt8]], light: [Color?], dark: [Color?]) {
        var r = d
        self.light = light; self.dark = dark
        name = h.nom; go = h.a; back = h.b; lowers = h.ecc == 1; loops = h.ecc == 2; blink = Double(h.id.count)
        box = CGRect(x: h.vb[0], y: h.vb[1], width: h.vb[2], height: h.vb[3])
        let n = r.uint()
        var meta: [(form: [UInt8], count: Int, deg: [Int])] = []
        for _ in 0..<n {
            let f = forms[r.uint()]
            meta.append((f, 2 * f.reduce(0) { $0 + (ExoDemos.points[$1] ?? 0) }, [r.byte(), r.byte(), r.byte()]))
        }
        var c = meta.map { m in m.deg.map { [Float](repeating: 0, count: $0 * m.count) } }
        for s in 0..<3 {
            for m in 0..<(meta.map { $0.deg[s] }.max() ?? 0) {
                for g in 0..<n where m < meta[g].deg[s] {
                    var x = 0, y = 0; let o = m * meta[g].count
                    for i in stride(from: 0, to: meta[g].count, by: 2) {
                        x += r.int(); y += r.int()
                        c[g][s][o + i] = Float(x) * 0.1; c[g][s][o + i + 1] = Float(y) * 0.1
                    }
                }
            }
        }
        geos = (0..<n).map { g in
            let s = (0..<3).map { Series(degree: meta[g].deg[$0], count: meta[g].count, c: c[g][$0]) }
            return Geo(cmds: meta[g].form, base: s[0], effort: s[1], speed: s[2])
        }
        maxDegree = max(1, meta.flatMap(\.deg).max() ?? 1)
        still = Array(repeating: nil, count: n)
        ops = (0..<r.uint()).map { _ in
            let g = r.uint(), f = r.byte(), col = r.byte(), w = Double(r.byte()) / 10, a = Double(r.byte()) / 100, b = Double(r.byte()) / 100
            return Op(geo: g, clips: (0..<(f >> 4)).map { _ in r.uint() }, stroke: f & 1 == 1, dashed: f >> 3 & 1 == 1, eyes: f >> 1 & 3, color: col, width: w, alpha: a, alphaEffort: b)
        }
    }

    var cycle: Double { loops ? go : go + 0.2 + back + 0.55 }
    private static func ease(_ x: Double) -> Double { x * x * x * (x * (6 * x - 15) + 10) }
    /// Avancée du mouvement : aller, court arrêt, retour, repos.
    func progress(_ time: Double) -> Double {
        var t = time.truncatingRemainder(dividingBy: cycle); if t < 0 { t += cycle }
        if loops { return t / cycle }
        return t < go ? Self.ease(t / go) : t < go + 0.2 ? 1 : t < go + 0.2 + back ? 1 - Self.ease((t - go - 0.2) / back) : 0
    }

    private func path(_ i: Int, _ T: [Float], _ effort: Float, _ speed: Float) -> Path {
        if let p = still[i] { return p }
        let g = geos[i]
        var p = [Float](repeating: 0, count: g.base.count)
        g.base.add(to: &p, T)
        if effort > 0 { g.effort.add(to: &p, T, effort) }
        if speed != 0 { g.speed.add(to: &p, T, speed) }
        var out = Path(), j = 0
        func next() -> CGPoint { defer { j += 2 }; return CGPoint(x: CGFloat(p[j]), y: CGFloat(p[j + 1])) }
        for c in g.cmds {
            switch c {
            case 77: out.move(to: next())
            case 76: out.addLine(to: next())
            case 67: let a = next(), b = next(); out.addCurve(to: next(), control1: a, control2: b)
            default: out.closeSubpath()
            }
        }
        if g.base.degree <= 1 && g.effort.degree == 0 && g.speed.degree == 0 { still[i] = out } // ne bouge jamais
        return out
    }

    /// Dessine l'instant `time` ; sans `moving`, une pose fixe au milieu du geste.
    func draw(_ ctx: GraphicsContext, _ size: CGSize, time: Double, moving: Bool, light onLight: Bool) {
        let k = moving ? progress(time) : 0.5
        let speed = moving && !loops ? (progress(time - 0.02) - progress(time - 0.1)) * 2.5 : 0
        let effort = moving && !loops ? min(1, max(0, (progress(time + 0.15) - progress(time - 0.15)) * (lowers ? -1 : 1) * 2.6)) : 0
        let closed = moving && (time + blink).truncatingRemainder(dividingBy: 4.3) < 0.13
        var T = [Float](repeating: 1, count: max(2, maxDegree)); let x = Float(2 * k - 1)
        T[1] = x; for m in 2..<max(2, T.count) { T[m] = 2 * x * T[m - 1] - T[m - 2] }
        let s = min(size.width / box.width, size.height / box.height)
        var base = ctx
        base.translateBy(x: size.width / 2 - box.midX * s, y: size.height / 2 - box.midY * s); base.scaleBy(x: s, y: s)
        base.clip(to: Path(box))
        let colors = onLight ? light : dark
        var made = [Path?](repeating: nil, count: geos.count)
        func shape(_ i: Int) -> Path { if let p = made[i] { return p }; let p = path(i, T, Float(effort), Float(speed)); made[i] = p; return p }
        for o in ops where o.eyes == 0 || (o.eyes == 2) == closed {
            let p = shape(o.geo)
            var g = base
            for c in o.clips { g.clip(to: shape(c)) }
            g.opacity = o.alpha + (o.alphaEffort - o.alpha) * effort
            var paint: GraphicsContext.Shading = .color(.clear)
            if let c = colors[o.color] { paint = .color(c) } else {
                let b = p.boundingRect // le rouge du muscle, en dégradé
                paint = .linearGradient(ExoDemos.muscle, startPoint: b.origin, endPoint: CGPoint(x: b.maxX, y: b.maxY))
            }
            if o.stroke { g.stroke(p, with: paint, style: StrokeStyle(lineWidth: o.width, lineCap: .round, lineJoin: .round, dash: o.dashed ? [3, 4] : [])) }
            else { g.fill(p, with: paint) }
        }
    }
}

/// Le fichier des démonstrations : lu une fois, chaque exercice n'est préparé que quand on le regarde.
final class ExoDemos {
    static let shared = ExoDemos()
    fileprivate struct Head: Decodable { let id, nom: String; let ecc: Int; let a, b: Double; let vb: [Double]; let n: Int }
    private struct File: Decodable { let couleurs, formes: [String]; let demos: [Head] }
    fileprivate static let points: [UInt8: Int] = [77: 1, 76: 1, 67: 3]
    fileprivate static let muscle = Gradient(colors: [Color(red: 0xf4 / 255, green: 0x55 / 255, blue: 0x3c / 255), Color(red: 0xd4 / 255, green: 0x2c / 255, blue: 0x26 / 255)])
    /// Couleurs des dessins ; nil = le dégradé du muscle. Le métal et le sol changent entre clair et sombre.
    private var light: [Color?] = [], dark: [Color?] = []
    private var data = Data(), forms: [[UInt8]] = [], heads: [String: (Head, Int)] = [:], ready = NSCache<NSString, ExoDrawing>()

    init(url: URL? = Bundle.main.url(forResource: "demos", withExtension: "bin")) {
        guard let url, let z = try? Data(contentsOf: url), let d = try? (z as NSData).decompressed(using: .lzma) as Data, d.count > 4 else { return }
        let n = d.prefix(4).enumerated().reduce(0) { $0 | Int($1.element) << (8 * $1.offset) }
        guard d.count >= 4 + n, let f = try? JSONDecoder().decode(File.self, from: d.subdata(in: 4..<(4 + n))) else { return }
        ready.countLimit = 40 // les plus anciens sont oubliés, puis repréparés au besoin (2 ms)
        data = d; forms = f.formes.map { Array($0.utf8) }
        light = f.couleurs.map { Self.color($0, true) }; dark = f.couleurs.map { Self.color($0, false) }
        var o = 4 + n
        for h in f.demos { heads[h.id] = (h, o); o += h.n }
        if o != d.count { heads = [:] }
    }
    var ids: [String] { Array(heads.keys) }
    func has(_ id: String) -> Bool { heads[id] != nil }
    func drawing(_ id: String) -> ExoDrawing? {
        if let d = ready.object(forKey: id as NSString) { return d }
        guard let (h, o) = heads[id] else { return nil }
        let d = ExoDrawing(h, Reader(b: [UInt8](data.subdata(in: o..<(o + h.n)))), forms: forms, light: light, dark: dark)
        ready.setObject(d, forKey: id as NSString)
        return d
    }

    fileprivate struct Reader {
        let b: [UInt8]; var i = 0
        init(b: [UInt8]) { self.b = b }
        mutating func byte() -> Int { defer { i += 1 }; return i < b.count ? Int(b[i]) : 0 }
        mutating func uint() -> Int { let n = raw(); return n & 1 == 0 ? n >> 1 : 0 }
        mutating func int() -> Int { let n = raw(); return n & 1 == 0 ? n >> 1 : -(n >> 1) - 1 }
        private mutating func raw() -> Int { var n = 0, s = 0; while s < 63 { let x = byte(); n |= (x & 127) << s; if x < 128 { break }; s += 7 }; return n }
    }
    private static func color(_ s: String, _ light: Bool) -> Color? {
        var h = s
        switch s {
        case "url(#mu)": return nil
        case "var(--metal)": h = light ? "#4a4049" : "#8d828b"
        case "var(--metal2)": h = light ? "#7c707a" : "#b3a8b0"
        case "var(--metal3)": h = light ? "#332b32" : "#5f555d"
        case "var(--sol)": h = light ? "#00000014" : "#ffffff12"
        default: break
        }
        guard let v = UInt64(h.dropFirst(), radix: 16) else { return .clear }
        let a = h.count == 9 ? Double(v & 255) / 255 : 1, c = h.count == 9 ? v >> 8 : v
        return Color(.sRGB, red: Double(c >> 16 & 255) / 255, green: Double(c >> 8 & 255) / 255, blue: Double(c & 255) / 255, opacity: a)
    }
}

/// La démonstration animée d'un exercice. Immobile si « Réduire les animations » est activé ou si l'écran de la montre est en veille.
struct ExoDemo: View {
    let id: String
    var light = false
    var fps = 30.0
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.isLuminanceReduced) private var asleep
    @State private var start = Date()
    var body: some View {
        if let d = ExoDemos.shared.drawing(id) {
            let still = calm || asleep
            TimelineView(.animation(minimumInterval: 1 / fps, paused: still)) { t in
                Canvas { ctx, size in d.draw(ctx, size, time: max(0, t.date.timeIntervalSince(start)), moving: !still, light: light) }
            }
            .aspectRatio(d.box.width / d.box.height, contentMode: .fit)
            .accessibilityElement(children: .ignore).accessibilityLabel("Démonstration : \(d.name)").accessibilityAddTraits(.isImage)
        }
    }
}
