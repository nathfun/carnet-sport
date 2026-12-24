import SwiftUI

// MARK: - La première ouverture : lecture du film

/// Le film de la première ouverture, fabriqué par tools/ouverture/export.js à partir de la maquette :
/// des dessins détourés (Assets › Ouverture) et leur position au fil du temps (ouverture.json).
/// Scène de 390 × 844 points, mise à l'échelle de l'écran.
final class OpeningFilm {
    struct File: Decodable { let stops: [String: Double], starts: [String: Double], sprites: [Sprite] }
    struct Sprite: Decodable {
        let i: String?      // dessin
        let n: Bool?        // a une version sombre
        let r: [Double]?    // rectangle du dessin
        let k: String?      // élément tracé par le code : hero, panel, brand, pulse, clip, flamme
        let id: String?
        let m: String?      // petit mouvement au repos
        let c: String?      // découpe
        let f: [Int]        // images clés (60 par seconde)
        let v: [Double]     // matrice (6 valeurs), opacité, et avancée du tracé pour « pulse »

        /// Valeurs à l'instant t, entre les deux images clés voisines.
        func at(_ t: Double) -> [Double] {
            let size = v.count / f.count, x = t * 60
            var lo = 0, hi = f.count - 1
            while hi - lo > 1 { let mid = (lo + hi) / 2; if Double(f[mid]) <= x { lo = mid } else { hi = mid } }
            let a = Double(f[lo]), z = Double(f[hi]), u = z > a ? min(1, max(0, (x - a) / (z - a))) : 0
            return (0..<size).map { v[lo * size + $0] + (v[hi * size + $0] - v[lo * size + $0]) * u }
        }
    }
    let file: File
    private let light: [String: UIImage], dark: [String: UIImage]
    private let clips: [String: Sprite], flame: Sprite?

    init?() {
        guard let url = Bundle.main.url(forResource: "ouverture", withExtension: "json"), let d = try? Data(contentsOf: url),
              let f = try? JSONDecoder().decode(File.self, from: d) else { return nil }
        file = f
        var l: [String: UIImage] = [:], n: [String: UIImage] = [:]
        for s in f.sprites {
            guard let i = s.i, l[i] == nil, let img = UIImage(named: i) else { continue }
            l[i] = img.preparingForDisplay() ?? img
            if s.n == true, let night = UIImage(named: i + "n") { n[i] = night.preparingForDisplay() ?? night }
        }
        light = l; dark = n
        clips = Dictionary(f.sprites.compactMap { s in s.id.map { ($0, s) } }, uniquingKeysWith: { a, _ in a })
        flame = f.sprites.first { $0.k == "flamme" }
    }

