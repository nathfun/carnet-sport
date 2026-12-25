import SwiftUI

// MARK: - Braizy, la mascotte : la flamme de l'ouverture, avec ses expressions

/// La flamme est dessinée par le code : elle reste nette à toutes les tailles et passe d'une expression à l'autre sans coupure.
/// Maquette et règles d'usage : une seule flamme animée par écran, aucune pendant les séries, jamais de reproche,
/// jamais de sourire quand la personne parle d'une douleur.
enum V3Mood {
    /// Au repos, elle regarde autour d'elle.
    case present
    /// Elle salue de la main.
    case salut
    /// L'IA écrit sa réponse.
    case pense
    /// La réponse vient d'arriver.
    case parle
    /// Un record ou une semaine qui vient d'être validée : elle soulève la barre.
    case fiere
    /// Douleur, fatigue, coup de mou : ni sourire ni geste.
    case attentive
    /// Jour de repos ou aucune semaine en cours.
    case repos
    /// On vient de la toucher : elle rit une seconde.
    case rit

    /// Ce que devient l'expression quand on la touche. Elle ne rit ni d'une douleur, ni en pleine réflexion, ni dans son sommeil.
    fileprivate var touched: V3Mood { self == .present || self == .salut || self == .parle ? .rit : self }
    fileprivate var pose: MascotPose {
        var p = MascotPose()
        switch self {
        case .present: break
        case .salut: p[.handR] = 1; p[.handRX] = 52; p[.handRY] = -4; p[.browY] = -2; p[.mouthW] = 9; p[.mouthOpen] = 10
        case .pense:
            p[.pupilX] = 4; p[.pupilY] = -3.5; p[.browY] = -1; p[.browLift] = -5; p[.mouthW] = 5; p[.mouthCurve] = 0; p[.mouthOpen] = 1
            p[.handR] = 1; p[.handRX] = 24; p[.handRY] = 46; p[.lean] = 4
        case .parle: p[.browY] = -1
        case .fiere:
            p[.lid] = 0; p[.lidCurve] = -6; p[.browY] = -4; p[.mouthW] = 11; p[.mouthOpen] = 14
            p[.bar] = 1; p[.barY] = -26; p[.handL] = 1; p[.handLX] = -47; p[.handLY] = -26; p[.handR] = 1; p[.handRX] = 47; p[.handRY] = -26
        case .attentive: p[.browY] = -1; p[.browTilt] = -14; p[.mouthW] = 5; p[.mouthCurve] = 1.5; p[.mouthOpen] = 1; p[.pupilX] = 0; p[.pupilY] = 2
        case .rit: p[.lid] = 0; p[.lidCurve] = -6; p[.browY] = -3; p[.mouthW] = 10; p[.mouthOpen] = 11
        case .repos: p[.lid] = 0; p[.lidCurve] = 4; p[.browY] = 3; p[.mouthW] = 4; p[.mouthCurve] = 3; p[.mouthOpen] = 1; p[.squash] = 0.94
        }
        return p
    }
    fileprivate var calm: Bool { self == .repos || self == .attentive }
}

/// Les réglages du dessin : chacun rejoint sa nouvelle valeur avec un ressort.
private struct MascotPose {
    enum Key: Int, CaseIterable {
        case lid, lidCurve, pupilX, pupilY, browY, browTilt, browLift, mouthW, mouthCurve, mouthOpen, squash, lean
        case handL, handLX, handLY, handR, handRX, handRY, bar, barY
    }
    private var v = [Double](repeating: 0, count: Key.allCases.count)
    subscript(_ k: Key) -> Double { get { v[k.rawValue] } set { v[k.rawValue] = newValue } }
    init() {
        self[.lid] = 1; self[.pupilX] = 1; self[.pupilY] = 1; self[.mouthW] = 8.5; self[.mouthCurve] = 3; self[.mouthOpen] = 7; self[.squash] = 1
        self[.handLX] = -44; self[.handLY] = 34; self[.handRX] = 44; self[.handRY] = 34; self[.barY] = 24
    }
    static var still: MascotPose { var p = MascotPose(); for k in Key.allCases { p[k] = 0 }; return p }
}

