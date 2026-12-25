import SwiftUI
import UserNotifications

// MARK: - Collations, protéines et eau (Premium) : le lien avec le moteur (nutri2.js)

struct FuelTake: Decodable, Identifiable, Hashable {
    let k, n, e, why: String
    let at, until: Double
    /// 0 : à prendre, 1 : prise, 2 : passée pour aujourd'hui.
    var st: Int
    let p, kcal: Double
    var id: String { k }
    var whey: Bool { n.hasPrefix("Whey") }
}
struct FuelWater: Decodable {
    var on: Bool
    /// En verres de 25 cl.
    var n: Int
    let base, auto, extra, goal: Int
    let due: Bool
    var part: Double { min(1, Double(n) / Double(max(goal, 1))) }
}
struct FuelSet: Decodable, Equatable { var pre, post, rest, water: Bool; var prot: String; var goal: Int }
struct FuelDay: Decodable {
    let day, due: String
    let hide, lait: Bool
    var takes: [FuelTake]
    var set: FuelSet
    var water: FuelWater
}

@MainActor final class Fuel: ObservableObject {
    static let shared = Fuel()
    /// Une seule fenêtre à la fois : une prise à confirmer, ou l'eau.
    struct Ask: Identifiable { let id = UUID(); let take: FuelTake? }
    @Published var day: FuelDay?
    @Published var ask: Ask?
    /// Un de plus à chaque verre : la gourde laisse tomber une goutte.
    @Published var sips = 0
    /// Notification touchée : la fenêtre s'ouvre sur ce qu'elle annonçait.
    @Published var knock = 0
    private(set) var forced = ""
    private var flying = 0

    static func liters(_ glasses: Int) -> String { Fmt.num(Double(glasses) * 0.25, 2) }

    func premium(_ on: Bool) async {
        _ = await Nut.shared.get(NutOK.self, "fuelpro", ["on": on])
        await load()
    }
    func load() async {
        guard Premium.shared.unlocked else { day = nil; return }
        guard flying == 0, let v = await Nut.shared.get(FuelDay.self, "fuel"), flying == 0 else { return }
        withAnimation(V3Motion.pass) { day = v }
    }
    /// L'écran répond tout de suite, le moteur enregistre derrière.
    private func send(_ fn: String, _ a: [String: Any]) {
        flying += 1
        Task {
            await Nut.shared.act(fn, a)
            flying -= 1
            await load()
        }
    }
    func drink(_ glasses: Int) {
        guard var d = day, glasses > 0 || d.water.n > 0 else { return }
        let before = d.water.n
        d.water.n = min(40, max(0, before + glasses))
        withAnimation(V3Motion.land) { day = d }
        if glasses > 0 {
            sips += 1
            let reached = before < d.water.goal && d.water.n >= d.water.goal
            // La vibration tombe avec la goutte.
            DispatchQueue.main.asyncAfter(deadline: .now() + (V3Motion.calm ? 0 : V3Liquid.fall)) {
                if reached { Haptic.note(.success) } else { Haptic.hit(.soft) }
            }
            Notifier.clearFuel("eau-")
        } else { Haptic.select() }
        send("fuelact", ["a": "drink", "n": glasses])
    }
    /// take, skip, later ou undo.
    func mark(_ k: String, _ a: String) {
        guard var d = day, let i = d.takes.firstIndex(where: { $0.k == k }) else { return }
        d.takes[i].st = a == "take" ? 1 : a == "skip" ? 2 : 0
        withAnimation(V3Motion.land) { day = d }
        if a == "take" { Haptic.note(.success) } else { Haptic.select() }
        Notifier.clearFuel("nut-")
        send("fuelact", ["a": a, "k": k, "day": d.day])
    }
    func change(_ s: FuelSet) {
        guard var d = day, d.set != s else { return }
        d.set = s; d.water.on = s.water
        withAnimation(V3Motion.touch) { day = d }
        send("fuelset", ["pre": s.pre, "post": s.post, "rest": s.rest, "water": s.water, "prot": s.prot, "goal": s.goal])
    }

    // MARK: La fenêtre à l'arrivée dans l'app

    func open(_ k: String) { forced = k; knock += 1 }

