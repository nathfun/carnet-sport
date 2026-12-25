import SwiftUI

// MARK: - Le mouvement : trois ressorts pour toute l'app

/// Toute l'app bouge avec ces trois ressorts, et rien d'autre. Un ressort se reprend en plein vol :
/// si le doigt change d'avis, le mouvement repart d'où il est.
/// Avec « Réduire les animations » (Réglages iOS), ils deviennent un fondu court, sans rebond.
enum V3Motion {
    /// Suivi par V3Layer depuis le réglage d'accessibilité de l'iPhone.
    static var calm = false
    private static var fade: Animation { .easeOut(duration: 0.2) }
    /// Toucher : appuyer, cocher, choisir. Très court, parce qu'on le voit des dizaines de fois par séance.
    static var touch: Animation { calm ? fade : .snappy(duration: 0.25) }
    /// Passer : un écran, une carte ou un panneau prend la place d'un autre.
    static var pass: Animation { calm ? fade : .smooth(duration: 0.45) }
    /// Poser : une plaque complète, un record. Le seul qui rebondit, réservé aux réussites.
    static var land: Animation { calm ? fade : .bouncy(duration: 0.5, extraBounce: 0.08) }
}

// MARK: - La barre qui se charge

/// Une séance dessinée comme une barre d'haltère : une plaque par exercice, qui se remplit à chaque série
/// et vient se poser contre les autres quand l'exercice est fini.
struct V3Barbell: View {
    /// Part faite de chaque exercice, de 0 à 1. Le premier est au centre.
    let loads: [Double]
    var current: Int? = nil
    var height: CGFloat = 84
    /// Les plaques arrivent une à une des deux bouts de la barre. Une seule fois par ouverture de l'app.
    var enter = false
    /// Version fine de la séance : nombre de séries par exercice. Les crans et le compteur du centre en viennent.
    var sets: [Int]? = nil
    @State private var shown = false
    private static var entered = false

