import SwiftUI
import WatchKit

// Style V3 : fond noir (OLED) avec la lueur de la couleur choisie sur l'iPhone, cartes en verre, très gros chiffres.

/// Les mêmes couleurs que sur l'iPhone (Réglages › Apparence).
enum WTheme {
    static var key: String { UserDefaults.standard.string(forKey: "palette") ?? "orange" }
    static var accent: Color {
        switch key {
        case "rouge": return Color(red: 0.93, green: 0.22, blue: 0.25)
        case "bleu": return Color(red: 0.2, green: 0.5, blue: 0.98)
        case "rose": return Color(red: 0.93, green: 0.3, blue: 0.66)
        case "or": return Color(red: 0.76, green: 0.53, blue: 0.14)
        case "carbone": return Color(red: 0.45, green: 0.5, blue: 0.58)
        case "aurore": return Color(red: 0.1, green: 0.62, blue: 0.58)
        case "magma": return Color(red: 0.94, green: 0.25, blue: 0.06)
        default: return Color(red: 1, green: 0.42, blue: 0.21)
        }
    }
    static var gradient: [Color] {
        switch key {
        case "rouge": return [Color(red: 1, green: 0.45, blue: 0.4), Color(red: 0.9, green: 0.16, blue: 0.2), Color(red: 0.6, green: 0.05, blue: 0.15)]
        case "bleu": return [Color(red: 0.4, green: 0.75, blue: 1), Color(red: 0.2, green: 0.45, blue: 0.95), Color(red: 0.2, green: 0.2, blue: 0.7)]
        case "rose": return [Color(red: 1, green: 0.45, blue: 0.7), Color(red: 0.85, green: 0.3, blue: 0.75), Color(red: 0.5, green: 0.27, blue: 0.9)]
        case "or": return [Color(red: 1, green: 0.87, blue: 0.55), Color(red: 0.85, green: 0.62, blue: 0.2), Color(red: 0.55, green: 0.34, blue: 0.07)]
        case "carbone": return [Color(red: 0.74, green: 0.78, blue: 0.84), Color(red: 0.42, green: 0.46, blue: 0.53), Color(red: 0.16, green: 0.18, blue: 0.22)]
        case "aurore": return [Color(red: 0.3, green: 0.88, blue: 0.72), Color(red: 0.2, green: 0.5, blue: 0.9), Color(red: 0.36, green: 0.2, blue: 0.72)]
        case "magma": return [Color(red: 1, green: 0.7, blue: 0.24), Color(red: 0.94, green: 0.27, blue: 0.07), Color(red: 0.5, green: 0.04, blue: 0.03)]
        default: return [Color(red: 1, green: 0.62, blue: 0.33), Color(red: 1, green: 0.4, blue: 0.22), Color(red: 0.86, green: 0.12, blue: 0.24)]
        }
    }
    static var glow: Color {
        switch key {
        case "rouge": return Color(red: 0.32, green: 0.05, blue: 0.07)
        case "bleu": return Color(red: 0.05, green: 0.13, blue: 0.34)
        case "rose": return Color(red: 0.3, green: 0.08, blue: 0.26)
        case "or": return Color(red: 0.38, green: 0.26, blue: 0.06)
        case "carbone": return Color(red: 0.15, green: 0.17, blue: 0.2)
        case "aurore": return Color(red: 0.04, green: 0.28, blue: 0.27)
        case "magma": return Color(red: 0.36, green: 0.06, blue: 0.02)
        default: return Color(red: 0.3, green: 0.12, blue: 0.06)
        }
    }
    static var button: LinearGradient { LinearGradient(colors: [gradient[0], gradient[1]], startPoint: .topLeading, endPoint: .bottomTrailing) }
    static let surface = Color.white.opacity(0.09)
}