    /// Ce qu'il y a à demander maintenant. Chaque prise n'est demandée qu'une fois, l'eau toutes les 3 heures au plus.
    func choose() -> Ask? {
        guard let d = day else { return nil }
        let want = forced, u = UserDefaults.standard
        forced = ""
        if want == "eau" { return d.water.on ? Ask(take: nil) : nil }
        if !want.isEmpty { return d.takes.first { $0.k == want && $0.st == 0 }.map { Ask(take: $0) } }
        var seen = u.stringArray(forKey: "fuelSeen") ?? []
        if let t = d.takes.first(where: { $0.k == d.due && $0.st == 0 }) {
            let key = "\(d.day)-\(t.k)-\(Int(t.until))"
            if !seen.contains(key) {
                seen.append(key); u.set(Array(seen.suffix(20)), forKey: "fuelSeen")
                return Ask(take: t)
            }
        }
        if d.water.due, Date().timeIntervalSince1970 - u.double(forKey: "fuelWaterSeen") > 3 * 3600 {
            u.set(Date().timeIntervalSince1970, forKey: "fuelWaterSeen")
            return Ask(take: nil)
        }
        return nil
    }
}

/// Ouvre la fenêtre quand on arrive dans l'app, jamais par-dessus autre chose.
struct FuelHost: ViewModifier {
    /// L'écran est libre. Vrai en paramètre : la personne vient de toucher une notification, l'onglet importe peu.
    let free: (Bool) -> Bool
    @ObservedObject private var fuel = Fuel.shared
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var store = V3Store.shared
    @Environment(\.scenePhase) private var phase
    @State private var visit = 0
    func body(content: Content) -> some View {
        content
            .background { Color.clear.sheet(item: $fuel.ask) { V3FuelSheet(ask: $0) } }
            .task(id: pro.unlocked) { await fuel.premium(pro.unlocked) }
            .task(id: visit) { await arrive() }
            .onChange(of: phase) { _, p in if p == .active { visit += 1 } }
            .onChange(of: fuel.knock) { _, _ in visit += 1 }
    }
    private func arrive() async {
        // Le temps de voir l'accueil : la fenêtre se pose dessus, elle ne le remplace pas.
        try? await Task.sleep(nanoseconds: fuel.forced.isEmpty ? 1_600_000_000 : 600_000_000)
        for _ in 0..<5 {
            guard !Task.isCancelled, phase != .background else { return }
            let root = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.keyWindow?.rootViewController
            if pro.unlocked, free(!fuel.forced.isEmpty), root?.presentedViewController == nil {
                await fuel.load()
                guard !Task.isCancelled else { return }
                if fuel.day != nil { if fuel.ask == nil { fuel.ask = fuel.choose() }; return }
            }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }
}

// MARK: - La fenêtre

/// « Ta collation, c'est fait ? » ou « Une gorgée d'eau ? ». Une feuille d'Apple : son fond est en Liquid Glass sur iOS 26.
struct V3FuelSheet: View {
    let ask: Fuel.Ask
    @ObservedObject private var fuel = Fuel.shared
    @Environment(\.dismiss) private var dismiss
    @Namespace private var glass
    private enum Step { case take, done, water }
    @State private var step: Step
    /// Un verre a été bu dans cette fenêtre.
    @State private var drank = false
    @State private var shown = false

