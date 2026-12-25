import SwiftUI
import WatchKit

/// « Réduire les animations », lu par l'eau partagée avec l'iPhone.
enum V3Motion { static var calm: Bool { WKAccessibilityIsReduceMotionEnabled() } }

/// L'écran ouvert par-dessus l'app : l'eau, ou une prise à confirmer.
enum FuelScreen: Identifiable, Equatable {
    case water
    case take(String)
    var id: String { switch self { case .water: return "eau"; case .take(let k): return k } }
}

enum WWater {
    static let top = Color(red: 0.165, green: 0.647, blue: 0.933), bottom = Color(red: 0.024, green: 0.243, blue: 0.612)
    static let foam = Color(red: 0.435, green: 0.859, blue: 1)
    static let navy = Color(red: 0.02, green: 0.13, blue: 0.36)
}

/// Bouton en verre posé sur l'eau. Avant watchOS 26, une pastille bleu nuit.
struct WaterButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(.system(.body, design: .rounded).weight(.bold))
            .lineLimit(1).minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(.white)
            .contentShape(Capsule())
        return Group {
            if #available(watchOS 26.0, *) {
                label.glassEffect(.regular.tint(WWater.navy.opacity(0.6)).interactive(), in: Capsule())
            } else {
                label.background(WWater.navy.opacity(configuration.isPressed ? 0.95 : 0.72), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.22)))
            }
        }
        .scaleEffect(configuration.isPressed ? 0.94 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

/// Tout l'écran est un verre d'eau : il se remplit à chaque gorgée et penche avec le poignet.
struct WaterView: View {
    @ObservedObject private var model = WatchModel.shared
    @Environment(\.isLuminanceReduced) private var dimmed
    @State private var slosh = V3Slosh()
    @State private var drop: Double = 0
    /// Ce qu'on vient d'ajouter : « Annuler » reste proposé quelques secondes.
    @State private var added = 0
    @State private var sips = 0

    private var fuel: WristFuel { (model.state.fuel ?? WristFuel(day: "", n: 0, goal: 8, base: 8, done: false, takes: [])).on(Date()) }

    var body: some View {
        let f = fuel, calm = V3Motion.calm
        NavigationStack {
            ZStack {
                V3Liquid(level: f.n == 0 ? 0 : 0.05 + 0.84 * f.part, top: WWater.top, bottom: WWater.bottom,
                         drop: drop, alive: !calm && !dimmed, slosh: slosh, back: WWater.foam, rate: 30)
                    .animation(calm ? .easeInOut(duration: 0.3) : .bouncy(duration: 0.8, extraBounce: 0.1).delay(V3Liquid.fall), value: f.n)
                    .opacity(dimmed ? 0.45 : 1)
                    .ignoresSafeArea()
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    amount(f)
                    Spacer(minLength: 0)
                    if !dimmed { buttons }
                }
                .padding(.horizontal, 6)
            }
            .navigationTitle("Eau")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { if !calm { slosh.start() } }
        .onDisappear { slosh.stop() }
        .onChange(of: dimmed) { _, now in if now { slosh.stop() } else if !calm { slosh.start() } }
        .task(id: sips) {
            guard added != 0 else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            if !Task.isCancelled { withAnimation { added = 0 } }
        }
    }

    private func amount(_ f: WristFuel) -> some View {
        VStack(spacing: 0) {
            Text(WristFuel.liters(f.n))
                .font(.system(size: 60, weight: .heavy, design: .rounded)).monospacedDigit()
                .contentTransition(.numericText(value: Double(f.n)))
                .animation(.snappy(duration: 0.4).delay(V3Motion.calm ? 0 : V3Liquid.fall), value: f.n)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text("L sur \(WristFuel.liters(f.goal))").font(.system(.body, design: .rounded).weight(.semibold))
            ZStack {
                if added > 0 {
                    Button { undo() } label: {
                        Label("Annuler", systemImage: "arrow.uturn.backward").font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12).frame(minHeight: 32).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).transition(.opacity)
                } else if f.goal > 0 && f.n >= f.goal {
                    Label("Objectif atteint", systemImage: "checkmark").font(.footnote.weight(.semibold)).transition(.opacity)
                }
            }.frame(height: 32)
        }
        .foregroundStyle(.white)
        .shadow(color: WWater.navy.opacity(0.7), radius: 5, y: 1)
        .accessibilityElement(children: .contain)
    }

    private var buttons: some View {
        HStack(spacing: 6) {
            Button("+ 25 cl") { sip(1) }.buttonStyle(WaterButton()).pinch().accessibilityLabel("J'ai bu 25 centilitres")
            Button("+ 50 cl") { sip(2) }.buttonStyle(WaterButton()).accessibilityLabel("J'ai bu 50 centilitres")
        }
    }

    private func sip(_ n: Int) {
        let was = fuel, device = WKInterfaceDevice.current()
        device.play(.click)
        withAnimation { added += n }
        sips += 1
        drop = Date().timeIntervalSinceReferenceDate
        model.fuel("drink", n: n)
        let reached = was.n < was.goal && was.n + n >= was.goal, side = sips % 2 == 0 ? 1.0 : -1.0
        // La vibration tombe avec la goutte.
        DispatchQueue.main.asyncAfter(deadline: .now() + (V3Motion.calm ? 0 : V3Liquid.fall)) {
            slosh.push(1.8 * side)
            device.play(reached ? .success : .directionUp)
        }
    }
    private func undo() {
        let n = added
        withAnimation { added = 0 }
        WKInterfaceDevice.current().play(.click)
        // l'iPhone n'accepte pas plus de quatre verres d'un coup
        var left = n
        while left > 0 { let q = min(left, 4); model.fuel("drink", n: -q); left -= q }
    }
}