struct MascotLook {
    let top, middle, bottom, hand: Color
    static let feu = MascotLook(top: Color(red: 1, green: 0.647, blue: 0.247), middle: Color(red: 0.941, green: 0.314, blue: 0.102), bottom: Color(red: 0.784, green: 0.125, blue: 0.11), hand: Color(red: 1, green: 0.604, blue: 0.235))
    static let bleu = MascotLook(top: Color(red: 0.561, green: 0.878, blue: 1), middle: Color(red: 0.184, green: 0.561, blue: 0.949), bottom: Color(red: 0.106, green: 0.275, blue: 0.769), hand: Color(red: 0.498, green: 0.816, blue: 1))
    static let braise = MascotLook(top: Color(red: 0.78, green: 0.604, blue: 0.525), middle: Color(red: 0.604, green: 0.353, blue: 0.282), bottom: Color(red: 0.42, green: 0.2, blue: 0.173), hand: Color(red: 0.78, green: 0.604, blue: 0.525))
    /// Bleue à partir de 12 semaines de suite, éteinte avant la première.
    static func weeks(_ n: Int) -> MascotLook { n >= 12 ? bleu : n > 0 ? feu : braise }
}

/// Le mouvement et le dessin. Repère : la flamme fait 78 × 115 unités, centrée sur (0, 0).
private final class MascotRig {
    private var pose: MascotPose, speed = MascotPose.still
    private var mood: V3Mood, hop = 0.0, hopSpeed = 0.0
    private var last: Double?
    /// Un toucher attend la prochaine image, puis la flamme frétille à partir de `shaken`.
    private var poked = false, shaken = -10.0
    func poke() { poked = true }
    private let phase = Double.random(in: 0...6)
    init(_ m: V3Mood) { mood = m; pose = m.pose }

    private func advance(_ t: Double, _ next: V3Mood, still: Bool) {
        if next != mood { mood = next; hopSpeed = next.calm ? 1 : 3.2 }
        let goal = next.pose
        guard !still, let l = last, t - l < 1 else { pose = goal; speed = .still; hop = 0; hopSpeed = 0; last = t; return }
        last = t
        // Pas fixes : le ressort reste stable même si l'écran saute des images.
        var left = min(max(t - l, 0), 0.1)
        while left > 0.0001 {
            let dt = min(left, 1.0 / 60); left -= dt
            for k in MascotPose.Key.allCases {
                let pull: Double = (goal[k] - pose[k]) * 230
                speed[k] += (pull - speed[k] * 21) * dt
                pose[k] += speed[k] * dt
            }
            hopSpeed += (-hop * 170 - hopSpeed * 9) * dt; hop += hopSpeed * dt
        }
    }