    init(ask: Fuel.Ask) {
        self.ask = ask
        _step = State(initialValue: ask.take == nil ? .water : .take)
    }
    private var water: FuelWater? { fuel.day?.water }
    private var full: Bool { (water?.part ?? 0) >= 1 }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero.frame(height: 262)
                words.padding(.top, 14)
                buttons.padding(.top, 24)
            }
            .padding(.horizontal, 24).padding(.top, 34).padding(.bottom, 16)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
        .foregroundStyle(V3C.ink)
        .background { glow }
        .presentationDetents([.height(570), .large]).presentationDragIndicator(.visible)
        .modifier(V3SheetGlass())
        .preferredColorScheme(V3C.scheme).tint(V3C.accent)
        .onAppear { withAnimation(V3Motion.land.delay(0.12)) { shown = true } }
    }

    /// Une lumière douce derrière la gourde, de la couleur de ce qu'on boit.
    private var glow: some View {
        let c = step == .water ? V3WaterC.bottom : V3C.accent
        return RadialGradient(colors: [c.opacity(V3C.light ? 0.2 : 0.38), .clear], center: UnitPoint(x: 0.5, y: 0.26), startRadius: 0, endRadius: 260)
            .ignoresSafeArea().allowsHitTesting(false).animation(V3Motion.pass, value: step == .water)
    }

    // MARK: L'image

    @ViewBuilder private var hero: some View {
        ZStack {
            if step == .water {
                V3Bottle(level: water?.part ?? 0, width: 108, sips: fuel.sips, real: true).transition(swap)
            } else if let t = ask.take {
                Group {
                    if t.whey { V3Bottle(level: step == .done ? 0.05 : 0.78, width: 132, shaker: true, real: true) }
                    else { FuelPlate(e: t.e, done: step == .done) }
                }.transition(swap)
            }
        }
        .scaleEffect(shown || V3Motion.calm ? 1 : 0.7).opacity(shown ? 1 : 0)
    }
    private var swap: AnyTransition {
        V3Motion.calm ? AnyTransition.opacity : AnyTransition.asymmetric(insertion: AnyTransition.opacity.combined(with: .offset(x: 90, y: 0)), removal: AnyTransition.opacity.combined(with: .offset(x: -90, y: 0)))
    }

    // MARK: Les mots

    @ViewBuilder private var words: some View {
        VStack(spacing: 6) {
            if step == .water, let w = water {
                Text(full ? "Objectif atteint" : drank ? "Bien joué" : ask.take == nil ? "Une gorgée d'eau ?" : "Et un peu d'eau avec ?")
                    .font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader).contentTransition(.opacity)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Fuel.liters(w.n)).v3Rounded(40, .bold).foregroundStyle(V3WaterC.text).contentTransition(.numericText(value: Double(w.n)))
                    Text("L sur \(Fuel.liters(w.goal))").font(.title3.weight(.medium)).foregroundStyle(.secondary)
                }.accessibilityElement(children: .combine)
            } else if let t = ask.take {
                Text(step == .done ? "C'est noté" : question(t)).font(.title2.weight(.bold)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                Text(step == .done ? "Ajouté à ton journal." : detail(t)).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(minHeight: 82, alignment: .top)
    }
    private func question(_ t: FuelTake) -> String {
        if t.k == "post" { return t.whey ? "Ta whey, c'est fait ?" : "Tes protéines, c'est fait ?" }
        return "Ta collation, c'est fait ?"
    }
    private func detail(_ t: FuelTake) -> String {
        t.k == "pre" ? "\(t.n)\n\(t.why)" : "\(t.n), \(Fmt.num(t.p, 0)) g de protéines\n\(t.why)"
    }

    // MARK: Les boutons

    /// Du verre qui se transforme : les boutons se fondent en une seule coche quand c'est pris.
    @ViewBuilder private var buttons: some View {
        V3GlassGroup(spacing: 10) {
            VStack(spacing: 12) {
                switch step {
                case .take: takeButtons
                case .done:
                    Image(systemName: "checkmark").font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 64, height: 64).v3Glass(Circle(), tint: V3C.green).v3GlassID("a", glass)
                        .frame(maxWidth: .infinity).accessibilityLabel("C'est noté")
                case .water: waterButtons
                }
            }
        }.frame(minHeight: 124, alignment: .top)
    }
    @ViewBuilder private var takeButtons: some View {
        Button { confirm() } label: { Text("C'est pris") }.buttonStyle(V3PrimaryStyle()).v3GlassID("a", glass)
        HStack(spacing: 12) {
            side("Dans 30 min", "b") { answer("later") }
            side("Pas aujourd'hui", "c") { answer("skip") }
        }
    }
    @ViewBuilder private var waterButtons: some View {
        HStack(spacing: 12) {
            side("25 cl", "b", icon: "plus") { sip(1) }
            side("50 cl", "c", icon: "plus") { sip(2) }
        }
        if drank { Button { dismiss() } label: { Text("C'est bon") }.buttonStyle(V3PrimaryStyle()).v3GlassID("a", glass) }
        else {
            Button { Haptic.select(); dismiss() } label: { Text("Pas encore").font(.headline).frame(maxWidth: .infinity).frame(height: 56).contentShape(Rectangle()) }
                .buttonStyle(.plain).foregroundStyle(.secondary)
        }
    }
    private func side(_ t: String, _ id: String, icon: String = "", _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            HStack(spacing: 6) {
                if !icon.isEmpty { Image(systemName: icon).font(.subheadline.weight(.bold)).foregroundStyle(V3WaterC.text) }
                Text(t).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
            }.padding(.horizontal, 10).frame(maxWidth: .infinity).frame(height: 56).contentShape(Capsule())
        }.buttonStyle(.plain).v3Glass(Capsule(), interactive: true).v3GlassID(id, glass)
    }

    private func sip(_ n: Int) {
        fuel.drink(n)
        withAnimation(V3Motion.pass) { drank = true }
    }
    private func answer(_ a: String) {
        if let t = ask.take { fuel.mark(t.k, a) }
        dismiss()
    }
    /// Le verre se referme en coche, puis on propose de l'eau si la personne la suit. Sinon la fenêtre part toute seule.
    private func confirm() {
        guard step == .take, let t = ask.take else { return }
        fuel.mark(t.k, "take")
        withAnimation(V3Motion.land) { step = .done }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard step == .done else { return }
            if let w = water, w.on, w.n < w.goal { withAnimation(V3Motion.pass) { step = .water } } else { dismiss() }
        }
    }
}

