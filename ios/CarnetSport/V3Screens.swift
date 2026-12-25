import SwiftUI
import Charts
import CoreMotion
import CoreImage.CIFilterBuiltins

/// Écrans natifs V3. Tout ce qui n'est pas encore natif s'ouvre dans la vue web (style Verre),
/// avec un bouton « Retour » pour revenir : aucune fonction n'est perdue.
struct V3Layer: View {
    @ObservedObject var ui = PhoneUI.shared
    @ObservedObject var store = V3Store.shared
    @ObservedObject private var tour = V3Tour.shared
    @State private var tab = "home"
    @State private var web = false
    @State private var classicWorkout = false
    @State private var paths: [String: [V3Route]] = [:]
    @State private var progressSeg = 0
    @State private var perfCat = 0
    @State private var programSeg = 0
    @AppStorage("v3Accent") private var accentKey = "orange"
    @AppStorage("v3Light") private var lightMode = false
    @ObservedObject private var coachUI = CoachUI.shared
    @ObservedObject private var pro = Premium.shared
    /// Première fois avec Premium : on présente ce qui vient de s'ouvrir, jamais par-dessus autre chose.
    func offerIntro(_ wait: Double = 1.6) {
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            guard pro.unlocked, let d = store.data, !d.user.handle.isEmpty, !V3Hints.shared.seen("premium"), !showWorkout, !webOnly, tour.index == nil, launch == 0, coachUI.ended == nil, !coachUI.intro else { return }
            // Compte tout neuf : la visite guidée démarre 3 secondes après l'arrivée, elle passe d'abord.
            guard Date().timeIntervalSince(shownAt) > 3.6 else { offerIntro(2); return }
            // Une autre fenêtre est ouverte : on réessaiera à la prochaine occasion.
            let root = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.keyWindow?.rootViewController
            guard root?.presentedViewController == nil else { if wait < 6 { offerIntro(wait + 1.5) }; return }
            coachUI.intro = true
        }
    }
    @State private var launch = 0          // 0 rien, 1 le cercle grandit, 2 plein écran, 3 il s'efface
    @State private var launchName = ""
    @State private var launchSub = ""
    /// Séance tirée vers le bas pour la réduire.
    @State private var pull: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shownAt = Date()
    /// Bienvenue, une seule fois après la création du profil : le cercle orange, le logo et le prénom.
    func runLaunch(_ name: String, sub: String, hold: Double) {
        launchName = name; launchSub = sub
        Haptic.hit(.heavy)
        launch = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            launch = 2
            Haptic.hit(.light)
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
                withAnimation(V3Motion.pass) { launch = 3 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { launch = 0 }
            }
        }
    }
    /// L'écran est libre pour la fenêtre des collations et de l'eau : sur l'accueil, ou partout si la personne vient de toucher la notification.
    func fuelFree(_ asked: Bool) -> Bool {
        guard let d = store.data, !showWorkout, !webOnly, tour.index == nil, launch == 0, coachUI.ended == nil, !coachUI.intro else { return false }
        if asked { return true }
        // La présentation de Premium passe d'abord.
        if !d.user.handle.isEmpty, !V3Hints.shared.seen("premium") { return false }
        return tab == "home" && (paths["home"] ?? []).isEmpty && !ui.session.active && Date().timeIntervalSince(shownAt) > 1
    }
    func goCal() { programSeg = 1; paths["program"] = []; tab = "program"; ui.command("view", "program") }
    func goPerf(_ c: Int) { perfCat = c; progressSeg = 1; tab = "progress"; ui.command("view", "progress") }
    func path(_ t: String) -> Binding<[V3Route]> { Binding(get: { paths[t] ?? [] }, set: { paths[t] = $0 }) }
    func push(_ r: V3Route) { paths[tab, default: []].append(r) }

    private var view: String { ui.dashboard?.view ?? "" }
    private var showWorkout: Bool { store.data?.workout != nil && view == "workout" && !classicWorkout }
    private var webOnly: Bool { view == "auth" || view == "classic" }

    func open(_ target: String) {
        withAnimation(.easeInOut(duration: 0.2)) { web = true }
        ui.command("open", target)
    }
    func back() {
        withAnimation(.easeInOut(duration: 0.2)) { web = false; classicWorkout = false }
        ui.command("view", tab)
    }

    var body: some View {
        ZStack {
            if web || webOnly || (view == "workout" && classicWorkout) {
                Color.clear.allowsHitTesting(false)
            } else if let d = store.data {
                // Les onglets restent dessous : la séance sort de sa carte et y retourne.
                tabs(d).transition(.opacity).allowsHitTesting(!showWorkout).accessibilityHidden(showWorkout)
            }
            if showWorkout, let w = store.data?.workout {
                V3Workout(w: w, full: { withAnimation(V3Motion.pass) { classicWorkout = true } }, pull: $pull)
                    .offset(y: pull)
                    .transition(.v3Expand(onCard: tab == "home" && (paths["home"] ?? []).isEmpty))
                    .zIndex(1)
            }
        }
        .overlay(alignment: .bottom) {
            if web && !webOnly && view != "workout" {
                Button { back() } label: {
                    Label("Retour", systemImage: "chevron.left")
                        .font(.system(size: 16, weight: .semibold)).padding(.horizontal, 20).frame(height: 46)
                }
                .buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true)
                .padding(.bottom, 8)
            }
        }
        .overlay(alignment: .top) {
            if view == "workout" && classicWorkout && store.data?.workout != nil {
                Button { withAnimation { classicWorkout = false; web = false } } label: {
                    Label("Mode salle natif", systemImage: "sparkles")
                        .font(.system(size: 13, weight: .semibold)).padding(.horizontal, 14).frame(height: 32)
                }
                .buttonStyle(.plain).foregroundStyle(.white).v3Glass(Capsule(), tint: V3C.accent.opacity(0.4), interactive: true)
                .padding(.top, 2)
            }
        }
        .id(accentKey + (lightMode ? "-clair" : "-sombre"))
        .overlay {
            if launch != 0 { V3LaunchOverlay(phase: launch, name: launchName, sub: launchSub).allowsHitTesting(launch != 3) }
        }
        .overlay { if tour.index != nil && !showWorkout { V3TourOverlay() } }
        .modifier(CoachHost(workout: showWorkout, offer: { offerIntro($0) }))
        .modifier(FuelHost(free: { fuelFree($0) }))
        .onChange(of: tour.index) { _, i in
            guard let i else { return }
            let t = V3Tour.steps[i].tab
            if tab != t || !(paths[t] ?? []).isEmpty { paths[t] = []; tab = t; ui.command("view", t) }
        }
        .onAppear {
            shownAt = Date()
            Premium.shared.start()
            // Première arrivée dans l'app, juste après la création du profil.
            if UserDefaults.standard.bool(forKey: "welcomePending") {
                UserDefaults.standard.set(false, forKey: "welcomePending")
                let n = store.data?.user.name ?? ""
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { runLaunch(n.isEmpty || n == "Moi" ? "Bienvenue !" : "Bienvenue, \(n) !", sub: "Ton profil est prêt", hold: 1.3) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { if !showWorkout { V3Tour.shared.start() } }
            }
        }
        .onChange(of: reduce, initial: true) { _, v in V3Motion.calm = v }
        .onChange(of: showWorkout) { _, now in if now { pull = 0 } }
        .animation(V3Motion.pass, value: showWorkout)
        .preferredColorScheme(V3C.scheme)
        .tint(V3C.accent)
        // Le texte grandit avec les Réglages de l'iPhone, jusqu'au point où les pages restent lisibles.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    @ViewBuilder func tabs(_ d: V3) -> some View {
        TabView(selection: Binding(get: { tab }, set: { t in tab = t; ui.command("view", t); Haptic.select() })) {
            V3Nav(path: path("home"), open: open) { V3Home(d: d, open: open, goTab: { tab = $0 }, push: push, goPerf: goPerf, goCal: goCal) }
                .tabItem { Label("Accueil", systemImage: "house.fill") }.tag("home")
            V3Nav(path: path("program"), open: open, bar: true) { V3Program(d: d, open: open, push: push, seg: $programSeg, goPerf: goPerf) }
                .tabItem { Label("Séances", systemImage: "dumbbell.fill") }.tag("program")
            V3Nav(path: path("progress"), open: open) { V3ProgressTab(d: d, open: open, push: push, seg: $progressSeg, cat: $perfCat) }
                .tabItem { Label("Progrès", systemImage: "chart.bar.fill") }.tag("progress")
            V3Nav(path: path("tools"), open: open, bar: true) { V3Tools(open: open, push: push) }
                .tabItem { Label("Outils", systemImage: "square.grid.2x2.fill") }.tag("tools")
            V3Nav(path: path("me"), open: open) { V3Me(d: d, open: open, push: push) }
                .tabItem { Label("Moi", systemImage: "person.fill") }.tag("me")
        }
        .v3Tabs(session: ui.session.active && view != "workout", old: sessionBar) { ui.command("view", "workout") }
    }

    /// Avant iOS 26.1 : la séance en cours, posée au-dessus des onglets.
    var sessionBar: some View {
        Button { ui.command("view", "workout") } label: {
            HStack(spacing: 10) {
                Image(systemName: "figure.strengthtraining.traditional").foregroundStyle(V3C.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(ui.session.session ?? "Séance en cours").font(.subheadline.weight(.semibold))
                    Text(ui.session.detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("Reprendre").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accent)
            }.padding(.horizontal, 16).frame(height: 54)
        }.buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
        .padding(.horizontal, 16).padding(.bottom, 92)
    }
}