    /// Le contour : la pointe ondule, la base reste stable.
    static func body(_ u: Double, move: Double, amp: Double = 30) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint {
            let h = max(0, -y / 384)
            let sway: Double = sin(u * 2.6 - h * 1.8) * amp * h * h
            let flick: Double = sin(u * 4.3) * amp * 0.3 * h
            let dx: Double = move * (sway + flick), dy: Double = move * sin(u * 3.4) * 12 * h
            return CGPoint(x: (x + dx) * 0.15, y: (y - dy) * 0.15)
        }
        var p = Path()
        p.move(to: at(8, -384))
        p.addCurve(to: at(258, 126), control1: at(53, -194), control2: at(258, -104))
        p.addArc(center: CGPoint(x: 0, y: 18.9), radius: 38.7, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.addCurve(to: at(-87, -184), control1: at(-258, -14), control2: at(-172, -99))
        p.addCurve(to: at(8, 6), control1: at(-80, -84), control2: at(-52, -24))
        p.addCurve(to: at(8, -384), control1: at(-12, -134), control2: at(-22, -254))
        p.closeSubpath()
        return p
    }
    private static let shine = Path { p in p.move(to: CGPoint(x: -25, y: 26)); p.addCurve(to: CGPoint(x: -10, y: -13), control1: CGPoint(x: -27, y: 6), control2: CGPoint(x: -14, y: -8)) }
    private static let brow = Path { p in p.move(to: CGPoint(x: -7, y: 1)); p.addCurve(to: CGPoint(x: 7, y: 1), control1: CGPoint(x: -3, y: -3), control2: CGPoint(x: 3, y: -3)) }
    private static let knuckles = Path { p in p.move(to: CGPoint(x: -5, y: -5)); p.addCurve(to: CGPoint(x: 6, y: -5), control1: CGPoint(x: -2, y: -8), control2: CGPoint(x: 3, y: -8)) }
    private static let dark = Color(red: 0.227, green: 0.039, blue: 0.047), throat = Color(red: 0.357, green: 0.039, blue: 0.063)
    private static func disc(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path { Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)) }
    private static func round(_ w: Double) -> StrokeStyle { StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }

    /// `scene` a déjà son origine au centre de la flamme et la bonne échelle. `t` vaut nil quand rien ne doit bouger.
    func draw(_ scene: GraphicsContext, t: Double?, mood next: V3Mood, look: MascotLook, plates: Int, rod: Color) {
        advance(t ?? 0, next, still: t == nil)
        if poked, let t { poked = false; shaken = t; hopSpeed = mood.calm ? 1.5 : 3 }
        let p = pose, move = t == nil ? 0.0 : 1.0, now = t ?? 0, slow = mood == .repos
        let u = now * (slow ? 0.45 : 1) + phase
        let breath: Double = move * sin(u * 2.1) * 0.014, flat: Double = p[.squash]
        let sy: Double = flat * (1 + breath + hop * 0.16)
        let sx: Double = (1 + (1 - flat) * 0.6) * (1 - breath - hop * 0.12)
        let float: Double = move * (2.5 - 2.5 * cos(u * 2.1)), up: Double = max(0, hop) * 8
        // Un balancement rapide autour de la base, qui s'éteint en une seconde.
        let since = now - shaken, wiggle: Double = move > 0 && since < 1.4 ? sin(since * 30) * exp(-since * 4) : 0
        var all = scene
        all.translateBy(x: 0, y: -float - up)

        if p[.bar] > 0.01 { bar(all, p, plates, rod) }

        var b = all
        b.translateBy(x: 0, y: 58); b.rotate(by: .degrees(p[.lean] + wiggle * 10)); b.scaleBy(x: sx, y: sy); b.translateBy(x: 0, y: -58)
        b.fill(Self.body(u, move: move, amp: (slow ? 16 : 30) + abs(wiggle) * 50), with: .linearGradient(Gradient(colors: [look.top, look.middle, look.bottom]), startPoint: CGPoint(x: -23, y: -57), endPoint: CGPoint(x: 23, y: 57)))
        b.stroke(Self.shine, with: .color(.white.opacity(0.5)), style: Self.round(4))
        face(b, p, now, move)

        let wave = mood == .salut ? move * sin(now * 8) : 0
        hand(all, x: p[.handLX], y: p[.handLY], size: p[.handL], turn: 0, look)
        hand(all, x: p[.handRX] + wave * 5, y: p[.handRY] - abs(wave) * 2, size: p[.handR], turn: wave * 14, look)
    }
    private func face(_ b: GraphicsContext, _ p: MascotPose, _ now: Double, _ move: Double) {
        let shut = p[.lid] < 0.25, beat = (now + phase).truncatingRemainder(dividingBy: 3.4)
        let blink = move > 0 && beat < 0.2 && p[.lid] > 0.5 ? abs(beat - 0.1) / 0.1 : 1
        let gaze = mood == .present || mood == .salut ? move * sin(now * 0.9 + phase) * 2 : 0
        for x in [-13.0, 13.0] {
            var e = b
            e.translateBy(x: x, y: 14)
            if shut {
                var a = Path(); a.move(to: CGPoint(x: -6.5, y: 0)); a.addQuadCurve(to: CGPoint(x: 6.5, y: 0), control: CGPoint(x: 0, y: p[.lidCurve] * 2))
                e.stroke(a, with: .color(Self.dark), style: Self.round(3))
            } else {
                e.scaleBy(x: 1, y: max(0.02, p[.lid] * blink))
                e.fill(Self.disc(0, 0, 7.4, 8.9), with: .color(.white))
                let px = p[.pupilX] + gaze, py = p[.pupilY]
                e.fill(Self.disc(px, py, 4.3, 4.3), with: .color(Self.dark))
                e.fill(Self.disc(px + 1.3, py - 1.6, 1.3, 1.3), with: .color(.white))
            }
            let side: Double = x < 0 ? -1 : 1
            var r = b
            r.translateBy(x: side * 14, y: p[.browY] + (side > 0 ? p[.browLift] : 0)); r.rotate(by: .degrees(-side * p[.browTilt]))
            r.stroke(Self.brow, with: .color(Self.dark), style: Self.round(3.2))
        }
        let voice: Double = abs(sin(now * 9) * sin(now * 3.1 + 1)), talk: Double = mood == .parle ? move * (voice * 9 - 3) : 0
        let w = p[.mouthW], top = 30 + p[.mouthCurve], low = top + max(1, p[.mouthOpen] + talk)
        var m = Path()
        m.move(to: CGPoint(x: -w, y: 30))
        m.addCurve(to: CGPoint(x: w, y: 30), control1: CGPoint(x: -w * 0.4, y: top), control2: CGPoint(x: w * 0.4, y: top))
        m.addCurve(to: CGPoint(x: -w, y: 30), control1: CGPoint(x: w * 0.9, y: low), control2: CGPoint(x: -w * 0.9, y: low))
        m.closeSubpath()
        b.fill(m, with: .color(Self.throat)); b.stroke(m, with: .color(Self.dark), style: Self.round(2.2))
    }
    private func hand(_ all: GraphicsContext, x: Double, y: Double, size: Double, turn: Double, _ look: MascotLook) {
        guard size > 0.01 else { return }
        var h = all
        h.translateBy(x: x, y: y); h.rotate(by: .degrees(turn)); h.scaleBy(x: size, y: size)
        h.fill(Self.disc(0, 0, 12.5, 12.5), with: .color(look.hand))
        h.stroke(Self.knuckles, with: .color(.white.opacity(0.6)), style: Self.round(2.6))
    }
    /// Une plaque de chaque côté par exercice, quatre au plus.
    private func bar(_ all: GraphicsContext, _ p: MascotPose, _ plates: Int, _ rod: Color) {
        var c = all
        c.translateBy(x: 0, y: p[.barY]); c.scaleBy(x: p[.bar], y: p[.bar])
        let sizes: [(w: Double, h: Double)] = [(16, 78), (13, 56), (10, 44), (8, 34)]
        var x = 58.0, discs: [CGRect] = []
        for s in sizes.prefix(min(max(plates, 2), 4)) { discs.append(CGRect(x: x, y: -s.h / 2, width: s.w, height: s.h)); x += s.w + 2 }
        c.fill(Path(roundedRect: CGRect(x: -x - 10, y: -3.5, width: (x + 10) * 2, height: 7), cornerRadius: 3.5), with: .color(rod))
        for (i, r) in discs.enumerated() {
            let color = i % 2 == 0 ? Color(red: 0.89, green: 0.29, blue: 0.063) : Color(red: 1, green: 0.604, blue: 0.235)
            for q in [r, CGRect(x: -r.maxX, y: r.minY, width: r.width, height: r.height)] { c.fill(Path(roundedRect: q, cornerRadius: r.width * 0.36), with: .color(color)) }
        }
    }
}