/// Avant iOS 26, le fond de l'app. Depuis, celui du système : du verre.
struct V3SheetGlass: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) { content } else { content.presentationBackground { V3Background() } }
    }
}

/// Ce qui se mange : l'aliment dans un anneau, qui se referme quand c'est pris.
struct FuelPlate: View {
    let e: String
    let done: Bool
    @State private var float = false
    var body: some View {
        ZStack {
            Circle().fill(V3C.ink.opacity(0.06))
            Circle().stroke(V3C.ink.opacity(0.12), lineWidth: 9)
            Circle().trim(from: 0, to: done ? 1 : 0).stroke(V3C.green, style: StrokeStyle(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90))
                .animation(V3Motion.calm ? V3Motion.touch : .smooth(duration: 0.7), value: done)
            Text(e).font(.system(size: 92))
                .scaleEffect(done ? 0.82 : 1).rotationEffect(.degrees(done ? 0 : float ? 4 : -4)).offset(y: float && !done ? -5 : 3)
                .animation(V3Motion.land, value: done)
        }
        .frame(width: 208, height: 208)
        // Trois balancements pour attirer l'œil, puis il se pose.
        .onAppear { if !V3Motion.calm { withAnimation(.easeInOut(duration: 0.9).repeatCount(5, autoreverses: true)) { float = true } } }
        .accessibilityHidden(true)
    }
}

// MARK: - Sur l'accueil

struct V3FuelSection: View {
    let stamp: String
    let push: (V3Route) -> Void
    @ObservedObject private var fuel = Fuel.shared
    @ObservedObject private var nut = Nut.shared
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var hints = V3Hints.shared
    var body: some View {
        content
            .task(id: "\(stamp)-\(nut.rev)-\(pro.unlocked)") { await fuel.load() }
    }
    @ViewBuilder private var content: some View {
        if pro.unlocked, let d = fuel.day, !d.takes.isEmpty || d.water.on {
            VStack(alignment: .leading, spacing: 10) {
                V3Section(d.takes.isEmpty ? "Ton eau" : "À prendre", more: "Régler") { push(.fuel) }
                if !d.takes.isEmpty {
                    V3Group {
                        ForEach(Array(d.takes.enumerated()), id: \.element.id) { i, t in
                            if i > 0 { V3Divider(inset: 72) }
                            FuelRow(t: t) { fuel.mark(t.k, t.st == 1 ? "undo" : "take") }
                        }
                        if !d.water.on, !hints.seen("eau") { V3Divider(inset: 72); offer(d) }
                    }
                }
                if d.water.on { FuelWaterCard(w: d.water) }
            }.v3Arrive()
        }
    }
    /// Proposé une fois : l'eau reste éteinte tant que la personne ne l'a pas voulu.
    private func offer(_ d: FuelDay) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "drop.fill").font(.title3).foregroundStyle(V3WaterC.text).frame(width: 44)
            Text("Suivre aussi ton eau ?").font(.callout)
            Spacer(minLength: 4)
            Button { hints.done("eau"); var s = d.set; s.water = true; fuel.change(s); FuelWaterCard.quiet() } label: { Text("Oui").font(.subheadline.weight(.bold)).frame(width: 52, height: 44).contentShape(Rectangle()) }
                .buttonStyle(.plain).foregroundStyle(V3C.accentSoft)
            Button { Haptic.select(); hints.done("eau") } label: { Image(systemName: "xmark").font(.footnote.weight(.bold)).frame(width: 36, height: 44).contentShape(Rectangle()) }
                .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Non merci")
        }.foregroundStyle(V3C.ink).padding(.leading, 14).padding(.trailing, 8).frame(minHeight: 56)
    }
}