/// Pile de navigation d'un onglet (pages natives poussées, retour par glissement).
struct V3Nav<Root: View>: View {
    @Binding var path: [V3Route]
    let open: (String) -> Void
    /// Les pages à scène dessinent leur titre ; les autres gardent la barre d'Apple, dont le grand titre se réduit au défilement.
    var bar = false
    @ViewBuilder let root: Root
    @Namespace private var zoom
    var body: some View {
        NavigationStack(path: $path) {
            root.toolbar(bar ? .visible : .hidden, for: .navigationBar)
                .navigationDestination(for: V3Route.self) { r in V3RouteView(route: r, open: open).v3ZoomTo(r, zoom, on: bar && path.first == r) }
        }.environment(\.v3Zoom, zoom)
    }
}

// MARK: - Lignes

struct V3Row<Leading: View>: View {
    let leading: Leading
    let title: String
    var subtitle: String = ""
    var trailing: String = ""
    var chevron = true
    /// Fait partie de Premium : une petite étoile dorée suit le titre.
    var pro = false
    var body: some View {
        HStack(spacing: 12) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title).font(.body.weight(.semibold)).foregroundStyle(V3C.ink).multilineTextAlignment(.leading)
                    if pro { V3ProStar() }
                }
                if !subtitle.isEmpty { Text(subtitle).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading).lineLimit(2) }
            }.padding(.vertical, 8)
            Spacer(minLength: 6)
            if !trailing.isEmpty { Text(trailing).font(.subheadline).foregroundStyle(.secondary) }
            if chevron { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
        }.padding(.horizontal, 16).frame(minHeight: 60).contentShape(Rectangle())
    }
}

