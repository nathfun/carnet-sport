import SwiftUI
import WatchKit

// Style V3 : fond noir (OLED) avec la lueur de la couleur choisie sur l'iPhone, cartes en verre, très gros chiffres.

/// Les mêmes couleurs que sur l'iPhone (Réglages › Apparence).
enum WTheme {
    static var key: String { UserDefaults.standard.string(forKey: "palette") ?? "orange" }
    static var accent: Color {
        switch key {
        case "rouge": return Color(red: 0.84, green: 0.07, blue: 0.1)
        case "bleu": return Color(red: 0.08, green: 0.58, blue: 0.55)
        case "rose": return Color(red: 0.84, green: 0.28, blue: 0.7)
        case "or": return Color(red: 0.76, green: 0.53, blue: 0.14)
        case "carbone": return Color(red: 0.42, green: 0.48, blue: 0.56)
        default: return Color(red: 0.94, green: 0.29, blue: 0.07)
        }
    }
    static var gradient: [Color] {
        switch key {
        case "rouge": return [Color(red: 0.95, green: 0.25, blue: 0.22), Color(red: 0.78, green: 0.05, blue: 0.08), Color(red: 0.27, green: 0.01, blue: 0.03)]
        case "bleu": return [Color(red: 0.3, green: 0.88, blue: 0.72), Color(red: 0.2, green: 0.5, blue: 0.9), Color(red: 0.36, green: 0.2, blue: 0.72)]
        case "rose": return [Color(red: 1, green: 0.52, blue: 0.74), Color(red: 0.68, green: 0.27, blue: 0.88), Color(red: 0.22, green: 0.2, blue: 0.72)]
        case "or": return [Color(red: 1, green: 0.87, blue: 0.55), Color(red: 0.85, green: 0.62, blue: 0.2), Color(red: 0.55, green: 0.34, blue: 0.07)]
        case "carbone": return [Color(red: 0.93, green: 0.95, blue: 0.98), Color(red: 0.5, green: 0.55, blue: 0.62), Color(red: 0.12, green: 0.13, blue: 0.16)]
        default: return [Color(red: 1, green: 0.7, blue: 0.24), Color(red: 0.94, green: 0.27, blue: 0.07), Color(red: 0.5, green: 0.04, blue: 0.03)]
        }
    }
    static var glow: Color {
        switch key {
        case "rouge": return Color(red: 0.29, green: 0.02, blue: 0.034)
        case "bleu": return Color(red: 0.034, green: 0.238, blue: 0.23)
        case "rose": return Color(red: 0.306, green: 0.06, blue: 0.255)
        case "or": return Color(red: 0.38, green: 0.26, blue: 0.06)
        case "carbone": return Color(red: 0.17, green: 0.19, blue: 0.225)
        default: return Color(red: 0.34, green: 0.076, blue: 0.025)
        }
    }
    /// Plus foncé que le dégradé, pour que le texte blanc reste lisible.
    static var buttonColors: [Color] {
        switch key {
        case "rouge": return [Color(red: 0.86, green: 0.1, blue: 0.11), Color(red: 0.56, green: 0.02, blue: 0.05)]
        case "bleu": return [Color(red: 0.05, green: 0.54, blue: 0.51), Color(red: 0.2, green: 0.36, blue: 0.85)]
        case "rose": return [Color(red: 0.86, green: 0.26, blue: 0.6), Color(red: 0.42, green: 0.26, blue: 0.86)]
        case "or": return [Color(red: 0.78, green: 0.55, blue: 0.15), Color(red: 0.5, green: 0.31, blue: 0.06)]
        case "carbone": return [Color(red: 0.38, green: 0.42, blue: 0.48), Color(red: 0.13, green: 0.14, blue: 0.17)]
        default: return [Color(red: 0.95, green: 0.36, blue: 0.06), Color(red: 0.78, green: 0.12, blue: 0.05)]
        }
    }
    static var button: LinearGradient { LinearGradient(colors: buttonColors, startPoint: .topLeading, endPoint: .bottomTrailing) }
    static let surface = Color.white.opacity(0.09)
}

