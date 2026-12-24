import SwiftUI
import CoreMotion

// MARK: - La gourde : de l'eau qui bouge vraiment

/// L'inclinaison de l'eau. Elle suit la gravité avec un peu d'élan, comme dans une vraie gourde : elle dépasse, revient, puis se calme.
/// Lue à chaque image par le dessin, sans jamais prévenir le reste de l'écran.
final class V3Slosh {
    private var motion: CMMotionManager?
    private(set) var angle: Double = 0
    private var speed: Double = 0
    private var last: Double = 0
    func start() {
        guard motion == nil else { return }
        let m = CMMotionManager()
        guard m.isDeviceMotionAvailable else { return }
        m.deviceMotionUpdateInterval = 1 / 60
        m.startDeviceMotionUpdates()
        motion = m
    }
    func stop() { motion?.stopDeviceMotionUpdates(); motion = nil }
    /// Une secousse, quand la goutte touche l'eau.
    func push(_ v: Double) { speed += v }
    func step(_ now: Double) -> Double {
        let dt = min(max(now - last, 0), 1 / 30)
        last = now
        var target = 0.0
        if let g = motion?.deviceMotion?.gravity {
            // Téléphone posé à plat : la gravité ne dit plus rien, l'eau reste droite.
            let upright = min(1, (g.x * g.x + g.y * g.y).squareRoot() * 1.4)
            target = max(-0.5, min(0.5, atan2(g.x, -g.y))) * upright
        }
        speed += ((target - angle) * 70 - speed * 3.6) * dt
        angle = max(-0.6, min(0.6, angle + speed * dt))
        return angle
    }
}

/// Le liquide : deux vagues, des bulles, et une goutte qui tombe quand on boit.
struct V3Liquid: View, Animatable {
    /// Remplissage, de 0 à 1.
    var level: Double
    var top: Color
    var bottom: Color
    /// Heure de la dernière goutte (secondes), 0 si aucune.
    var drop: Double = 0
    /// L'eau bouge. Sinon elle est posée, et le dessin ne coûte plus rien.
    var alive = true
    var slosh: V3Slosh?
    /// La goutte met ce temps à atteindre la surface : le niveau monte à ce moment-là.
    static let fall = 0.38