    var body: some View {
        GeometryReader { g in
            let n = loads.count
            let center = sets == nil ? min(64, g.size.width * 0.18) : 72
            // La place d'un côté, moins les bouts de la barre : les plaques s'amincissent, elles ne débordent jamais.
            let side = max(0, (g.size.width - center) / 2 - 22), each = side / CGFloat(max(n, 1))
            let gap = min(4, each * 0.4)
            let w = max(1, min(height * (sets == nil ? 0.16 : 0.28), each - gap))
            ZStack {
                Capsule().fill(LinearGradient(colors: [Color(white: 0.78), Color(white: 0.45)], startPoint: .top, endPoint: .bottom))
                    .frame(height: max(3, height * 0.05))
                HStack(spacing: gap) {
                    ForEach(Array((0..<n).reversed()), id: \.self) { plate($0, width: w, side: -1) }
                    Color.clear.frame(width: center, height: 1)
                    ForEach(0..<n, id: \.self) { plate($0, width: w, side: 1) }
                }
                if let s = sets { counter(s) }
            }.frame(width: g.size.width, height: height)
        }
        .frame(height: height)
        .onAppear {
            guard !shown else { return }
            if enter, !Self.entered, !V3Motion.calm { Self.entered = true; DispatchQueue.main.async { shown = true } }
            else { var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { shown = true } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(loads.filter { $0 >= 1 }.count) exercices terminés sur \(loads.count)")
    }

    /// Séries faites sur le total, au milieu de la barre.
    private func counter(_ s: [Int]) -> some View {
        let done = zip(loads, s).reduce(0) { $0 + Int(($1.0 * Double($1.1)).rounded()) }
        return Text("\(done)/\(s.reduce(0, +))").font(.system(.subheadline, design: .rounded, weight: .bold)).monospacedDigit().contentTransition(.numericText())
            .foregroundStyle(V3C.ink).lineLimit(1).minimumScaleFactor(0.7)
            .frame(width: 58, height: 26).background(V3C.sheet, in: Capsule()).overlay(Capsule().strokeBorder(V3C.ink.opacity(0.25), lineWidth: 0.8))
            .animation(V3Motion.touch, value: done)
    }

    private func plate(_ i: Int, width: CGFloat, side: CGFloat) -> some View {
        let n = max(loads.count - 1, 1)
        let h = height * (1 - (sets == nil ? 0.52 : 0.4) * CGFloat(i) / CGFloat(max(n, 3)))
        let v = min(max(loads[i], 0), 1), done = v >= 1
        let shape = RoundedRectangle(cornerRadius: min(width * 0.32, 6), style: .continuous)
        let out = enter && !shown, now = i == current
        let cuts = now && !done ? (sets.flatMap { i < $0.count ? $0[i] : nil } ?? 1) : 1
        return ZStack(alignment: .bottom) {
            shape.fill(V3C.ink.opacity(0.05))
            LinearGradient(colors: [V3C.gradient[0], V3C.gradient[1]], startPoint: .top, endPoint: .bottom)
                .frame(height: h * v)
            // Un cran par série, sur l'exercice en cours seulement.
            ForEach(1..<max(cuts, 1), id: \.self) { k in
                Rectangle().fill(V3C.ink.opacity(0.5)).frame(height: 1).offset(y: -h * CGFloat(k) / CGFloat(cuts))
            }
            shape.strokeBorder(now ? V3C.accentSoft : V3C.ink.opacity(sets == nil ? 0.42 : 0.3), lineWidth: now ? 1.8 : 1.2).opacity(done ? 0 : 1)
            shape.strokeBorder(.white.opacity(0.3), lineWidth: 0.8).opacity(done ? 1 : 0)
        }
        .frame(width: width, height: h).clipShape(shape)
        // Une plaque inachevée attend un peu à l'écart ; finie, elle glisse contre les autres.
        .offset(x: done ? 0 : side * 5)
        .animation(done ? V3Motion.land : V3Motion.touch, value: v)
        .offset(x: out ? side * 110 : 0).opacity(out ? 0 : 1)
        .animation(V3Motion.land.delay(0.1 + Double(i) * 0.06), value: shown)
    }
}

extension V3.Workout {
    /// L'avancement de chaque exercice, pour la barre.
    var loads: [Double] { plan.map { $0.count > 0 ? Double($0.done) / Double($0.count) : 0 } }
}

// MARK: - De la carte à la séance

/// Ce que la carte de l'accueil et l'écran de séance partagent : la place de la carte et la dernière barre.
enum V3Stage {
    static var card: CGRect?
    static var loads: [Double] = []
}

extension View {
    /// La séance s'ouvre depuis cette carte et s'y referme.
    func v3StageCard() -> some View {
        background(GeometryReader { g in
            Color.clear
                .onAppear { V3Stage.card = g.frame(in: .global) }
                .onChange(of: g.frame(in: .global)) { _, f in V3Stage.card = f }
        })
    }
}

/// Fenêtre qui grandit de la carte jusqu'au plein écran.
struct V3ExpandShape: Shape {
    var t: CGFloat
    let card: CGRect?
    var animatableData: CGFloat { get { t } set { t = newValue } }
    func path(in rect: CGRect) -> Path {
        // Coins arrondis comme l'écran : invisibles en plein écran, ils apparaissent quand on tire la séance vers le bas.
        let corner: CGFloat = rect.height > rect.width * 1.9 ? 38 : 0
        if t > 0.999 { return Path(roundedRect: rect, cornerRadius: corner, style: .continuous) }
        // Carte absente ou sortie de l'écran : la séance part de la barre du bas.
        let seen = card.flatMap { $0.width > 40 && $0.maxY > rect.minY + 80 && $0.minY < rect.maxY - 120 ? $0 : nil }
        let from = seen ?? CGRect(x: rect.minX + 16, y: rect.maxY - 150, width: rect.width - 32, height: 54)
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * t }
        let r = CGRect(x: mix(from.minX, rect.minX), y: mix(from.minY, rect.minY), width: max(1, mix(from.width, rect.width)), height: max(1, mix(from.height, rect.height)))
        return Path(roundedRect: r, cornerRadius: mix(26, corner), style: .continuous)
    }
}

struct V3Expand: ViewModifier {
    let t: CGFloat
    let onCard: Bool
    func body(content: Content) -> some View {
        let card = onCard ? V3Stage.card : nil
        content
            .opacity(t)
            .animation(t == 1 ? .easeOut(duration: 0.16) : .easeIn(duration: 0.18).delay(0.16), value: t)
            .offset(y: (1 - t) * (card?.minY ?? 400) * 0.35)
            .mask { V3ExpandShape(t: t, card: card).ignoresSafeArea() }
    }
}

extension AnyTransition {
    static func v3Expand(onCard: Bool) -> AnyTransition {
        V3Motion.calm ? .opacity : .modifier(active: V3Expand(t: 0, onCard: onCard), identity: V3Expand(t: 1, onCard: onCard))
    }
}