struct PrimaryAction: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .lineLimit(1).minimumScaleFactor(0.78)
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(.white)
            .background(WTheme.button.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
            .shadow(color: WTheme.accent.opacity(0.45), radius: 8, y: 3)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

struct SecondaryAction: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .lineLimit(1).minimumScaleFactor(0.78)
            .frame(maxWidth: .infinity, minHeight: 42)
            .foregroundStyle(.white)
            .background(Color.white.opacity(configuration.isPressed ? 0.2 : 0.11), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.16)))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

struct Glass: ViewModifier {
    var hot = false
    var radius: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .background(hot ? AnyShapeStyle(LinearGradient(colors: [WTheme.accent.opacity(0.34), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(WTheme.surface), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(hot ? WTheme.accent.opacity(0.6) : Color.white.opacity(0.14), lineWidth: hot ? 1.5 : 1))
    }
}
extension View {
    /// Double tap (pincer deux fois les doigts) : lance l'action principale, sans toucher l'écran. watchOS 11 et montres compatibles.
    @ViewBuilder func pinch(_ on: Bool = true) -> some View {
        if #available(watchOS 11.0, *) { handGestureShortcut(.primaryAction, isEnabled: on) } else { self }
    }
}

/// La barre de la séance, la même que sur l'iPhone : une plaque par exercice.
struct WristBar: View {
    let loads: [Double]
    var height: CGFloat = 20
    var body: some View {
        let L = Array(loads.prefix(12)), n = max(L.count - 1, 3)
        HStack(spacing: 3) {
            ForEach(Array(L.enumerated()), id: \.offset) { i, v in
                let h = height * (1 - 0.45 * CGFloat(i) / CGFloat(n))
                ZStack(alignment: .bottom) {
                    Color(white: 0.12)
                    LinearGradient(colors: [WTheme.gradient[0], WTheme.gradient[1]], startPoint: .top, endPoint: .bottom).frame(height: h * min(max(v, 0), 1))
                }
                .frame(width: height * 0.38, height: h).clipShape(RoundedRectangle(cornerRadius: 2.5, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 2.5, style: .continuous).strokeBorder(Color.white.opacity(v >= 1 ? 0.25 : 0.45), lineWidth: 0.8))
            }
        }
        .frame(height: height)
        .background { Capsule().fill(Color(white: 0.5)).frame(height: 2.5).padding(.horizontal, -6) }.padding(.horizontal, 6)
        .animation(.spring(duration: 0.5, bounce: 0.25), value: loads)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(loads.filter { $0 >= 1 }.count) exercices terminés sur \(loads.count)")
    }
}
extension View { func glass(hot: Bool = false, radius: CGFloat = 20) -> some View { modifier(Glass(hot: hot, radius: radius)) } }

/// Cœur qui bat au rythme de la FC.
struct Pulse: View {
    let bpm: Double
    @State private var beat = false
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "heart.fill").foregroundStyle(Color(red: 1, green: 0.32, blue: 0.42))
                .scaleEffect(beat ? 1.18 : 0.92)
                .animation(.easeInOut(duration: max(0.25, 30 / max(bpm, 40))).repeatForever(autoreverses: true), value: beat)
            Text("\(Int(bpm))")
        }
        .onAppear { beat = true }
        .accessibilityLabel("\(Int(bpm)) battements par minute")
    }
}