/// Une prise : toucher le rond la confirme, le retoucher annule.
struct FuelRow: View {
    let t: FuelTake
    let tap: () -> Void
    private var on: Bool { t.st == 1 }
    private var hour: String {
        let s = NutC.date(t.until > 0 ? t.until : t.at, "H 'h' mm")
        return s.hasSuffix(" 00") ? String(s.dropLast(3)) : s
    }
    private var line: String {
        if on { return "C'est pris" }
        if t.st == 2 { return "Passée pour aujourd'hui" }
        if t.k == "post" { return "Après ta séance, \(Fmt.num(t.p, 0)) g de protéines" }
        return t.k == "pre" ? "Vers \(hour), avant ta séance" : "Vers \(hour), \(Fmt.num(t.p, 0)) g de protéines"
    }
    var body: some View {
        HStack(spacing: 14) {
            NEmoji(e: t.e, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.n).font(.headline).lineLimit(2)
                Text(line).font(.subheadline).foregroundStyle(on ? AnyShapeStyle(V3C.green) : AnyShapeStyle(.secondary)).contentTransition(.opacity)
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button(action: tap) {
                ZStack {
                    Circle().strokeBorder(V3C.ink.opacity(0.28), lineWidth: 2).opacity(on ? 0 : 1)
                    Circle().fill(V3C.green).scaleEffect(on ? 1 : 0.2).opacity(on ? 1 : 0)
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white).scaleEffect(on ? 1 : 0.3).opacity(on ? 1 : 0)
                }
                .frame(width: 32, height: 32).frame(width: 48, height: 48).contentShape(Rectangle())
                .animation(V3Motion.land, value: on)
            }
            .buttonStyle(V3PressStyle())
            .accessibilityLabel(on ? "\(t.n), prise. Toucher pour annuler" : "Marquer \(t.n) comme pris")
        }
        .foregroundStyle(V3C.ink).padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 10)
    }
}

/// La gourde de la journée : elle se remplit à chaque verre.
struct FuelWaterCard: View {
    let w: FuelWater
    @ObservedObject private var fuel = Fuel.shared
    /// L'ancien rappel de 15 h ferait doublon : on l'éteint quand le suivi de l'eau s'allume.
    static func quiet() {
        UserDefaults.standard.set(false, forKey: "waterRemind")
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["water"])
    }
    var body: some View {
        HStack(spacing: 20) {
            V3Bottle(level: w.part, width: 60, sips: fuel.sips).padding(.leading, 4)
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(Fuel.liters(w.n)).v3Rounded(36, .bold).contentTransition(.numericText(value: Double(w.n)))
                        Text("L").font(.title3.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    Text(w.part >= 1 ? "Objectif atteint" : "sur \(Fuel.liters(w.goal)) L" + (w.extra > 0 ? ", séance comprise" : ""))
                        .font(.subheadline).foregroundStyle(w.part >= 1 ? AnyShapeStyle(V3WaterC.text) : AnyShapeStyle(.secondary)).contentTransition(.opacity)
                }.lineLimit(1).minimumScaleFactor(0.7).accessibilityElement(children: .combine)
                HStack(spacing: 8) {
                    pick("25 cl", 1)
                    pick("50 cl", 2)
                    Button { fuel.drink(-1) } label: { Image(systemName: "minus").font(.subheadline.weight(.bold)).frame(width: 44, height: 44).background(V3C.fill, in: Circle()) }
                        .buttonStyle(V3PressStyle()).disabled(w.n == 0).opacity(w.n == 0 ? 0.4 : 1).accessibilityLabel("Retirer un verre")
                }
            }
        }
        .foregroundStyle(V3C.ink).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    private func pick(_ t: String, _ n: Int) -> some View {
        Button { fuel.drink(n) } label: {
            Text(t).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 44).background(V3WaterC.bottom.opacity(V3C.light ? 0.16 : 0.32), in: Capsule())
        }.buttonStyle(V3PressStyle()).accessibilityLabel("J'ai bu \(t)")
    }
}