/// La flamme animée. `height` est sa hauteur à l'écran. Purement décorative pour VoiceOver : le texte à côté dit l'essentiel.
struct V3Mascot: View {
    var mood: V3Mood = .present
    var height: CGFloat = 96
    var look: MascotLook = .feu
    /// Réserve la place des mains et de la barre, sur toute la largeur.
    var arms = false
    var plates = 2
    /// Dessin fixe, pour les petites tailles et les listes.
    var frozen = false
    /// Couleur de la barre, sinon celle du texte.
    var rod: Color? = nil
    @State private var rig: MascotRig
    @State private var seen = true
    @State private var touched = false
    @State private var calmer: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduce

    init(mood: V3Mood = .present, height: CGFloat = 96, look: MascotLook = .feu, arms: Bool = false, plates: Int = 2, frozen: Bool = false, rod: Color? = nil) {
        self.mood = mood; self.height = height; self.look = look; self.arms = arms; self.plates = plates; self.frozen = frozen; self.rod = rod
        _rig = State(initialValue: MascotRig(mood))
    }
    var body: some View {
        // 122 unités de haut à l'écran ; la toile déborde un peu pour les rebonds et la pointe.
        let k = height / 122, still = reduce || (frozen && !touched)
        Color.clear.frame(width: (arms ? 252 : 86) * k, height: height)
            .overlay {
                Group {
                    if still { canvas(nil, k) }
                    else { TimelineView(.animation(minimumInterval: arms ? 1.0 / 60 : 1.0 / 30, paused: !seen)) { c in canvas(c.date.timeIntervalSinceReferenceDate, k) } }
                }.frame(width: (arms ? 252 : 104) * k, height: 164 * k)
            }
            .modifier(MascotSeen(seen: $seen, on: !frozen && !reduce))
            .overlay {
                Color.clear.frame(width: max(44, 86 * k), height: max(44, height)).contentShape(Rectangle()).onTapGesture { tickle() }
            }
            .accessibilityHidden(true)
    }
    /// Elle frétille sous le doigt. Avec « Réduire les animations », seule son expression change.
    private func tickle() {
        Haptic.hit(.soft); rig.poke(); touched = true
        calmer?.cancel()
        calmer = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            if !Task.isCancelled { touched = false }
        }
    }
    private func canvas(_ t: Double?, _ k: CGFloat) -> some View {
        let rig = self.rig, mood = touched ? self.mood.touched : self.mood, look = self.look, plates = self.plates, rod = self.rod ?? V3C.ink.opacity(0.85)
        return Canvas { ctx, size in
            var c = ctx
            c.translateBy(x: size.width / 2, y: size.height / 2); c.scaleBy(x: k, y: k)
            rig.draw(c, t: t, mood: mood, look: look, plates: plates, rod: rod)
        }
    }
}
/// Hors de l'écran, la flamme ne se dessine plus (iOS 18 et plus).
private struct MascotSeen: ViewModifier {
    @Binding var seen: Bool
    let on: Bool
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *), on { content.onScrollVisibilityChange(threshold: 0.05) { seen = $0 } }
        else { content }
    }
}