/// La gourde ou le shaker, en petit : cartes, prise et notification.
struct WristVessel: View {
    let level: Double
    var width: CGFloat = 40
    var shaker = false
    var drop: Double = 0
    var alive = false
    var body: some View {
        let shape = shaker ? AnyShape(V3ShakerShape()) : AnyShape(V3BottleShape())
        let line = max(1, width * 0.022), capWidth = width * (shaker ? 1.06 : 0.54), capHeight = width * (shaker ? 0.17 : 0.19)
        VStack(spacing: width * 0.03) {
            RoundedRectangle(cornerRadius: capHeight * 0.32, style: .continuous)
                .fill(shaker ? AnyShapeStyle(WTheme.button) : AnyShapeStyle(LinearGradient(colors: [Color(white: 0.96), Color(white: 0.6), Color(white: 0.84)], startPoint: .leading, endPoint: .trailing)))
                .frame(width: capWidth, height: capHeight)
            ZStack {
                shape.fill(Color.white.opacity(0.1))
                V3Liquid(level: level * (shaker ? 0.92 : 0.88), top: shaker ? V3WaterC.shakeTop : V3WaterC.top, bottom: shaker ? V3WaterC.shakeBottom : V3WaterC.bottom,
                         drop: drop, alive: alive && !V3Motion.calm, rate: 30)
                    .clipShape(shape)
                shape.stroke(Color.white.opacity(0.5), lineWidth: line)
            }
            .frame(width: width, height: width * (shaker ? 1.35 : 2.1))
        }
        .accessibilityHidden(true)
    }
}