    private func matrix(_ v: [Double]) -> CGAffineTransform { CGAffineTransform(a: v[0], b: v[1], c: v[2], d: v[3], tx: v[4], ty: v[5]) }
    private func outline(_ id: String) -> Path {
        if id == "cl1" { return Path(CGRect(x: -160, y: -300, width: 320, height: 432)) }
        return Path { p in   // cl3 : tout ce qui est au-dessus du soleil, puis son demi-cercle bas
            p.move(to: CGPoint(x: -200, y: -300)); p.addLine(to: CGPoint(x: 200, y: -300)); p.addLine(to: CGPoint(x: 200, y: 16)); p.addLine(to: CGPoint(x: 122, y: 16))
            p.addArc(center: CGPoint(x: 0, y: 16), radius: 122, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            p.addLine(to: CGPoint(x: -200, y: 16)); p.closeSubpath()
        }
    }
    private static let pulse = Path { p in
        p.move(to: CGPoint(x: -31, y: 26))
        for q in [CGPoint(x: -15, y: 26), CGPoint(x: -8.5, y: 12), CGPoint(x: 0.5, y: 38), CGPoint(x: 8.5, y: 19), CGPoint(x: 14, y: 26), CGPoint(x: 31, y: 26)] { p.addLine(to: q) }
    }

    /// Dessine l'instant `t`. `idle` fait vivre la scène à l'arrêt ; nil avec « Réduire les animations ».
    func draw(_ ctx: GraphicsContext, size: CGSize, t: Double, idle: Double?, night: Bool) {
        let look = OpeningLook(night: night), s = min(size.width / 390, size.height / 844), left = (size.width - 390 * s) / 2
        var scene = ctx
        scene.translateBy(x: left, y: 0); scene.scaleBy(x: s, y: s)
        let wide = CGRect(x: -left / s, y: 0, width: size.width / s, height: size.height / s)
        let bobScale: Double = { guard let v = flame?.at(t) else { return 1 }; return hypot(v[0], v[1]) }()
        func wave(_ height: Double, _ half: Double) -> Double { idle.map { -height * (0.5 - 0.5 * cos(.pi * $0 / half)) } ?? 0 }
        let bobs = (flame: wave(5, 1.5) * bobScale, spark: wave(4, 1.8), person: wave(2.5, 1.7))

        for sp in file.sprites {
            let v = sp.at(t); guard v[6] > 0.004 else { continue }
            var c = scene
            c.opacity = v[6]
            switch sp.k {
            case "clip", "flamme": continue
            case "hero":
                c.fill(Path(wide), with: .linearGradient(Gradient(stops: [.init(color: look.heroTop, location: 0), .init(color: look.heroBottom, location: 0.36)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 844)))
            case "panel":
                guard v[5] < 600 else { continue }
                // Le bord courbe continue sur toute la largeur, même si l'écran est plus large que la scène.
                let x0 = Double(wide.minX), wide0 = Double(wide.width)
                func edge(_ x: Double) -> Double { 268 + 24 * pow((x - 195) / 195, 2) + v[5] }
                var p = Path(); p.move(to: CGPoint(x: x0, y: edge(x0)))
                for i in 1...40 { let x = x0 + wide0 * Double(i) / 40; p.addLine(to: CGPoint(x: x, y: edge(x))) }
                p.addLine(to: CGPoint(x: wide.maxX, y: wide.maxY + 40)); p.addLine(to: CGPoint(x: wide.minX, y: wide.maxY + 40)); p.closeSubpath()
                c.fill(p, with: .color(look.bg))
            case "brand":
                c.concatenate(matrix(v))
                c.draw(Text(AppMode.name).font(.system(size: 27, weight: .bold)).foregroundColor(look.ink), at: CGPoint(x: 195, y: 537), anchor: .center)
            case "pulse":
                guard v.count > 7, v[7] > 0.01 else { continue }
                c.translateBy(x: 0, y: bobs.flame); c.concatenate(matrix(v))
                c.stroke(Self.pulse.trimmedPath(from: 0, to: min(1, v[7])), with: .color(.white), style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round))
            default:
                guard let name = sp.i, let r = sp.r, let img = (night ? dark[name] : nil) ?? light[name] else { continue }
                if let id = sp.c, let clip = clips[id] { c.clip(to: outline(id).applying(matrix(clip.at(t)))) }
                let rect = CGRect(x: r[0], y: r[1], width: r[2], height: r[3])
                switch sp.m ?? "" {
                case "fi", "blinkfi", "pup": c.translateBy(x: 0, y: bobs.flame)
                case "z": c.translateBy(x: 0, y: bobs.spark)
                case "man", "blinkman": c.translateBy(x: 0, y: bobs.person)
                default: break
                }
                c.concatenate(matrix(v))
                if let now = idle, let m = sp.m {
                    if m == "pup" { c.translateBy(x: Self.look(now), y: 0) }
                    if m.hasPrefix("blink") || m == "pup" {
                        let y = Self.lid(now)
                        if y < 1 { c.translateBy(x: 0, y: rect.midY); c.scaleBy(x: 1, y: y); c.translateBy(x: 0, y: -rect.midY) }
                    }
                }
                c.draw(Image(uiImage: img), in: rect)
            }
        }
    }
    /// Un clignement toutes les 3,4 secondes.
    private static func lid(_ t: Double) -> Double {
        let x = (t - 1).truncatingRemainder(dividingBy: 3.42) / 0.32
        guard t > 1, x > 1.0 / 3, x < 1 else { return 1 }
        return x < 2.0 / 3 ? 1 - 0.92 * (x - 1.0 / 3) * 3 : 0.08 + 0.92 * (x - 2.0 / 3) * 3
    }
    /// Le regard va à droite, puis à gauche, puis revient.
    private static func look(_ t: Double) -> Double {
        let k = [0, 0, 2.5, 2.5, -2.5, -2.5, 0], x = t.truncatingRemainder(dividingBy: 5) / 5 * 6, i = min(5, Int(x))
        return k[i] + (k[i + 1] - k[i]) * (x - Double(i))
    }
}

/// Où en est le film : on le lance d'un instant à un autre, il s'arrête tout seul.
final class OpeningClock: ObservableObject {
    @Published private(set) var from = 0.0
    private(set) var to = 0.0
    private var began = Date(), length = 0.0, eased = false
    private let born = Date()
    var time: Double { time(at: Date()) }
    func time(at now: Date) -> Double {
        guard length > 0 else { return to }
        var u = min(1, max(0, now.timeIntervalSince(began) / length))
        if eased { u = u * u * (3 - 2 * u) }
        return from + (to - from) * u
    }
    func idle(at now: Date) -> Double { max(0, now.timeIntervalSince(born)) }
    func play(_ a: Double, _ b: Double, in seconds: Double? = nil) { to = b; began = Date(); length = seconds ?? abs(b - a); eased = seconds != nil; from = a }
    func land(_ t: Double) { to = t; length = 0; from = t }
}

struct OpeningStage: View {
    let film: OpeningFilm
    @ObservedObject var clock: OpeningClock
    let night: Bool, calm: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: calm)) { now in
            Canvas { ctx, size in
                film.draw(ctx, size: size, t: clock.time(at: calm ? Date() : now.date), idle: calm ? nil : clock.idle(at: now.date), night: night)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Les couleurs de la première ouverture. Elles suivent le mode clair ou sombre de l'iPhone, pas le thème choisi dans l'app.
struct OpeningLook {
    let night: Bool
    private func hex(_ l: UInt32, _ d: UInt32) -> Color {
        let v = night ? d : l
        return Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
    var bg: Color { hex(0xffffff, 0x0c0a0d) }
    var ink: Color { hex(0x17131a, 0xffffff) }
    var soft: Color { hex(0x6b6470, 0xb0a8b4) }
    var line: Color { hex(0xe8e3e6, 0x37313b) }
    var off: Color { hex(0xeeeaee, 0x2a252d) }
    var offInk: Color { hex(0x7b7480, 0xa39ba8) }
    var accent: Color { hex(0xd63a0c, 0xff8a4d) }
    var heroTop: Color { hex(0xffe9d6, 0x4a1509) }
    var heroBottom: Color { hex(0xffc7a3, 0x8f2a10) }
    var button: LinearGradient { LinearGradient(colors: [Color(red: 0.89, green: 0.29, blue: 0.063), Color(red: 0.75, green: 0.12, blue: 0.07)], startPoint: .leading, endPoint: .trailing) }
}

// MARK: - L'écran orange se referme sur la flamme

struct IrisShape: Shape {
    var open: CGFloat
    var animatableData: CGFloat { get { open } set { open = newValue } }
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.minY + r.height * 0.5), full = hypot(r.width, r.height) * 0.6, q = max(0, full * open)
        return Path(ellipseIn: CGRect(x: c.x - q, y: c.y - q, width: q * 2, height: q * 2))
    }
}
struct IrisModifier: ViewModifier {
    let open: CGFloat
    func body(content: Content) -> some View { content.clipShape(IrisShape(open: open)).ignoresSafeArea() }
}
extension AnyTransition {
    static var iris: AnyTransition { .modifier(active: IrisModifier(open: 0), identity: IrisModifier(open: 1)) }
}