struct V3Group<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) { content }.v3Card()
    }
}
struct V3Divider: View { var inset: CGFloat = 16; var body: some View { Rectangle().fill(V3C.line).frame(height: 0.5).padding(.leading, inset) } }

/// Le cercle orange du lancement de séance, aux couleurs de l'écran d'ouverture.
struct V3LaunchOverlay: View {
    let phase: Int
    let name: String
    let sub: String
    @State private var grow = false
    var body: some View {
        GeometryReader { g in
            let d = hypot(g.size.width, g.size.height) * 1.05
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: V3C.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: d, height: d)
                    .scaleEffect(grow ? 1 : 0.01)
                VStack(spacing: 18) {
                    Image("LaunchLogo").resizable().scaledToFit().frame(width: 110, height: 110)
                        .scaleEffect(phase >= 2 ? 1 : 0.6)
                    Text(name).font(.title.weight(.heavy)).foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal, 30)
                    Text(sub).font(.headline).foregroundStyle(.white.opacity(0.85))
                }
                .opacity(phase == 2 ? 1 : 0)
                .animation(V3Motion.land, value: phase)
            }
            .frame(width: g.size.width, height: g.size.height)
            .scaleEffect(phase == 3 ? 1.25 : 1)
            .opacity(phase == 3 ? 0 : 1)
        }
        .ignoresSafeArea()
        .transition(.identity)
        .onAppear { withAnimation(.easeIn(duration: 0.42)) { grow = true } }
    }
}

// MARK: - Séances

struct V3Segment: View {
    let options: [String]
    @Binding var selected: Int
    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                // Le sélecteur d'Apple : la bulle devient du verre et glisse sous le doigt.
                Picker("", selection: Binding(get: { selected }, set: { v in Haptic.select(); withAnimation(V3Motion.pass) { selected = v } })) {
                    ForEach(options.indices, id: \.self) { i in Text(options[i]).tag(i) }
                }.pickerStyle(.segmented).controlSize(.large).labelsHidden()
            } else { classic }
        }
    }
    private var classic: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                Button { Haptic.select(); withAnimation(V3Motion.touch) { selected = i } } label: {
                    Text(o).font(.subheadline.weight(.semibold)).foregroundStyle(i == selected ? .white : .secondary)
                        .frame(maxWidth: .infinity).frame(height: 34)
                        .background { if i == selected { Capsule().fill(V3C.ink.opacity(0.16)) } }
                }.buttonStyle(.plain)
            }
        }.padding(3).v3Glass(Capsule())
    }
}