/// « À prendre » : le shaker se vide et le bouton devient une coche verte.
struct TakeView: View {
    let take: WristTake
    @ObservedObject private var model = WatchModel.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isLuminanceReduced) private var dimmed
    @State private var taken = false
    private static let green = Color(red: 0.19, green: 0.72, blue: 0.36)

    private var line: String { take.p > 0 && take.k != "pre" ? "\(take.p) g de protéines" : take.why ?? "" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 6) {
                    picture.frame(height: 88)
                    Text(take.n).font(.system(.title3, design: .rounded).weight(.bold)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.75)
                    if !line.isEmpty { Text(line).font(.caption).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.center) }
                    confirm.padding(.top, 2)
                    if !taken { Button("Dans 30 min") { later() }.buttonStyle(SecondaryAction()).transition(.opacity) }
                }
                .frame(maxWidth: .infinity).padding(.horizontal, 6)
            }
            .navigationTitle(take.title)
            .navigationBarTitleDisplayMode(.inline)
            .containerBackground(for: .navigation) { RadialGradient(colors: [WTheme.glow, .black], center: .top, startRadius: 0, endRadius: 230) }
        }
        .task(id: taken) {
            guard taken else { return }
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if !Task.isCancelled { dismiss() }
        }
    }

    @ViewBuilder private var picture: some View {
        if take.shake == true {
            WristVessel(level: taken ? 0 : 0.86, width: 56, shaker: true, alive: !dimmed)
                .animation(V3Motion.calm ? .easeInOut(duration: 0.3) : .smooth(duration: 1.1), value: taken)
        } else {
            ZStack {
                Circle().stroke(Color.white.opacity(0.14), lineWidth: 6)
                Circle().trim(from: 0, to: taken ? 1 : 0).stroke(Self.green, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                Text(take.e ?? "🍽️").font(.system(size: 38)).scaleEffect(taken ? 0.82 : 1)
            }
            .frame(width: 80, height: 80)
            .animation(V3Motion.calm ? .easeInOut(duration: 0.3) : .smooth(duration: 0.8), value: taken)
            .accessibilityHidden(true)
        }
    }

    private var confirm: some View {
        Button { confirmTake() } label: {
            ZStack {
                Capsule().fill(taken ? AnyShapeStyle(Self.green) : AnyShapeStyle(WTheme.button))
                if taken { Image(systemName: "checkmark").font(.system(size: 20, weight: .heavy)).transition(.scale.combined(with: .opacity)) }
                else { Text("C'est pris").font(.system(.headline, design: .rounded).weight(.bold)).transition(.opacity) }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: taken ? 48 : .infinity).frame(height: 48)
        }
        .buttonStyle(.plain).disabled(taken).pinch(!taken)
        .accessibilityLabel(taken ? "Noté" : "C'est pris")
    }

    private func confirmTake() {
        guard !taken else { return }
        withAnimation(V3Motion.calm ? .easeInOut(duration: 0.25) : .bouncy(duration: 0.5)) { taken = true }
        model.fuel("take", k: take.k)
        WKInterfaceDevice.current().play(.success)
    }
    private func later() {
        model.fuel("later", k: take.k)
        WKInterfaceDevice.current().play(.click)
        dismiss()
    }
}

/// Les cartes de l'accueil de la montre.
struct WaterCard: View {
    let fuel: WristFuel
    var body: some View {
        Button { WatchModel.shared.open = .water } label: {
            HStack(spacing: 10) {
                WristVessel(level: fuel.part, width: 19)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Eau").font(.caption2.weight(.bold)).foregroundStyle(V3WaterC.top)
                    Text("\(WristFuel.liters(fuel.n)) L").font(.system(.headline, design: .rounded).weight(.bold))
                    Text("sur \(WristFuel.liters(fuel.goal))").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 2)
                Image(systemName: "plus").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 30, height: 30).background(V3WaterC.bottom, in: Circle())
            }
            .padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading).glass()
        }
        .buttonStyle(.plain).accessibilityHint("Noter un verre d'eau")
    }
}
struct TakeCard: View {
    let take: WristTake
    var body: some View {
        let now = take.due <= Date()
        Button { WatchModel.shared.open = .take(take.k) } label: {
            HStack(spacing: 10) {
                Text(take.e ?? "🍽️").font(.title3)
                VStack(alignment: .leading, spacing: 1) {
                    Text(now ? "À prendre" : "À \(take.hour)").font(.caption2.weight(.bold)).foregroundStyle(WTheme.accent)
                    Text(take.n).font(.system(.headline, design: .rounded).weight(.bold)).lineLimit(2).minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading).glass(hot: now)
        }.buttonStyle(.plain)
    }
}