    var animatableData: Double { get { level } set { level = newValue } }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !alive)) { line in
            Canvas { ctx, size in
                draw(&ctx, size, line.date.timeIntervalSinceReferenceDate)
            }
        }
        .accessibilityHidden(true)
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, _ now: Double) {
        let calm = V3Motion.calm
        let since = drop > 0 ? now - drop : 99
        let hit = since - Self.fall
        let burst: Double = !calm && hit > 0 ? exp(-hit * 1.7) : 0
        let k: CGFloat = size.width / 150
        let lift: CGFloat = calm ? 0 : CGFloat(1.5 + 8 * burst) * k
        let tilt: Double = calm ? 0 : tan(slosh?.step(now) ?? 0)
        let fill = min(max(level, 0), 1)
        let base: CGFloat = size.height * CGFloat(1 - fill)
        let clock: Double = calm ? 0 : now

        if fill > 0.004 {
            let back = wave(size, base - 2 * k, lift * 1.1, clock * 1.5 + 2, 1.15, tilt)
            ctx.fill(back, with: .color(top.opacity(0.45)))
            let front = wave(size, base, lift, clock * 2.1, 0.9, tilt)
            ctx.fill(front, with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: CGPoint(x: 0, y: base), endPoint: CGPoint(x: 0, y: size.height)))
            ctx.stroke(crest(size, base, lift, clock * 2.1, 0.9, tilt), with: .color(.white.opacity(0.55)), lineWidth: max(0.8, 1.2 * k))
            if !calm { bubbles(&ctx, size, base, now, burst, k) }
        }
        guard !calm, since >= 0 else { return }
        if since < Self.fall { falling(&ctx, size, base, since, k) }
        if hit > 0, hit < 0.7 { splash(&ctx, size, base, hit, k) }
    }

    private func y(_ x: CGFloat, _ size: CGSize, _ base: CGFloat, _ lift: CGFloat, _ phase: Double, _ n: Double, _ tilt: Double) -> CGFloat {
        let u = Double(x / max(size.width, 1))
        let swell = sin(u * .pi * 2 * n + phase) + 0.35 * sin(u * .pi * 4 * n - phase * 1.3)
        return base + lift * CGFloat(swell) - (x - size.width / 2) * CGFloat(tilt)
    }
    private func crest(_ size: CGSize, _ base: CGFloat, _ lift: CGFloat, _ phase: Double, _ n: Double, _ tilt: Double) -> Path {
        var p = Path()
        let steps = 28
        for i in 0...steps {
            let x = size.width * CGFloat(i) / CGFloat(steps)
            let pt = CGPoint(x: x, y: y(x, size, base, lift, phase, n, tilt))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
    private func wave(_ size: CGSize, _ base: CGFloat, _ lift: CGFloat, _ phase: Double, _ n: Double, _ tilt: Double) -> Path {
        var p = crest(size, base, lift, phase, n, tilt)
        p.addLine(to: CGPoint(x: size.width, y: size.height))
        p.addLine(to: CGPoint(x: 0, y: size.height))
        p.closeSubpath()
        return p
    }
    /// Quelques bulles montent, plus nombreuses juste après une gorgée.
    private func bubbles(_ ctx: inout GraphicsContext, _ size: CGSize, _ base: CGFloat, _ now: Double, _ burst: Double, _ k: CGFloat) {
        let depth = size.height - base
        guard depth > 14 * k else { return }
        for i in 0..<9 {
            let s = Double(i), period = 2.6 + (s * 0.73).truncatingRemainder(dividingBy: 1.9)
            let t = (now / period + s * 0.37).truncatingRemainder(dividingBy: 1)
            let strength = i < 3 ? 0.35 : 0.55 * burst
            guard strength > 0.02 else { continue }
            let r = CGFloat(1.2 + (s * 1.7).truncatingRemainder(dividingBy: 2.4)) * k
            let x = size.width * CGFloat(0.2 + (s * 0.29).truncatingRemainder(dividingBy: 0.6)) + CGFloat(sin(now * 2 + s)) * 3 * k
            let yy = size.height - depth * CGFloat(t)
            let fade = min(1, (1 - t) * 5) * min(1, t * 6)
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: yy - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(strength * fade)))
        }
    }
    private func falling(_ ctx: inout GraphicsContext, _ size: CGSize, _ base: CGFloat, _ t: Double, _ k: CGFloat) {
        let u = CGFloat(t / Self.fall), yy = base * u * u, r = 6.5 * k, x = size.width / 2
        var p = Path()
        p.move(to: CGPoint(x: x, y: yy - r * 2.3))
        p.addQuadCurve(to: CGPoint(x: x + r, y: yy), control: CGPoint(x: x + r * 0.35, y: yy - r))
        p.addArc(center: CGPoint(x: x, y: yy), radius: r, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.addQuadCurve(to: CGPoint(x: x, y: yy - r * 2.3), control: CGPoint(x: x - r * 0.35, y: yy - r))
        ctx.fill(p, with: .linearGradient(Gradient(colors: [.white.opacity(0.9), top]), startPoint: CGPoint(x: x, y: yy - r * 2), endPoint: CGPoint(x: x, y: yy + r)))
    }
    private func splash(_ ctx: inout GraphicsContext, _ size: CGSize, _ base: CGFloat, _ t: Double, _ k: CGFloat) {
        for i in 0..<8 {
            let s = Double(i) - 3.5, vx = s * 22, vy = 95 + (Double(i) * 31).truncatingRemainder(dividingBy: 60)
            let x = size.width / 2 + CGFloat(vx * t) * k * 1.4, yy = base + CGFloat(-vy * t + 260 * t * t) * k * 1.3
            guard yy < base + 4 * k else { continue }
            let r = CGFloat(2.6 - 2.4 * t) * k
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: yy - r, width: r * 2, height: r * 2)), with: .color(top.opacity(0.95)))
        }
    }
}