/// Le cercle de couleur qui remplit l'écran au lancement d'une séance, comme sur l'iPhone.
private struct LaunchCircle: View {
    let name: String
    let phase: Int
    @State private var grow = false
    var body: some View {
        GeometryReader { g in
            let d = hypot(g.size.width, g.size.height) * 1.1
            ZStack {
                Circle().fill(LinearGradient(colors: WTheme.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: d, height: d).scaleEffect(grow ? 1 : 0.02)
                VStack(spacing: 6) {
                    Image(systemName: "flame.fill").font(.system(size: 34, weight: .bold))
                    Text(name).font(.system(.headline, design: .rounded).weight(.heavy)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    Text("C'est parti").font(.caption2.weight(.semibold)).opacity(0.85)
                }
                .foregroundStyle(.white).padding(.horizontal, 10)
                .opacity(phase == 2 ? 1 : 0).scaleEffect(phase == 2 ? 1 : 0.7)
                .animation(.spring(response: 0.35, dampingFraction: 0.7), value: phase)
            }
            .frame(width: g.size.width, height: g.size.height)
            .scaleEffect(phase == 3 ? 1.25 : 1).opacity(phase == 3 ? 0 : 1)
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeIn(duration: 0.35)) { grow = true } }
    }
}

struct ContentView: View {
    @ObservedObject private var model = WatchModel.shared
    @ObservedObject private var keeper = WorkoutKeeper.shared
    @AppStorage("palette") private var palette = "orange"
    @State private var launch = 0
    @State private var launchName = ""

    func indoor(_ id: String, _ name: String) {
        let row = WristSet(kg: "", r: "1", t: "", ok: false)
        let ex = WristExercise(id: id, n: name, reps: "1", rest: 0, sets: [row], skipped: false)
        model.begin(WristPlan(sid: id, name: name, ex: [ex], exRest: 0))
    }

    var body: some View {
        ZStack {
            Group { screen }
                .scaleEffect(launch == 2 ? 1.12 : 1)
            if launch != 0 { LaunchCircle(name: launchName, phase: launch).allowsHitTesting(launch != 3) }
        }
        .background(RadialGradient(colors: [WTheme.glow, .black], center: .top, startRadius: 0, endRadius: 230).ignoresSafeArea())
        .tint(WTheme.accent)
        .id(palette)
        .sheet(item: $model.open) { fuelScreen($0) }
        .onOpenURL { if $0.scheme == "carnet" { model.show($0.host() ?? "") } }
        .onChange(of: palette) { WatchImages.shared.reset() }
        .onChange(of: model.state.active) { was, now in
            guard now, !was, !model.state.indoor, let st = model.state.start, Date().timeIntervalSince1970 * 1000 - st < 20_000 else { return }
            launchName = model.state.session ?? "Séance"
            launch = 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                launch = 2
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) { launch = 3 }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { launch = 0 }
                }
            }
        }
    }

    @ViewBuilder private func fuelScreen(_ s: FuelScreen) -> some View {
        switch s {
        case .water: WaterView()
        case .take(let k): if let t = model.state.fuel?.takes.first(where: { $0.k == k }) { TakeView(take: t) }
        }
    }

    @ViewBuilder private var screen: some View {
        if model.state.active && launch != 1 {
            if model.state.indoor {
                IndoorView(state: model.state, bpm: keeper.heartRate)
            } else {
                WorkoutView(s: model.state, bpm: keeper.heartRate, send: { model.send($0) })
            }
        } else {
            home
        }
    }

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill").foregroundStyle(LinearGradient(colors: WTheme.gradient, startPoint: .top, endPoint: .bottom))
                    Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Antares").font(.system(.title3, design: .rounded).weight(.heavy))
                }.padding(.leading, 4)
                if model.waiting { Label("En attente de synchro", systemImage: "arrow.triangle.2.circlepath").font(.caption2).foregroundStyle(.secondary).padding(.leading, 4) }
                let fuel = model.state.fuel?.on(Date()), take = fuel?.next(Date()), dueNow = take.map { $0.due <= Date() } ?? false
                if let take, dueNow { TakeCard(take: take) }
                if let plans = model.state.plans, !plans.isEmpty {
                    ForEach(Array(plans.enumerated()), id: \.element.sid) { index, plan in
                        Button { WKHaptic.start(); model.begin(plan) } label: { planCard(plan, first: index == 0) }
                            .buttonStyle(.plain).pinch(index == 0).accessibilityHint("Lancer cette séance")
                    }
                    if let fuel { WaterCard(fuel: fuel) }
                    if let take, !dueNow { TakeCard(take: take) }
                    Text("Cardio en salle, sans l'iPhone").font(.caption2.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 6).padding(.leading, 4)
                    HStack(spacing: 6) {
                        cardio("figure.run", "Tapis") { indoor("indoor-run", "Tapis de course") }
                        cardio("figure.indoor.cycle", "Vélo") { indoor("indoor-bike", "Vélo en salle") }
                    }
                } else {
                    if let fuel { WaterCard(fuel: fuel) }
                    Text("Ouvre l'app sur l'iPhone pour importer tes séances.").font(.footnote).foregroundStyle(.secondary).padding(10).glass()
                }
            }.padding(.horizontal, 2)
        }
    }

    private func planCard(_ plan: WristPlan, first: Bool) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                if first { Text("Aujourd'hui").font(.caption2.weight(.bold)).foregroundStyle(WTheme.accent) }
                Text(plan.name).font(.system(first ? .title3 : .headline, design: .rounded).weight(.bold)).lineLimit(2).minimumScaleFactor(0.75)
                Text("\(plan.ex.count) exercices · \(plan.ex.flatMap(\.sets).count) séries").font(.caption2).foregroundStyle(.secondary)
                if first { WristBar(loads: Array(repeating: 0, count: plan.ex.count), height: 18).padding(.top, 3) }
            }
            Spacer(minLength: 2)
            Image(systemName: "play.fill").font(.system(size: first ? 15 : 12, weight: .bold)).foregroundStyle(.white)
                .frame(width: first ? 36 : 28, height: first ? 36 : 28)
                .background(first ? AnyShapeStyle(WTheme.button) : AnyShapeStyle(Color.white.opacity(0.14)), in: Circle())
        }
        .padding(.horizontal, 12).padding(.vertical, first ? 12 : 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(hot: first)
    }

    private func cardio(_ icon: String, _ t: String, _ go: @escaping () -> Void) -> some View {
        Button(action: { WKHaptic.start(); go() }) {
            VStack(spacing: 3) { Image(systemName: icon).font(.title3); Text(t).font(.caption2.weight(.semibold)) }
                .frame(maxWidth: .infinity, minHeight: 56).glass(radius: 16)
        }.buttonStyle(.plain)
    }
}