private struct PrimaryAction: ButtonStyle {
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

private struct SecondaryAction: ButtonStyle {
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

private struct Glass: ViewModifier {
    var hot = false
    var radius: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .background(hot ? AnyShapeStyle(LinearGradient(colors: [WTheme.accent.opacity(0.34), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(WTheme.surface), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(hot ? WTheme.accent.opacity(0.6) : Color.white.opacity(0.14), lineWidth: hot ? 1.5 : 1))
    }
}
private extension View { func glass(hot: Bool = false, radius: CGFloat = 20) -> some View { modifier(Glass(hot: hot, radius: radius)) } }

/// Cœur qui bat au rythme de la FC.
private struct Pulse: View {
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
                    Text("Antares").font(.system(.title3, design: .rounded).weight(.heavy))
                }.padding(.leading, 4)
                if model.waiting { Label("En attente de synchro", systemImage: "arrow.triangle.2.circlepath").font(.caption2).foregroundStyle(.secondary).padding(.leading, 4) }
                if let plans = model.state.plans, !plans.isEmpty {
                    ForEach(Array(plans.enumerated()), id: \.element.sid) { index, plan in
                        Button { WKHaptic.start(); model.begin(plan) } label: { planCard(plan, first: index == 0) }
                            .buttonStyle(.plain).accessibilityHint("Lancer cette séance")
                    }
                    Text("CARDIO EN SALLE · SANS L'IPHONE").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).padding(.top, 6).padding(.leading, 4)
                    HStack(spacing: 6) {
                        cardio("figure.run", "Tapis") { indoor("indoor-run", "Tapis de course") }
                        cardio("figure.indoor.cycle", "Vélo") { indoor("indoor-bike", "Vélo en salle") }
                    }
                } else {
                    Text("Ouvre Antares sur l'iPhone pour importer tes séances.").font(.footnote).foregroundStyle(.secondary).padding(10).glass()
                }
            }.padding(.horizontal, 2)
        }
    }

    private func planCard(_ plan: WristPlan, first: Bool) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                if first { Text("AUJOURD'HUI").font(.system(size: 10, weight: .bold)).foregroundStyle(WTheme.accent) }
                Text(plan.name).font(.system(first ? .title3 : .headline, design: .rounded).weight(.bold)).lineLimit(2).minimumScaleFactor(0.75)
                Text("\(plan.ex.count) exercices · \(plan.ex.flatMap(\.sets).count) séries").font(.caption2).foregroundStyle(.secondary)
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

private struct WorkoutView: View {
    let s: WorkoutState
    let bpm: Double
    let send: (String) -> Void
    @State private var editing = false
    @State private var options = false
    @State private var optionEdit = false
    @State private var ending = false
    @State private var discard = false

    private var complete: Bool { s.exDone == true || (s.setCount ?? 0) == 0 }
    private var identity: String { "\(s.workoutID ?? "")-\(s.exIndex ?? 0)-\(s.setIndex ?? 0)-\(s.done ?? 0)" }

