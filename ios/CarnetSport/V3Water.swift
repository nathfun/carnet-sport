import SwiftUI

// MARK: - La gourde : de l'eau qui bouge vraiment (l'eau elle-même est dans Shared/Liquid.swift)

extension V3WaterC {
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