struct V3Program: View {
    let d: V3
    let open: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    @Binding var seg: Int
    var goPerf: (Int) -> Void = { _ in }
    @ObservedObject var ui = PhoneUI.shared
    @ObservedObject var store = V3Store.shared
    @State private var naming = false
    @State private var newName = ""
    @State private var waitTpl = false
    @State private var planning: IDBox?
    var body: some View {
        Group {
            if seg == 2 { V3ExerciseLibrary(d: d, open: open) { tabs }.transition(.opacity) }
            else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        tabs
                        if seg == 1 { V3CalendarBody(d: d, open: open, goPerf: goPerf, push: push).transition(.opacity) }
                        else { models.transition(.opacity) }
                    }.padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 140)
                }
                .scrollIndicators(.hidden)
                .background(V3Background())
            }
        }
        // La page Exercices laisse la place au mannequin : le titre y reste petit.
        .navigationTitle("Séances").navigationBarTitleDisplayMode(seg == 2 ? .inline : .large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { newName = ""; naming = true } label: { Label("Nouvelle séance", systemImage: "plus") }
                    Button { push(.generator) } label: { Label("Programme sur mesure", systemImage: "sparkles") }
                    Divider()
                    Button { push(.salle) } label: { Label("Ma salle et mon matériel", systemImage: "mappin.and.ellipse") }
                } label: { Label("Ajouter", systemImage: "plus") }
            }
        }
        .sheet(item: $planning) { V3PlanNew(sid: $0.id) }
        .alert("Nouvelle séance", isPresented: $naming) {
            TextField("ex. Bras et épaules", text: $newName)
            Button("Annuler", role: .cancel) {}
            Button("Créer") { waitTpl = true; store.newTpl = nil; ui.command("tplnew", newName) }
        } message: { Text("Donne-lui un nom, puis ajoute tes exercices.") }
        .onChange(of: store.newTpl) { _, id in
            guard waitTpl, let id else { return }
            // attend que le modèle arrive dans les données avant d'ouvrir l'éditeur
            func go(_ n: Int) { if store.data?.templates.contains(where: { $0.id == id }) == true || n > 10 { waitTpl = false; push(.modelEdit(id)) } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { go(n + 1) } } }
            go(0)
        }
    }

    private var tabs: some View { V3Segment(options: ["Mes séances", "Calendrier", "Exercices"], selected: $seg) }
    @ViewBuilder var models: some View {
        ForEach(d.templates) { t in card(t).v3ZoomFrom(.model(t.id)).v3Arrive() }
        if d.templates.isEmpty {
            ContentUnavailableView("Aucune séance", systemImage: "dumbbell", description: Text("Crée la tienne, ou laisse l'app te construire un programme.")).padding(.vertical, 10)
        }
        V3Group {
            Button { newName = ""; naming = true } label: { V3Row(leading: tool("plus"), title: "Nouvelle séance", chevron: false) }.buttonStyle(V3PressStyle())
            V3Divider(inset: 62)
            Button { push(.generator) } label: { V3Row(leading: tool("sparkles"), title: "Programme sur mesure", subtitle: "Selon ton objectif, ton niveau et ta salle") }.buttonStyle(V3PressStyle())
            V3Divider(inset: 62)
            Button { push(.salle) } label: { V3Row(leading: tool("mappin.and.ellipse"), title: "Ma salle et mon matériel") }.buttonStyle(V3PressStyle())
        }
    }
    private func tool(_ s: String) -> some View { Image(systemName: s).font(.title3.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(width: 34) }

    private func start(_ id: String) { Haptic.hit(.medium); ui.command("start", id) }

    /// « Faite il y a 3 jours » : de quoi choisir la séance suivante d'un coup d'œil.
    private func lastDone(_ t: V3.Template) -> String {
        guard let ms = t.last, ms > 0 else { return "Pas encore faite" }
        let cal = Calendar.current, day = cal.startOfDay(for: Date(timeIntervalSince1970: ms / 1000))
        let n = cal.dateComponents([.day], from: day, to: cal.startOfDay(for: Date())).day ?? 0
        return n <= 0 ? "Faite aujourd'hui" : n == 1 ? "Faite hier" : "Faite il y a \(n) jours"
    }
    private func figure(_ v: Int, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(v)").font(.title2.weight(.bold)).monospacedDigit()
            Text(unit).font(.caption).foregroundStyle(.secondary)
        }.lineLimit(1).minimumScaleFactor(0.7).accessibilityElement(children: .combine)
    }

    /// Une séance : ses muscles, ses deux chiffres, la dernière fois et le bouton pour la lancer.
    private func card(_ t: V3.Template) -> some View {
        let next = d.home.planned?.id == t.id ? "Aujourd'hui" : d.home.upcoming.first { $0.sid == t.id }?.day
        return Button { Haptic.select(); push(.model(t.id)) } label: {
            HStack(spacing: 16) {
                BodyPair(muscles: t.muscles, height: 104).frame(width: 108)
                VStack(alignment: .leading, spacing: 4) {
                    if let next, !next.isEmpty { Text(symbol: "calendar", next.prefix(1).uppercased() + next.dropFirst()).font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft) }
                    Text(t.name).font(.title3.weight(.bold)).lineLimit(2).multilineTextAlignment(.leading)
                    Text(t.muscles.prefix(3).joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    HStack(alignment: .top, spacing: 20) {
                        figure(t.count, t.count > 1 ? "exercices" : "exercice")
                        figure(t.minutes, "minutes")
                    }.padding(.top, 4)
                    Text(lastDone(t)).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8).padding(.trailing, 52)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(V3C.ink).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card().contentShape(Rectangle())
        }
        .buttonStyle(V3PressStyle())
        .overlay(alignment: .bottomTrailing) {
            Button { start(t.id) } label: {
                Image(systemName: "play.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white).frame(width: 48, height: 48).background(V3C.accentGradient, in: Circle())
            }.buttonStyle(V3PressStyle()).padding(12).accessibilityLabel("Commencer \(t.name)")
        }
        .contextMenu {
            Button { start(t.id) } label: { Label("Commencer maintenant", systemImage: "play.fill") }
            Button { planning = IDBox(id: t.id) } label: { Label("Planifier", systemImage: "calendar.badge.plus") }
            Button { push(.modelEdit(t.id)) } label: { Label("Modifier", systemImage: "slider.horizontal.3") }
        }
    }
}

// MARK: - Outils

struct V3Tools: View {
    let open: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    @ObservedObject private var pro = Premium.shared
    @State private var buy = false
    @ScaledMetric(relativeTo: .body) private var tile: CGFloat = 150
    struct Tool: Identifiable { let icon, name, text: String; let route: V3Route; var id: String { name } }
    /// Premium : le Coach et la partie avancée de l'alimentation. Le journal, le scanner, les recettes, l'objectif et les goûts restent gratuits.
    /// Ajouter un outil ici suffit : il prend l'étoile et se verrouille.
    static let premium: Set<V3Route> = [.coach, .nutReview]
    private func locked(_ t: Tool) -> Bool { Self.premium.contains(t.route) && !pro.unlocked }
    private let groups: [(String, [Tool])] = [
        ("Alimentation", [Tool(icon: "🍎", name: "Nutrition", text: "Ta journée, tes repas et l'eau", route: .nutrition),
                          Tool(icon: "📷", name: "Scanner", text: "Un code-barres, deux notes", route: .scanner),
                          Tool(icon: "🍳", name: "Recettes", text: AppMode.solo ? "Plus de 200 idées, et tes plats" : "Plus de 200 idées, et celles des membres", route: .recipes),
                          Tool(icon: "🔥", name: "Calories", text: "Ton objectif et ta dépense", route: .nutGoal),
                          Tool(icon: "📈", name: "Bilan", text: "Ta vraie dépense, en graphiques", route: .nutReview),
                          Tool(icon: "❤️", name: "Mes goûts", text: "Ton régime et ce que tu n'aimes pas", route: .nutPrefs)]),
        ("Entraînement", [Tool(icon: "🫀", name: "Récupération", text: "Tes muscles, prêts ou pas", route: .recovery),
                          Tool(icon: "🏋️", name: "Charge max", text: "Ton maximum et tes charges", route: .chargeMax),
                          Tool(icon: "⏱️", name: "Chronos", text: "Intervalles, Tabata, EMOM", route: .chronos),
                          Tool(icon: "🏃", name: "Allures", text: "Vitesse, distance et temps", route: .pace)]),
    ]
    private let coach = Tool(icon: "💬", name: "Coach", text: "Ton suivi, tes analyses et tes bilans", route: .coach)
    private func go(_ t: Tool) { Haptic.select(); if locked(t) { buy = true } else { push(t.route) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Button { go(coach) } label: { wide(coach) }.buttonStyle(V3PressStyle()).v3ZoomFrom(coach.route)
                ForEach(groups, id: \.0) { g in
                    V3Section(g.0)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: tile), spacing: 12)], spacing: 12) {
                        ForEach(g.1) { t in Button { go(t) } label: { cell(t) }.buttonStyle(V3PressStyle()).v3ZoomFrom(t.route).v3Arrive() }
                    }
                }
            }.padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 140)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
        .navigationTitle("Outils").navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $buy) { V3Paywall() }
    }
    private func name(_ t: Tool) -> some View {
        HStack(spacing: 6) { Text(t.name).font(.headline).foregroundStyle(V3C.ink); if Self.premium.contains(t.route) { V3ProStar() } }
    }
    private func wash(_ t: Tool) -> LinearGradient {
        LinearGradient(colors: [(V3Sym.of(t.icon)?.color ?? V3C.accent).opacity(0.2), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    private func cell(_ t: Tool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            V3Badge(t.icon, size: 46)
            Spacer(minLength: 10)
            name(t)
            Text(t.text).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading).lineLimit(3)
        }
        .padding(16).frame(maxWidth: .infinity, minHeight: 148, alignment: .leading)
        .background(wash(t), in: RoundedRectangle(cornerRadius: 26, style: .continuous)).v3Card()
        .accessibilityElement(children: .combine)
    }
    private func wide(_ t: Tool) -> some View {
        HStack(spacing: 16) {
            V3Badge(t.icon, size: 56)
            VStack(alignment: .leading, spacing: 2) { name(t); Text(t.text).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(wash(t), in: RoundedRectangle(cornerRadius: 26, style: .continuous)).v3Card()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Moi (carte athlète 3D)

final class TiltMotion: ObservableObject {
    @Published var roll: Double = 0
    @Published var pitch: Double = 0
    private let m = CMMotionManager()
    private var ref: CMAttitude?
    /// La position du téléphone à l'ouverture de la page sert de « carte bien droite ».
    func start() {
        guard m.isDeviceMotionAvailable, !m.isDeviceMotionActive else { return }
        ref = nil
        m.deviceMotionUpdateInterval = 1 / 60
        m.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in
            guard let self, let a = d?.attitude.copy() as? CMAttitude else { return }
            if self.ref == nil { self.ref = a.copy() as? CMAttitude }
            if let r = self.ref { a.multiply(byInverseOf: r) }
            // lissage léger pour un mouvement doux
            self.roll = self.roll * 0.8 + max(-0.45, min(0.45, a.roll)) * 0.2
            self.pitch = self.pitch * 0.8 + max(-0.45, min(0.45, a.pitch)) * 0.2
        }
    }
    func stop() { m.stopDeviceMotionUpdates() }
}

struct V3AthleteCard: View {
    let d: V3
    @StateObject private var motion = TiltMotion()
    @State private var flipped = false
    @State private var drag: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduce
    /// Records affichés sur la carte : les 2 meilleurs 1RM et le meilleur record de course (sinon un 3e 1RM).
    private var prs: [(String, String)] {
        var out = d.records.sorted { $0.e1 > $1.e1 }.prefix(3).map { (short($0.n), "\(Fmt.num($0.kg)) kg × \($0.r)") }
        if let run = d.pv.run?.recs.first { out = Array(out.prefix(2)) + [(run.l.replacingOccurrences(of: "Meilleur ", with: "").replacingOccurrences(of: " et plus", with: ""), run.v)] }
        return out
    }
    private func short(_ n: String) -> String { n.components(separatedBy: " (").first ?? n }
    private var sinceText: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "MMM yyyy"
        return f.string(from: Date(timeIntervalSince1970: d.user.since / 1000))
    }
    var body: some View {
        let rx = (reduce ? 0 : motion.pitch * 18) - Double(drag.height) / 6
        let ry = (reduce ? 0 : motion.roll * 22) + Double(drag.width) / 5
        ZStack {
            front.opacity(flipped ? 0 : 1)
            back.opacity(flipped ? 1 : 0).rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .frame(height: 208)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.black.opacity(0.35)).blur(radius: 18).offset(y: 14))
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .rotation3DEffect(.degrees(max(-25, min(25, rx))), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
        .rotation3DEffect(.degrees(max(-30, min(30, ry))), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { drag = $0.translation }
                .onEnded { g in
                    if abs(g.translation.width) < 6 && abs(g.translation.height) < 6 { return }
                    withAnimation(V3Motion.land) { drag = .zero }
                }
        )
        .simultaneousGesture(TapGesture().onEnded {
            Haptic.hit(.soft)
            withAnimation(V3Motion.land) { flipped.toggle() }
        })
        .onAppear { motion.start() }.onDisappear { motion.stop() }
        .accessibilityAddTraits(.isButton).accessibilityHint("Touche pour retourner la carte, fais-la pencher avec le doigt")
    }
    var shine: some View {
        GeometryReader { g in
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .clear, location: 0.38), .init(color: .white.opacity(0.26), location: 0.5),
                                   .init(color: .clear, location: 0.62), .init(color: .clear, location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .frame(width: g.size.width * 3, height: g.size.height * 3)
                .position(x: g.size.width / 2 + CGFloat(motion.roll) * 320 + drag.width, y: g.size.height / 2 + CGFloat(motion.pitch) * 160 + drag.height / 2)
        }.allowsHitTesting(false)
    }
    var front: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: V3C.gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
            HStack {
                Rectangle().fill(.clear).frame(width: 70).background(
                    Canvas { ctx, size in
                        var x: CGFloat = -size.height
                        while x < size.width { var p = Path(); p.move(to: CGPoint(x: x, y: size.height)); p.addLine(to: CGPoint(x: x + size.height, y: 0)); ctx.stroke(p, with: .color(.white.opacity(0.14)), lineWidth: 10); x += 22 }
                    })
                Spacer()
            }
            VStack(alignment: .leading) {
                HStack { Spacer(); Text("BRAIZE").font(.subheadline.weight(.heavy)).tracking(2.2) }
                HStack(spacing: 14) {
                    V3Avatar(name: d.user.name, size: 72, ring: .white)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.user.name).font(.title2.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                        if !d.user.handle.isEmpty { Text("@\(d.user.handle)").font(.footnote).opacity(0.85) }
                        Text(symbol: "flame.fill", "\(d.home.flame) semaine\(d.home.flame > 1 ? "s" : "")")
                            .font(.caption.weight(.bold)).padding(.horizontal, 9).padding(.vertical, 3).background(.black.opacity(0.25), in: Capsule())
                    }
                }
                Spacer()
                HStack(spacing: 6) {
                    ForEach(Array(prs.prefix(3).enumerated()), id: \.offset) { _, p in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(p.0).font(.caption2.weight(.semibold)).opacity(0.85).minimumScaleFactor(0.85).lineLimit(1)
                            Text(p.1).font(.system(.subheadline, design: .rounded, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.7)
                        }.padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading).background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                    }
                    if prs.isEmpty { Text("**\(d.me.sessions)** séances · depuis \(sinceText)").font(.caption); Spacer() }
                }
            }.padding(18).foregroundStyle(.white)
        }
        .overlay(alignment: .bottomTrailing) { Image("LaunchLogo").resizable().scaledToFit().frame(width: 150).opacity(0.16).padding(.trailing, -28).padding(.bottom, -34) }
        .overlay(shine)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
    var back: some View {
        ZStack(alignment: .topLeading) {
            Color(red: 0.965, green: 0.953, blue: 0.933)
            VStack(alignment: .leading, spacing: 10) {
                Text("BRAIZE").font(.subheadline.weight(.heavy)).tracking(2.2).foregroundStyle(V3C.accent)
                HStack(alignment: .top, spacing: 14) {
                    if !AppMode.solo { QRCodeView(text: Social.link(d.user.handle.isEmpty ? d.user.name : d.user.handle)).frame(width: 118, height: 118) }
                    VStack(alignment: .leading, spacing: 2) {
                        if !AppMode.solo { Text("Scanne pour m'ajouter").font(.caption).foregroundStyle(.gray) }
                        Text(d.user.name).font(.title3.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                        Text("\(d.me.sessions) séances · \(Image(systemName: "flame.fill")) \(d.home.flame) · depuis \(sinceText)").font(.footnote).foregroundStyle(.gray)
                        ForEach(Array(prs.enumerated()), id: \.offset) { _, p in
                            Text("\(p.0) : **\(p.1)**").font(.caption).lineLimit(1)
                        }
                    }.foregroundStyle(Color(red: 0.1, green: 0.08, blue: 0.13))
                }
            }.padding(18)
        }
        .overlay(shine)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct QRCodeView: View {
    let text: String
    private var image: CGImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else { return nil }
        return CIContext().createCGImage(out, from: out.extent)
    }
    var body: some View {
        if let cg = image {
            Image(decorative: cg, scale: 1).interpolation(.none).resizable().padding(6).background(.white, in: RoundedRectangle(cornerRadius: 10))
        } else { RoundedRectangle(cornerRadius: 10).fill(.white) }
    }
}

struct V3Me: View {
    let d: V3
    let open: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    @State private var sel: Date?
    var body: some View {
        V3StagePage(title: "Moi") {
            VStack(spacing: 14) {
                V3AthleteCard(d: d)
                Text("Incline ton iPhone, ou touche la carte pour la retourner").font(.footnote).foregroundStyle(V3C.ink.opacity(0.78))
            }.padding(.horizontal, 16).padding(.top, 12).frame(maxWidth: .infinity)
        } panel: {
            HStack(spacing: 10) {
                V3Tile(emoji: "🏋️", value: "\(d.me.sessions)", label: d.me.sessions > 1 ? "séances" : "séance")
                Button { push(.succes) } label: { V3Tile(emoji: "🏆", value: "\(d.me.records)", label: d.me.records > 1 ? "records" : "record") }.buttonStyle(V3PressStyle())
                V3Tile(emoji: "🔥", value: "\(d.home.flame)", label: d.home.flame > 1 ? "semaines de suite" : "semaine de suite")
            }.foregroundStyle(V3C.ink)
            weight.v3Arrive()
            V3Section("Photos de progrès")
            HStack(spacing: 10) {
                photo("Mes photos", "photo.on.rectangle.angled", .photos)
                photo("Comparer", "rectangle.split.2x1", .compare)
            }.v3Arrive()
            V3BodySection(d: d)
            V3CompCard(d: d).v3Arrive()
            V3Group {
                Button { Haptic.select(); push(.succes) } label: { V3Row(leading: V3Badge("🏅"), title: "Succès", subtitle: "Ceux gagnés et ceux à débloquer") }.buttonStyle(V3PressStyle())
                V3Divider(inset: 62)
                Button { Haptic.select(); push(.settings) } label: { V3Row(leading: V3Badge("⚙️"), title: "Réglages", subtitle: "Profil, compte, apparence") }.buttonStyle(V3PressStyle())
            }.v3Arrive()
        } trailing: {
            V3RoundButton(symbol: "gearshape", tint: V3C.ink) { Haptic.select(); push(.settings) }.accessibilityLabel("Réglages")
        }
    }
    private func photo(_ t: String, _ icon: String, _ to: V3Route) -> some View {
        Button { Haptic.select(); push(to) } label: {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: icon).font(.title2.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                Text(t).font(.headline).foregroundStyle(V3C.ink)
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
        }.buttonStyle(V3PressStyle())
    }

    private func day(_ w: V3.Weight) -> Date { Date(timeIntervalSince1970: w.t / 1000) }
    /// La pesée sous le doigt, sinon la dernière.
    private var picked: V3.Weight? {
        guard let s = sel else { return nil }
        return d.me.weights.min { abs(day($0).timeIntervalSince(s)) < abs(day($1).timeIntervalSince(s)) }
    }
    var weight: some View {
        let p = picked
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Poids").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                if d.me.weight > 0 {
                    Text(Fmt.num(p?.kg ?? d.me.weight) + " kg").font(.largeTitle.weight(.bold)).monospacedDigit().contentTransition(.numericText())
                    if let p { Text("le \(Fmt.shortDate(p.t))").font(.subheadline).foregroundStyle(.secondary) }
                    else if d.me.delta != 0 { Text(symbol: d.me.delta > 0 ? "arrow.up.right" : "arrow.down.right", "\(Fmt.num(abs(d.me.delta))) kg").font(.subheadline.weight(.medium)).foregroundStyle(.secondary) }
                } else { Text("Aucune pesée pour l'instant. Ajoute la première dans Mensurations.").foregroundStyle(.secondary) }
            }
            if d.me.weights.count > 1 {
                Chart {
                    ForEach(d.me.weights) { w in
                        AreaMark(x: .value("Date", day(w)), y: .value("kg", w.kg))
                            .foregroundStyle(LinearGradient(colors: [V3C.accent.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)).interpolationMethod(.monotone)
                        LineMark(x: .value("Date", day(w)), y: .value("kg", w.kg))
                            .foregroundStyle(V3C.accent).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round)).interpolationMethod(.monotone)
                    }
                    if let p {
                        RuleMark(x: .value("Date", day(p))).foregroundStyle(V3C.ink.opacity(0.4)).lineStyle(StrokeStyle(lineWidth: 1))
                        PointMark(x: .value("Date", day(p)), y: .value("kg", p.kg)).foregroundStyle(V3C.ink).symbolSize(90)
                    }
                }
                .chartXSelection(value: $sel)
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 130)
                .sensoryFeedback(.selection, trigger: p?.t) { _, v in v != nil && Haptic.on }
            }
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
}