    var body: some View {
        GeometryReader { bounds in
            let wide = bounds.size.width >= 182
            ViewThatFits(in: .vertical) {
                main(wide: wide).fixedSize(horizontal: false, vertical: true)
                main(wide: false).fixedSize(horizontal: false, vertical: true)
                ScrollView { main(wide: wide) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .sheet(isPresented: $editing) { CrownEditor(s: s) }
        .onChange(of: identity) { editing = false; optionEdit = false }
        .sheet(isPresented: $options) { optionsSheet }
    }

    private var optionsSheet: some View {
        ScrollView {
            VStack(spacing: 9) {
                Text(s.session ?? "Séance").font(.system(.title3, design: .rounded).bold()).foregroundStyle(WTheme.accent)
                HStack(spacing: 6) {
                    VStack(spacing: 0) {
                        if let start = s.start { Text(Date(timeIntervalSince1970: start / 1000), style: .timer).font(.system(.headline, design: .rounded).bold()).monospacedDigit() }
                        Text("durée").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, minHeight: 48).glass()
                    VStack(spacing: 0) {
                        Text("\(s.done ?? 0)/\(s.total ?? 0)").font(.system(.headline, design: .rounded).bold()).monospacedDigit()
                        Text("séries").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, minHeight: 48).glass()
                }
                ProgressView(value: min(1, Double(s.done ?? 0) / Double(max(1, s.total ?? 1)))).tint(WTheme.accent)
                Text(s.exercise ?? "").font(.subheadline.bold()).multilineTextAlignment(.center)
                Text(s.detail).font(.caption).foregroundStyle(.secondary)
                if !complete {
                    Button("Modifier kg / reps") { optionEdit = true }.buttonStyle(SecondaryAction()).sheet(isPresented: $optionEdit) { CrownEditor(s: s) }
                    Button("Valider la série") { options = false; send("validate") }.buttonStyle(PrimaryAction())
                }
                HStack {
                    Button { options = false; send("previous") } label: { Image(systemName: "chevron.left") }
                        .disabled((s.exIndex ?? 1) <= 1).accessibilityLabel("Exercice précédent")
                    Text("Exercice \(s.exIndex ?? 1)/\(s.exCount ?? 1)").font(.caption).fixedSize()
                    Button { options = false; send("next") } label: { Image(systemName: "chevron.right") }
                        .disabled((s.exIndex ?? 1) >= (s.exCount ?? 1)).accessibilityLabel("Exercice suivant")
                }
                if let n = s.next, !n.isEmpty { Text("Ensuite · " + n).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                Button("Terminer la séance") { ending = true }.buttonStyle(SecondaryAction())
                    .confirmationDialog("Terminer la séance ?", isPresented: $ending) {
                        if (s.done ?? 0) > 0 { Button("Enregistrer") { options = false; send("finish") } }
                        Button("Abandonner", role: .destructive) { discard = true }
                        Button("Continuer", role: .cancel) {}
                    }
                    .alert("Abandonner sans enregistrer ?", isPresented: $discard) {
                        Button("Annuler", role: .cancel) {}
                        Button("Abandonner", role: .destructive) { options = false; send("discard") }
                    }
            }
        }
    }

    private var kgText: String {
        let kg = s.kg?.replacingOccurrences(of: ".", with: ",") ?? ""
        return kg.isEmpty ? "—" : kg
    }

    /// Une pastille par série de l'exercice : faites en couleur, en cours entourée.
    private func dots(_ wide: Bool) -> some View {
        let n = min(s.setCount ?? 0, 10), cur = (s.setIndex ?? 1) - 1
        return HStack(spacing: 3) {
            ForEach(0..<max(n, 0), id: \.self) { i in
                Capsule().fill(i < cur || (complete && i <= cur) ? WTheme.accent : (i == cur ? Color.white.opacity(0.55) : Color.white.opacity(0.18)))
                    .frame(width: i == cur && !complete ? (wide ? 16 : 13) : (wide ? 8 : 7), height: 5)
                    .animation(.spring(response: 0.3), value: cur)
            }
        }
    }

    private func main(wide: Bool) -> some View {
        VStack(spacing: wide ? 7 : 5) {
            HStack(spacing: 5) {
                dots(wide)
                Spacer()
                if bpm > 0 { Pulse(bpm: bpm) }
                else if let start = s.start { Text(Date(timeIntervalSince1970: start / 1000), style: .timer).fixedSize().foregroundStyle(.secondary) }
                Button { options = true } label: {
                    Image(systemName: "ellipsis").frame(width: wide ? 40 : 34, height: wide ? 30 : 26).background(WTheme.surface, in: Capsule())
                }.buttonStyle(.plain).accessibilityLabel("Exercices et fin de séance")
            }.font(.system(size: wide ? 15 : 13, weight: .semibold, design: .rounded)).monospacedDigit()
            VStack(alignment: .leading, spacing: 0) {
                Text("Série \(s.setIndex ?? 1)/\(s.setCount ?? 1) · exo \(s.exIndex ?? 1)/\(s.exCount ?? 1)").font(.system(size: 10, weight: .semibold)).foregroundStyle(WTheme.accent)
                Text(s.exercise ?? "Séance").font(.system(size: wide ? 19 : 16, weight: .bold, design: .rounded))
                    .lineLimit(2).minimumScaleFactor(0.74).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if let end = s.restEndDate, end > context.date {
                    rest(end: end, now: context.date, wide: wide)
                } else if complete {
                    VStack(spacing: 8) {
                        Label("Exercice terminé", systemImage: "checkmark.circle.fill").font(.footnote.bold()).foregroundStyle(WTheme.accent)
                        Button((s.exIndex ?? 1) < (s.exCount ?? 1) ? "Exercice suivant" : "Bilan de la séance") {
                            if (s.exIndex ?? 1) < (s.exCount ?? 1) { send("next") } else { options = true }
                        }.buttonStyle(PrimaryAction())
                    }
                } else {
                    VStack(spacing: 7) {
                        Button { editing = true } label: {
                            HStack(spacing: 6) {
                                VStack(spacing: 0) {
                                    Text(kgText).font(.system(size: wide ? 32 : 26, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.55)
                                    Text("kg").font(.system(size: 10, weight: .semibold)).foregroundStyle(WTheme.accent)
                                }.frame(maxWidth: .infinity, minHeight: wide ? 62 : 54).glass(hot: true)
                                VStack(spacing: 0) {
                                    Text(s.reps ?? "—").font(.system(size: wide ? 32 : 26, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.55)
                                    Text("rép.").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity, minHeight: wide ? 62 : 54).glass()
                            }
                        }.buttonStyle(.plain).accessibilityLabel("Charge \(kgText) kilos, \(s.reps ?? "") répétitions").accessibilityHint("Modifier avec la couronne")
                        Button { send("validate") } label: { Label("Série validée", systemImage: "checkmark") }.buttonStyle(PrimaryAction())
                    }
                }
            }
        }.padding(.horizontal, 4).monospacedDigit()
    }

    private func rest(end: Date, now: Date, wide: Bool) -> some View {
        let left = end.timeIntervalSince(now), total = max(1, s.restTotal ?? 1)
        let size: CGFloat = wide ? 100 : 84
        return VStack(spacing: 7) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.12), lineWidth: wide ? 10 : 8)
                    Circle().trim(from: 0, to: min(1, left / total))
                        .stroke(AngularGradient(colors: WTheme.gradient.reversed() + [WTheme.gradient[2]], center: .center), style: StrokeStyle(lineWidth: wide ? 10 : 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .shadow(color: WTheme.accent.opacity(0.5), radius: 4)
                        .animation(.linear(duration: 1), value: left)
                    VStack(spacing: 0) {
                        Text("REPOS").font(.system(size: 9, weight: .bold)).foregroundStyle(left <= 10 ? WTheme.accent : .secondary)
                        Text(timerInterval: now...end, countsDown: true)
                            .font(.system(size: wide ? 28 : 23, weight: .heavy, design: .rounded)).monospacedDigit()
                            .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.6)
                    }.padding(.horizontal, 8)
                }
                .frame(width: size, height: size)
                .scaleEffect(left <= 3 ? 1.05 : 1).animation(.easeInOut(duration: 0.4), value: left <= 3)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Ensuite").font(.caption2).foregroundStyle(.secondary)
                    Text(s.detail).font(.system(size: wide ? 14 : 12, weight: .semibold, design: .rounded)).lineLimit(3).minimumScaleFactor(0.75)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 6) {
                Button("+15 s") { send("plus15") }.buttonStyle(SecondaryAction()).accessibilityLabel("Ajouter quinze secondes")
                Button("Passer") { send("skipRest") }.buttonStyle(SecondaryAction())
            }
        }
    }
}

private struct CrownEditor: View {
    let s: WorkoutState
    @State private var onReps = false
    @State private var load: Double
    @State private var count: Double
    @AppStorage("kgStep") private var step = 2.5
    init(s: WorkoutState) {
        self.s = s
        _load = State(initialValue: Double((s.kg ?? "").replacingOccurrences(of: ",", with: ".")) ?? 0)
        _count = State(initialValue: Double(s.reps ?? "") ?? 10)
    }
    private func kg(_ v: Double) -> String { v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }
    private func tile(_ value: String, _ unit: String, _ sel: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            VStack(spacing: 0) {
                Text(value).font(.system(size: 30, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
                Text(unit).font(.caption2).foregroundStyle(sel ? WTheme.accent : .secondary)
            }.frame(maxWidth: .infinity).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 14).fill(sel ? WTheme.accent.opacity(0.24) : Color.white.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(sel ? WTheme.accent : Color.clear, lineWidth: 2))
        }.buttonStyle(.plain)
    }
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                tile(kg(load), "kg", !onReps) { onReps = false }
                tile("\(Int(count))", "rép.", onReps) { onReps = true }
            }
            .focusable()
            .digitalCrownRotation(onReps ? $count : $load,
                                  from: onReps ? 1 : 0, through: onReps ? 50 : 400,
                                  by: onReps ? 1 : step, sensitivity: .low,
                                  isContinuous: false, isHapticFeedbackEnabled: true)
            HStack(spacing: 6) {
                Button { if onReps { count = max(1, count - 1) } else { load = max(0, load - step) } } label: { Image(systemName: "minus").frame(maxWidth: .infinity) }.buttonStyle(SecondaryAction())
                Button { if onReps { count = min(50, count + 1) } else { load = min(400, load + step) } } label: { Image(systemName: "plus").frame(maxWidth: .infinity) }.buttonStyle(SecondaryAction())
            }
            if !onReps {
                Button(step == 2.5 ? "Pas : 2,5 kg" : "Pas : 5 kg") { step = step == 2.5 ? 5 : 2.5 }.font(.caption2).buttonStyle(.plain).foregroundStyle(.secondary)
            }
            Button("Valider la série") {
                guard let now = WatchModel.shared.state.workoutID, now == s.workoutID,
                      WatchModel.shared.state.exIndex == s.exIndex, WatchModel.shared.state.setIndex == s.setIndex else { return }
                WatchModel.shared.send("validate", kg: String(load), reps: String(Int(count)))
            }.buttonStyle(PrimaryAction())
        }.monospacedDigit()
    }
}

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