/// Le contour de la gourde, sans son bouchon : col, épaules rondes, corps.
struct V3BottleShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height, neck = w * 0.23, corner = w * 0.2
        let shoulder = r.minY + min(h * 0.24, w * 0.5), collar = r.minY + h * 0.04
        var p = Path()
        p.move(to: CGPoint(x: r.midX - neck, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX + neck, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX + neck, y: collar))
        p.addCurve(to: CGPoint(x: r.maxX, y: shoulder), control1: CGPoint(x: r.midX + neck, y: collar + (shoulder - collar) * 0.55), control2: CGPoint(x: r.maxX, y: collar + (shoulder - collar) * 0.4))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - corner))
        p.addQuadCurve(to: CGPoint(x: r.maxX - corner, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + corner, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - corner), control: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: shoulder))
        p.addCurve(to: CGPoint(x: r.midX - neck, y: collar), control1: CGPoint(x: r.minX, y: collar + (shoulder - collar) * 0.4), control2: CGPoint(x: r.midX - neck, y: collar + (shoulder - collar) * 0.55))
        p.closeSubpath()
        return p
    }
}

/// Le shaker : évasé vers le haut.
struct V3ShakerShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, inset = w * 0.12, corner = w * 0.14
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - inset, y: r.maxY - corner))
        p.addQuadCurve(to: CGPoint(x: r.maxX - inset - corner, y: r.maxY), control: CGPoint(x: r.maxX - inset, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + inset + corner, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX + inset, y: r.maxY - corner), control: CGPoint(x: r.minX + inset, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

enum V3WaterC {
    static let top = Color(red: 0.42, green: 0.84, blue: 1), bottom = Color(red: 0.04, green: 0.44, blue: 0.94)
    static let shakeTop = Color(red: 0.96, green: 0.86, blue: 0.72), shakeBottom = Color(red: 0.8, green: 0.6, blue: 0.42)
    static var text: Color { V3C.light ? bottom : top }
}

/// La gourde ou le shaker, en verre. Sur iOS 26, c'est le vrai Liquid Glass : il réfracte l'eau qui est derrière.
struct V3Bottle: View {
    let level: Double
    var width: CGFloat = 120
    var shaker = false
    /// Change à chaque verre bu : le bouchon s'ouvre, une goutte tombe.
    var sips = 0
    /// Verre réel et eau qui suit l'inclinaison du téléphone : réservé à la grande gourde, une seule à l'écran.
    var real = false
    @State private var drop: Double = 0
    @State private var awake = true
    @State private var slosh = V3Slosh()
    private var height: CGFloat { width * (shaker ? 1.35 : 2.1) }
    private var shape: AnyShape { shaker ? AnyShape(V3ShakerShape()) : AnyShape(V3BottleShape()) }

    var body: some View {
        VStack(spacing: width * 0.025) {
            cap.zIndex(1)
            vessel
        }
        .accessibilityHidden(true)
        .onAppear { if real, !V3Motion.calm { slosh.start() } }
        .onDisappear { slosh.stop() }
        .onChange(of: sips) { _, _ in
            guard !V3Motion.calm else { return }
            drop = Date().timeIntervalSinceReferenceDate
            let side = sips % 2 == 0 ? 1.0 : -1.0
            DispatchQueue.main.asyncAfter(deadline: .now() + V3Liquid.fall) { slosh.push(1.6 * side) }
        }
        // La petite gourde s'anime quelques secondes, puis se pose : rien ne remue sans fin sur l'accueil.
        .task(id: sips) {
            guard !real else { return }
            awake = !V3Motion.calm
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            if !Task.isCancelled { awake = false }
        }
    }

    private var vessel: some View {
        let edge = LinearGradient(colors: [.white.opacity(V3C.light ? 0.9 : 0.55), V3C.ink.opacity(0.14), .white.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing)
        return ZStack {
            shape.fill(V3C.ink.opacity(V3C.light ? 0.05 : 0.08))
            V3Liquid(level: level * (shaker ? 1 : 0.88), top: shaker ? V3WaterC.shakeTop : V3WaterC.top, bottom: shaker ? V3WaterC.shakeBottom : V3WaterC.bottom,
                     drop: drop, alive: !V3Motion.calm && (real || awake), slosh: real ? slosh : nil)
                .animation(V3Motion.calm ? V3Motion.land : .bouncy(duration: 0.8, extraBounce: 0.1).delay(V3Liquid.fall), value: level)
                .clipShape(shape)
            marks
            shine
            shape.stroke(edge, lineWidth: max(1, width * 0.012))
        }
        .frame(width: width, height: height)
        .modifier(V3GlassBody(shape: shape, on: real))
        .shadow(color: (shaker ? V3WaterC.shakeBottom : V3WaterC.bottom).opacity(real ? 0.35 : 0.18), radius: width * 0.16, y: width * 0.08)
    }
    /// Les graduations, tous les quarts.
    private var marks: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(1..<4, id: \.self) { i in
                Spacer(minLength: 0)
                Capsule().fill(.white.opacity(0.5)).frame(width: width * (i == 2 ? 0.16 : 0.1), height: max(1, width * 0.012))
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.top, height * (shaker ? 0 : 0.12)).padding(.trailing, width * (shaker ? 0.16 : 0.09))
    }
    /// Le reflet de la lumière sur le côté gauche.
    private var shine: some View {
        Capsule().fill(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom))
            .frame(width: width * 0.055, height: height * 0.42).blur(radius: width * 0.008)
            .rotationEffect(.degrees(shaker ? -5 : 0))
            .offset(x: -width * (shaker ? 0.36 : 0.39), y: height * 0.05)
    }
    private var cap: some View {
        let metal = LinearGradient(colors: [Color(white: 0.96), Color(white: 0.62), Color(white: 0.84)], startPoint: .leading, endPoint: .trailing)
        let w = width * (shaker ? 1.06 : 0.54), h = width * (shaker ? 0.17 : 0.19)
        return RoundedRectangle(cornerRadius: h * 0.32, style: .continuous)
            .fill(shaker ? AnyShapeStyle(V3C.accentGradient) : AnyShapeStyle(metal))
            .overlay { RoundedRectangle(cornerRadius: h * 0.32, style: .continuous).stroke(.white.opacity(0.35), lineWidth: 0.6) }
            .overlay(alignment: .topTrailing) {
                if shaker { RoundedRectangle(cornerRadius: h * 0.25, style: .continuous).fill(V3C.accent).frame(width: w * 0.24, height: h * 0.7).offset(x: -w * 0.14, y: -h * 0.6) }
            }
            .frame(width: w, height: h)
            .keyframeAnimator(initialValue: 0.0, trigger: sips) { v, open in
                v.offset(y: V3Motion.calm ? 0 : -width * 0.16 * open).rotationEffect(.degrees(V3Motion.calm ? 0 : 16 * open), anchor: .bottomTrailing)
            } keyframes: { _ in
                KeyframeTrack {
                    SpringKeyframe(1.0, duration: 0.2, spring: .snappy)
                    LinearKeyframe(1.0, duration: 0.35)
                    SpringKeyframe(0.0, duration: 0.45, spring: .bouncy)
                }
            }
    }
}

/// Le corps en Liquid Glass, transparent pour laisser voir l'eau. Avant iOS 26, le dessin suffit.
struct V3GlassBody: ViewModifier {
    let shape: AnyShape
    let on: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *), on {
            content.overlay { Color.clear.glassEffect(Glass.clear.interactive(), in: shape) }
        } else { content }
    }
}