/// La même flamme sans visage, pour le calendrier et les légendes : le visage serait illisible à cette taille.
struct V3FlameIcon: View {
    var size: CGFloat = 20
    var body: some View {
        FlameOutline().fill(LinearGradient(colors: [MascotLook.feu.top, MascotLook.feu.middle, MascotLook.feu.bottom], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: size * 0.68, height: size).accessibilityHidden(true)
    }
    private struct FlameOutline: Shape {
        func path(in r: CGRect) -> Path {
            let k = r.height / 115.2
            return MascotRig.body(0, move: 0).applying(CGAffineTransform(translationX: r.midX, y: r.midY).scaledBy(x: k, y: k))
        }
    }
}

/// Ce que la personne écrit au coach : une douleur ou un coup de mou change l'attitude de la flamme.
/// Seulement son expression ; la réponse, elle, vient du coach.
enum MascotEar {
    private static let words = ["douleur", "bless", "fatigu", "epuis", "malaise", "vertige", "poitrine", "essouffl", "moral", "deprim", "triste", "angoiss", "stress", "suicid", "mourir", "en finir"]
    static func gentle(_ text: String) -> Bool {
        let t = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR")).replacingOccurrences(of: "pas mal", with: "")
        return words.contains { t.contains($0) } || t.range(of: "\\bmal\\b", options: .regularExpression) != nil
    }
}