// MARK: - Les réglages

/// La ligne qui mène aux réglages, depuis la page Nutrition et les Réglages.
struct V3FuelLink: View {
    var body: some View {
        NavigationLink(value: V3Route.fuel) {
            HStack(spacing: 14) {
                Image(systemName: "drop.fill").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) { Text("Rappels nutrition").font(.callout); V3ProStar(size: 13) }
                    Text("Collations, protéines et eau").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }.foregroundStyle(V3C.ink).padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle())
    }
}

struct V3FuelPage: View {
    @ObservedObject private var fuel = Fuel.shared
    @State private var denied = false
    private let kinds = ["whey", "skyr", "sans"]
    var body: some View {
        V3Page(title: "Rappels nutrition") {
            if let d = fuel.day { settings(d) }
            else { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
        }
        .task {
            await fuel.load()
            denied = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
        }
    }
    @ViewBuilder private func settings(_ d: FuelDay) -> some View {
        if denied {
            Button { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) } } label: {
                HStack(spacing: 12) {
                    Image(systemName: "bell.slash.fill").foregroundStyle(V3C.accentSoft)
                    Text("Les notifications sont coupées pour l'app. Touche ici pour les autoriser.").font(.subheadline).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }.foregroundStyle(V3C.ink).padding(16).v3Card()
            }.buttonStyle(V3PressStyle())
        }
        V3Header("Collations et protéines")
        V3Group {
            row("bolt.fill", "Avant la séance", "1 h 30 avant l'heure prévue", d, \.pre); V3Divider(inset: 58)
            row("dumbbell.fill", "Après la séance", "10 min après l'avoir terminée", d, \.post); V3Divider(inset: 58)
            row("moon.fill", "Jours de repos", "Une collation à 16 h", d, \.rest)
        }
        V3Header("Mes protéines")
        V3Segment(options: ["Whey", "Skyr", "Sans lait"], selected: Binding(
            get: { kinds.firstIndex(of: d.set.prot) ?? 0 },
            set: { i in var s = d.set; s.prot = kinds[i]; fuel.change(s) }))
        note(d.lait ? "Tu as indiqué ne pas manger de lait : l'app te propose autre chose que la whey et le skyr." : "Le moment exact compte peu : ce qui fait la différence, c'est ton total de protéines sur la journée.")
        V3Header("Eau")
        V3Group {
            row("drop.fill", "Me rappeler de boire", "De 10 h à 20 h, jamais la nuit", d, \.water)
            if d.water.on { V3Divider(inset: 58); goal(d) }
        }
        note("Les rappels s'arrêtent dès que l'objectif est atteint, et 50 cl s'ajoutent les jours de séance. C'est un repère pour un adulte en bonne santé : si un médecin t'a donné une limite, garde la sienne.")
    }
    private func note(_ t: String) -> some View {
        Text(t).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16)
    }
    private func row(_ icon: String, _ t: String, _ s: String, _ d: FuelDay, _ k: WritableKeyPath<FuelSet, Bool>) -> some View {
        Toggle(isOn: Binding(get: { d.set[keyPath: k] }, set: { v in
            var n = d.set; n[keyPath: k] = v
            if k == \.water, v { FuelWaterCard.quiet() }
            fuel.change(n)
        })) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                VStack(alignment: .leading, spacing: 1) { Text(t).font(.callout); Text(s).font(.caption).foregroundStyle(.secondary) }
            }
        }.tint(V3C.accent).padding(.horizontal, 16).frame(minHeight: 58)
    }
    private func goal(_ d: FuelDay) -> some View {
        let now = d.set.goal > 0 ? d.set.goal : d.water.auto
        return HStack(spacing: 14) {
            Image(systemName: "target").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text("Objectif : \(Fuel.liters(now)) L").font(.callout).monospacedDigit().contentTransition(.numericText(value: Double(now)))
                Text(d.set.goal == 0 ? "Repère européen, boissons seules" : "Ton choix. Repère : \(Fuel.liters(d.water.auto)) L").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Stepper("Objectif d'eau", value: Binding(get: { now }, set: { v in
                Haptic.select()
                var s = d.set; s.goal = v == d.water.auto ? 0 : v; fuel.change(s)
            }), in: 4...16).labelsHidden()
        }.foregroundStyle(V3C.ink).padding(.horizontal, 16).frame(minHeight: 62)
    }
}