enum WKHaptic { static func start() { WKInterfaceDevice.current().play(.start) } }

private struct IndoorView: View {
    let state: WorkoutState
    let bpm: Double
    @State private var distance = 0.0
    @State private var confirm = false
    @State private var discard = false
    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Label(state.session ?? "Cardio", systemImage: state.current?.sid == "indoor-bike" ? "figure.indoor.cycle" : "figure.run")
                    .font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(WTheme.accent)
                if let t = state.start {
                    Text(Date(timeIntervalSince1970: t / 1000), style: .timer).font(.system(size: 38, weight: .heavy, design: .rounded)).monospacedDigit()
                }
                if bpm > 0 { Pulse(bpm: bpm).font(.system(.title3, design: .rounded).weight(.bold)) }
                VStack(spacing: 0) {
                    Text("\(distance, specifier: "%.1f")").font(.system(size: 30, weight: .heavy, design: .rounded)).monospacedDigit()
                    Text("km · couronne").font(.caption2).foregroundStyle(WTheme.accent)
                }
                .frame(maxWidth: .infinity, minHeight: 60).glass(hot: true)
                .focusable()
                .digitalCrownRotation($distance, from: 0, through: 300, by: 0.1, sensitivity: .medium)
                Button("Terminer") { confirm = true }.buttonStyle(PrimaryAction())
                    .confirmationDialog("Terminer ?", isPresented: $confirm) {
                        Button("Enregistrer") { WatchModel.shared.send("finish", kg: String((distance * 10).rounded() / 10)) }
                        Button("Abandonner", role: .destructive) { discard = true }
                    }
                    .alert("Abandonner sans enregistrer ?", isPresented: $discard) {
                        Button("Annuler", role: .cancel) {}
                        Button("Abandonner", role: .destructive) { WatchModel.shared.send("discard") }
                    }
            }
        }
    }
}
