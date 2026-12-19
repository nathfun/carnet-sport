import SwiftUI
import Charts
import CoreMotion
import CoreImage.CIFilterBuiltins

/// Écrans natifs V3. Tout ce qui n'est pas encore natif s'ouvre dans la vue web (style Verre),
/// avec un bouton « Retour » pour revenir : aucune fonction n'est perdue.
struct V3Layer: View {
    @ObservedObject var ui = PhoneUI.shared
    @ObservedObject var store = V3Store.shared
    @State private var tab = "home"
    @State private var web = false
    @State private var classicWorkout = false
    @State private var paths: [String: [V3Route]] = [:]
    @State private var progressSeg = 0
    @State private var perfCat = 0
    @State private var programSeg = 0
    @AppStorage("v3Accent") private var accentKey = "orange"
    @AppStorage("v3Light") private var lightMode = false
    @State private var launch = 0          // 0 rien, 1 le cercle grandit, 2 plein écran, 3 il s'efface
    @State private var launchName = ""
    @State private var shownAt = Date()
    /// Transition de lancement : un cercle orange part du centre, le logo et le nom s'affichent, puis on dézoome sur la séance.
    func runLaunch(_ name: String) {
        launchName = name
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        launch = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            launch = 2
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.9)) { launch = 3 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { launch = 0 }
            }
        }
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
            if showWorkout && launch != 1, let w = store.data?.workout {
                V3Workout(w: w, full: { withAnimation { classicWorkout = true } })
                    .scaleEffect(launch == 2 ? 1.12 : 1)
                    .transition(launch == 0 ? .move(edge: .bottom).combined(with: .opacity) : .identity)
            } else if web || webOnly || (view == "workout" && classicWorkout) {
                Color.clear.allowsHitTesting(false)
            } else if let d = store.data {
                tabs(d).transition(.opacity)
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
            if launch != 0 { V3LaunchOverlay(phase: launch, name: launchName).allowsHitTesting(launch != 3) }
        }
        .onAppear { shownAt = Date() }
        .onChange(of: showWorkout) { old, now in
            if now && !old && Date().timeIntervalSince(shownAt) > 2, let w = store.data?.workout, Date().timeIntervalSince1970 * 1000 - w.start < 20_000 { runLaunch(w.name) }
        }
        .animation(launch == 0 ? .spring(response: 0.4, dampingFraction: 0.86) : nil, value: showWorkout)
        .preferredColorScheme(V3C.scheme)
        .tint(V3C.accent)
    }

    @ViewBuilder func tabs(_ d: V3) -> some View {
        TabView(selection: Binding(get: { tab }, set: { t in tab = t; ui.command("view", t); UISelectionFeedbackGenerator().selectionChanged() })) {
            V3Nav(path: path("home"), open: open) { V3Home(d: d, open: open, goTab: { tab = $0 }, push: push, goPerf: goPerf, goCal: goCal) }
                .tabItem { Label("Accueil", systemImage: "house.fill") }.tag("home")
            V3Nav(path: path("program"), open: open) { V3Program(d: d, open: open, push: push, seg: $programSeg, goPerf: goPerf) }
                .tabItem { Label("Séances", systemImage: "dumbbell.fill") }.tag("program")
            V3Nav(path: path("progress"), open: open) { V3ProgressTab(d: d, open: open, push: push, seg: $progressSeg, cat: $perfCat) }
                .tabItem { Label("Progrès", systemImage: "chart.bar.fill") }.tag("progress")
            V3Nav(path: path("tools"), open: open) { V3Tools(open: open, push: push) }
                .tabItem { Label("Outils", systemImage: "square.grid.2x2.fill") }.tag("tools")
            V3Nav(path: path("me"), open: open) { V3Me(d: d, open: open, push: push) }
                .tabItem { Label("Moi", systemImage: "person.fill") }.tag("me")
        }
        .overlay(alignment: .bottom) {
            if ui.session.active && view != "workout" {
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
    }
}

/// Pile de navigation d'un onglet (pages natives poussées, retour par glissement).
struct V3Nav<Root: View>: View {
    @Binding var path: [V3Route]
    let open: (String) -> Void
    @ViewBuilder let root: Root
    var body: some View {
        NavigationStack(path: $path) {
            root.toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: V3Route.self) { V3RouteView(route: $0, open: open) }
        }
    }
}

// MARK: - Titre de page

struct V3Title: View {
    let title: String
    var caption: String? = nil
    var trailing: AnyView? = nil
    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                if let caption { Text(caption.uppercased()).font(.footnote.weight(.semibold)).foregroundStyle(.secondary) }
                Text(title).font(.system(size: 34, weight: .bold))
            }
            Spacer()
            if let trailing { trailing }
        }.padding(.top, 6)
    }
}

struct V3Row<Leading: View>: View {
    let leading: Leading
    let title: String
    var subtitle: String = ""
    var trailing: String = ""
    var chevron = true
    var body: some View {
        HStack(spacing: 12) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(V3C.ink)
                if !subtitle.isEmpty { Text(subtitle).font(.footnote).foregroundStyle(.secondary).lineLimit(2) }
            }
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
                    Text(name).font(.system(size: 26, weight: .heavy)).foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal, 30)
                    Text("C'est parti 💪").font(.headline).foregroundStyle(.white.opacity(0.85))
                }
                .opacity(phase == 2 ? 1 : 0)
                .animation(.spring(response: 0.4, dampingFraction: 0.7), value: phase)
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

// MARK: - Accueil

struct V3Home: View {
    let d: V3
    let open: (String) -> Void
    let goTab: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    var goPerf: (Int) -> Void = { _ in }
    var goCal: () -> Void = {}
    @ObservedObject var ui = PhoneUI.shared
    @State private var detail: IDBox?
    private var dateText: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "EEEE d MMMM"; return f.string(from: Date())
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                V3Title(title: "Aujourd'hui", caption: dateText,
                        trailing: AnyView(V3RoundButton(symbol: "gearshape", size: 40) { push(.settings) }))
                today
                week
                flame
                HStack(spacing: 10) {
                    Button { goPerf(0) } label: { V3Tile(emoji: "🏋️", value: "\(d.home.sessions)", unit: " / \(d.home.goal)", label: "séances") }.buttonStyle(V3PressStyle())
                    Button { goPerf(1) } label: { V3Tile(emoji: "🏃", value: Fmt.num(d.home.runKm), label: "km de course") }.buttonStyle(V3PressStyle())
                    Button { goPerf(0) } label: { V3Tile(emoji: "💪", value: Fmt.tons(d.home.volume), label: "soulevés") }.buttonStyle(V3PressStyle())
                }
                if !d.home.upcoming.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        V3Header("À venir")
                        V3Group {
                            ForEach(Array(d.home.upcoming.enumerated()), id: \.offset) { i, u in
                                if i > 0 { V3Divider() }
                                Button { if u.sid.isEmpty { open("program:cal") } else { ui.command("start", u.sid) } } label: {
                                    V3Row(leading: Text(Fmt.emoji(u.kind)).font(.system(size: 24)).frame(width: 34),
                                          title: u.name, subtitle: u.sub, trailing: u.day.capitalized + ".")
                                }.buttonStyle(V3PressStyle())
                            }
                        }
                    }
                }
            }.padding(.horizontal, 16).padding(.bottom, 140)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
        .sheet(item: $detail) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
    }

    /// Dernière activité du jour : ses chiffres, et le détail au toucher.
    func doneCard(_ a: V3.Done, count: Int) -> some View {
        Button { UIImpactFeedbackGenerator(style: .light).impactOccurred(); detail = IDBox(id: a.id) } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(count > 1 ? "Fait aujourd'hui · \(count) activités" : "Fait aujourd'hui ✅").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    Spacer()
                    Text(Date(timeIntervalSince1970: a.at / 1000).formatted(.dateTime.hour().minute().locale(Locale(identifier: "fr_FR")))).font(.footnote).foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    Text(Fmt.emoji(a.kind)).font(.system(size: 30))
                    Text(a.name).font(.system(size: 26, weight: .bold)).lineLimit(2).multilineTextAlignment(.leading)
                }
                HStack(spacing: 18) {
                    if a.kind == "gym" {
                        stat(a.min > 0 ? Fmt.minutes(a.min) : "—", "durée")
                        stat(Fmt.tons(a.vol), "soulevés")
                        if a.prs > 0 { stat("\(a.prs) 🏆", "record\(a.prs > 1 ? "s" : "")") }
                    } else {
                        stat(Fmt.num(a.km, a.km >= 100 ? 0 : 1) + " km", "distance")
                        if a.sec > 0 { stat(Fmt.minutes(Int(a.sec / 60)), "durée") }
                        if a.km > 0 && a.sec > 0 {
                            if a.kind == "run" { let p = Int(a.sec / a.km); stat("\(p / 60):\(String(format: "%02d", p % 60))", "/km") }
                            else { stat(Fmt.num(a.km / a.sec * 3600) + " km/h", "moyenne") }
                        }
                        if a.elev > 0 { stat("\(Int(a.elev)) m", "D+") }
                    }
                }.padding(.top, 8)
                HStack { Spacer(); Text("Voir le détail").font(.footnote.weight(.semibold)); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }
                    .foregroundStyle(V3C.accentSoft).padding(.top, 6)
            }.foregroundStyle(V3C.ink).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle())
    }
    func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(v).v3Rounded(18, .bold).lineLimit(1).minimumScaleFactor(0.7); Text(l).font(.caption2).foregroundStyle(.secondary) }
    }

    @ViewBuilder var today: some View {
        VStack(alignment: .leading, spacing: 4) {
            if ui.session.active {
                Text("Séance en cours").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                Text(ui.session.session ?? "Séance").font(.system(size: 28, weight: .bold))
                Text(ui.session.detail).foregroundStyle(.secondary)
                Button { ui.command("view", "workout") } label: { Label("Reprendre", systemImage: "play.fill") }
                    .buttonStyle(V3PrimaryStyle(height: 50)).padding(.top, 12)
            } else if let a = d.home.done?.first {
                doneCard(a, count: d.home.done?.count ?? 1)
            } else if let p = d.home.planned {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Prévu aujourd'hui").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                        Text(p.name).font(.system(size: 28, weight: .bold))
                        Text("\(p.count) exercices · environ \(p.minutes) min").foregroundStyle(.secondary)
                        Text(p.muscles.joined(separator: ", ")).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    BodyPair(muscles: p.muscles, height: 74)
                }
                Button { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); ui.command("start", p.id) } label: {
                    Label("Commencer", systemImage: "play.fill")
                }.buttonStyle(V3PrimaryStyle(height: 50)).padding(.top, 12)
            } else {
                Text("Aujourd'hui").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                Text("Jour de repos 😌").font(.system(size: 28, weight: .bold))
                Text("Rien de prévu. Envie de bouger quand même ?").foregroundStyle(.secondary)
                Button { goTab("program") } label: { Text("Choisir une séance") }
                    .buttonStyle(V3PrimaryStyle(height: 50)).padding(.top, 12)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [V3C.accent.opacity(V3C.light ? 0.14 : 0.16), V3C.card], startPoint: .topLeading, endPoint: .center),
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(V3C.ink.opacity(0.08), lineWidth: 0.5))
    }

    var week: some View {
        Button { UISelectionFeedbackGenerator().selectionChanged(); goCal() } label: { weekBody }.buttonStyle(V3PressStyle())
    }
    var weekBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { V3Header("Cette semaine"); Spacer(); Text("Calendrier").font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft); Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(V3C.accentSoft).padding(.trailing, 4) }
            HStack {
                ForEach(Array(["L", "M", "M", "J", "V", "S", "D"].enumerated()), id: \.offset) { i, l in
                    let s = i < d.home.week.count ? d.home.week[i] : 0
                    VStack(spacing: 6) {
                        Text(l).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        ZStack {
                            if s == 1 { Circle().fill(V3C.accent); Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)) }
                            else if s == 2 { Circle().stroke(V3C.accent, lineWidth: 2); Text("\(Calendar.current.component(.day, from: Date()))").font(.system(size: 14, weight: .bold)) }
                            else { Circle().fill(V3C.track) }
                        }.frame(width: 36, height: 36)
                    }.frame(maxWidth: .infinity)
                }
            }.padding(.vertical, 14).padding(.horizontal, 8).v3Card()
        }
    }

    var flame: some View {
        let n = d.home.flame
        return HStack(spacing: 16) {
            V3Flame(weeks: max(n, 1), base: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(n > 0 ? "\(n) semaine\(n > 1 ? "s" : "")" : "C'est parti").v3Rounded(26, .bold)
                Text(n > 0 ? (d.home.sessions > 0 ? "de suite · cette semaine est validée" : "de suite · une séance cette semaine pour la garder") : "Ta flamme s'allume dès ta première semaine")
                    .font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 5) {
                    ForEach(0..<8, id: \.self) { i in Capsule().fill(i < min(n, 8) ? V3C.accent : V3C.ink.opacity(0.15)).frame(width: 18, height: 6) }
                }.padding(.top, 6)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(LinearGradient(colors: [V3C.accent.opacity(0.22), V3C.card], startPoint: .topLeading, endPoint: .trailing),
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(V3C.ink.opacity(0.08), lineWidth: 0.5))
    }
}

// MARK: - Séances

struct V3Segment: View {
    let options: [String]
    @Binding var selected: Int
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { selected = i } } label: {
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
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                V3Title(title: "Séances")
                V3Segment(options: ["Modèles", "Calendrier", "Exercices"], selected: $seg)
                if seg == 1 { V3CalendarBody(d: d, open: open, goPerf: goPerf).transition(.opacity) }
                else if seg == 2 { V3ExerciseLibrary(d: d, open: open).transition(.opacity) }
                else { models }
            }.padding(.horizontal, 16).padding(.bottom, 140)
            .animation(.spring(response: 0.4, dampingFraction: 0.86), value: seg)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
    }

    @ViewBuilder var models: some View {
        Group {
                VStack(alignment: .leading, spacing: 8) {
                    V3Header("Mes séances · \(d.templates.count)")
                    V3Group {
                        ForEach(Array(d.templates.enumerated()), id: \.element.id) { i, t in
                            if i > 0 { V3Divider(inset: 84) }
                            HStack(spacing: 12) {
                                Button { push(.model(t.id)) } label: {
                                    HStack(spacing: 12) {
                                        BodyPair(muscles: t.muscles, height: 42).frame(width: 56, height: 50)
                                            .background(V3C.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(t.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(V3C.ink)
                                            Text("\(t.count) exercices · ~\(t.minutes) min · \(t.muscles.prefix(3).joined(separator: ", ").lowercased())")
                                                .font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                                        }
                                        Spacer(minLength: 4)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(V3PressStyle())
                                V3RoundButton(symbol: "play.fill", size: 38, tint: V3C.accent) {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred(); ui.command("start", t.id)
                                }
                            }.padding(.horizontal, 14).frame(minHeight: 70)
                        }
                    }
                }
                V3Group {
                    Button { open("program:modeles"); DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { ui.command("model", "", extra: ["action": "new"]) } } label: {
                        Label("Nouvelle séance", systemImage: "plus").foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 52)
                    }
                    V3Divider()
                    Button { open("program:modeles"); DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { ui.command("model", "", extra: ["action": "generate"]) } } label: {
                        Label("Créer un programme personnalisé", systemImage: "sparkles").foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 52)
                    }
                }
        }
    }
}

// MARK: - Progrès

struct V3Progress: View {
    let d: V3
    let open: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    @State private var seg = 0
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                V3Title(title: "Progrès")
                V3Segment(options: ["Journal", "Performances"], selected: Binding(get: { seg }, set: { v in
                    if v == 1 { push(.perf) } else { seg = v }
                }))
                VStack(alignment: .leading, spacing: 8) {
                    V3Header(d.progress.month.capitalized)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                        V3Tile(emoji: "🏋️", value: "\(d.progress.gym)", label: "séances de muscu")
                        V3Tile(emoji: "🏃", value: Fmt.num(d.progress.run), unit: " km", label: "de course")
                        V3Tile(emoji: "🚴", value: Fmt.num(d.progress.bike, 0), unit: " km", label: "de vélo")
                        V3Tile(emoji: "⏱️", value: Fmt.minutes(d.progress.minutes), label: "d'entraînement")
                    }
                }
                volumeChart
                V3Group {
                    nav("📅", "Calendrier", .calendar)
                    V3Divider(inset: 62)
                    link("🗓️", "Bilan du mois", "progress:month")
                    V3Divider(inset: 62)
                    nav("📈", "Performances", .perf)
                    V3Divider(inset: 62)
                    nav("🏅", "Succès", .succes)
                }
                if !d.progress.recent.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        V3Header("Dernières séances")
                        V3Group {
                            ForEach(Array(d.progress.recent.enumerated()), id: \.element.id) { i, e in
                                if i > 0 { V3Divider(inset: 62) }
                                Button { open("progress:history") } label: {
                                    V3Row(leading: Text(Fmt.emoji(e.kind)).font(.system(size: 24)).frame(width: 34),
                                          title: e.name, subtitle: dateText(e.at) + " · " + e.sub)
                                }.buttonStyle(V3PressStyle())
                            }
                        }
                    }
                }
            }.padding(.horizontal, 16).padding(.bottom, 140)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
    }
    func nav(_ e: String, _ t: String, _ r: V3Route) -> some View {
        Button { push(r) } label: { V3Row(leading: Text(e).font(.system(size: 22)).frame(width: 34), title: t) }.buttonStyle(V3PressStyle())
    }
    func link(_ e: String, _ t: String, _ target: String) -> some View {
        Button { open(target) } label: { V3Row(leading: Text(e).font(.system(size: 22)).frame(width: 34), title: t) }.buttonStyle(V3PressStyle())
    }
    func dateText(_ ms: Double) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "EEE d MMM"
        return f.string(from: Date(timeIntervalSince1970: ms / 1000)).capitalized
    }
    var volumeChart: some View {
        let w = d.progress.weekly
        let last = w.last ?? 0, prev = w.count > 1 ? w[w.count - 2] : 0
        let delta = prev > 0 ? Int((Double(last - prev) / Double(prev) * 100).rounded()) : 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack { Text("Volume par semaine").font(.headline); Spacer(); Text("8 semaines").font(.footnote).foregroundStyle(.secondary) }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Fmt.tons(last)).v3Rounded(26, .bold)
                if prev > 0 { Text("\(delta >= 0 ? "+" : "−") \(abs(delta)) %").v3Rounded(15).foregroundStyle(delta >= 0 ? V3C.green : .secondary) }
            }
            Chart(Array(w.enumerated()), id: \.offset) { i, v in
                BarMark(x: .value("Semaine", i), y: .value("Volume", v), width: .ratio(0.62))
                    .foregroundStyle(i == w.count - 1 ? V3C.accent : V3C.accent.opacity(0.35))
                    .cornerRadius(5)
            }
            .chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 110).padding(.top, 8)
        }.padding(16).v3Card()
    }
}

// MARK: - Outils

struct V3Tools: View {
    let open: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    let groups: [(String, [(String, String, String, String)])] = [
        ("Entraînement", [("🏋️", "Charge max", "Estimer mon maximum et mes charges", "tool:cm"),
                          ("⏱️", "Chronos", "Repos, minuteur et intervalles", "tool:chrono"),
                          ("🏃", "Allures", "Vitesse, distance et temps", "tool:al")]),
        ("Alimentation", [("🍎", "Nutrition", "Portions, repas et hydratation", "tool:nutri"),
                          ("🔥", "Calories", "Besoins, objectifs et répartition", "tool:cal")]),
        ("Accompagnement", [("💬", "Coach", "Conseils et bilan personnalisé", "tool:coach")]),
    ]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                V3Title(title: "Outils")
                ForEach(groups, id: \.0) { g in
                    VStack(alignment: .leading, spacing: 8) {
                        V3Header(g.0)
                        V3Group {
                            ForEach(Array(g.1.enumerated()), id: \.offset) { i, r in
                                if i > 0 { V3Divider(inset: 62) }
                                Button {
                                    switch r.3 { case "tool:cm": push(.chargeMax); case "tool:chrono": push(.chronos); case "tool:nutri": push(.nutrition); case "tool:al": push(.pace); case "tool:cal": push(.calories); case "tool:coach": push(.coach); default: open(r.3) }
                                } label: {
                                    V3Row(leading: Text(r.0).font(.system(size: 24)).frame(width: 34), title: r.1, subtitle: r.2)
                                }.buttonStyle(V3PressStyle())
                            }
                        }
                    }
                }
            }.padding(.horizontal, 16).padding(.bottom, 140)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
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
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.55)) { drag = .zero }
                }
        )
        .simultaneousGesture(TapGesture().onEnded {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) { flipped.toggle() }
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
                HStack { Spacer(); Text("ANTARES").font(.system(size: 14, weight: .heavy)).tracking(2.2) }
                HStack(spacing: 14) {
                    Text(String(d.user.name.prefix(1)).uppercased()).font(.system(size: 30, weight: .bold))
                        .frame(width: 72, height: 72).background(Color(white: 0.17), in: Circle()).overlay(Circle().stroke(.white, lineWidth: 3))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.user.name).font(.system(size: 24, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.7)
                        if !d.user.handle.isEmpty { Text("@\(d.user.handle)").font(.footnote).opacity(0.85) }
                        HStack(spacing: 4) { Text("🔥"); Text("\(d.home.flame) semaine\(d.home.flame > 1 ? "s" : "")") }
                            .font(.caption.weight(.bold)).padding(.horizontal, 9).padding(.vertical, 3).background(.black.opacity(0.25), in: Capsule())
                    }
                }
                Spacer()
                HStack(spacing: 6) {
                    ForEach(Array(prs.prefix(3).enumerated()), id: \.offset) { _, p in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(p.0).font(.system(size: 9, weight: .semibold)).opacity(0.85).lineLimit(1)
                            Text(p.1).font(.system(size: 14, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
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
                Text("ANTARES").font(.system(size: 14, weight: .heavy)).tracking(2.2).foregroundStyle(V3C.accent)
                HStack(alignment: .top, spacing: 14) {
                    QRCodeView(text: "antares://ami/\(d.user.handle.isEmpty ? d.user.name : d.user.handle)").frame(width: 104, height: 104)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Scanne pour m'ajouter").font(.caption).foregroundStyle(.gray)
                        Text(d.user.name).font(.system(size: 20, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.7)
                        Text("\(d.me.sessions) séances · 🔥 \(d.home.flame) · depuis \(sinceText)").font(.footnote).foregroundStyle(.gray)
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
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                V3Title(title: "Moi", trailing: AnyView(V3RoundButton(symbol: "gearshape", size: 40) { push(.settings) }))
                V3AthleteCard(d: d)
                Text("Incline ton téléphone · touche la carte pour la retourner").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 8) {
                    V3Header("Photos de progrès")
                    HStack(spacing: 8) {
                        Button { push(.photos) } label: { Label("Mes photos", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity).frame(height: 44) }
                            .buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
                        Button { push(.compare) } label: { Label("Comparer", systemImage: "rectangle.split.2x1").frame(maxWidth: .infinity).frame(height: 44) }
                            .buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
                    }.font(.subheadline.weight(.semibold))
                }
                weight
                V3BodySection(d: d)
                V3Group {
                    Button { push(.succes) } label: { V3Row(leading: Text("🏅").font(.system(size: 22)).frame(width: 34), title: "Succès", subtitle: "Ceux gagnés et ceux à débloquer") }.buttonStyle(V3PressStyle())
                    V3Divider(inset: 62)
                    Button { push(.settings) } label: { V3Row(leading: Text("⚙️").font(.system(size: 22)).frame(width: 34), title: "Réglages", subtitle: "Profil, compte, apparence") }.buttonStyle(V3PressStyle())
                }
            }.padding(.horizontal, 16).padding(.bottom, 140)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
    }
    var weight: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack { Text("⚖️ Poids").font(.headline); Spacer()
                }
            if d.me.weight > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Fmt.num(d.me.weight) + " kg").v3Rounded(30, .bold)
                    if d.me.delta != 0 { Text((d.me.delta > 0 ? "+ " : "− ") + Fmt.num(abs(d.me.delta))).v3Rounded(15).foregroundStyle(d.me.delta < 0 ? V3C.green : .secondary) }
                }
            } else { Text("Aucune pesée pour l'instant.").foregroundStyle(.secondary) }
            if d.me.weights.count > 1 {
                Chart(d.me.weights) { w in
                    AreaMark(x: .value("Date", Date(timeIntervalSince1970: w.t / 1000)), y: .value("kg", w.kg))
                        .foregroundStyle(LinearGradient(colors: [V3C.accent.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Date", Date(timeIntervalSince1970: w.t / 1000)), y: .value("kg", w.kg))
                        .foregroundStyle(V3C.accent).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round)).interpolationMethod(.monotone)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 90).padding(.top, 6)
            }
        }.padding(16).v3Card()
    }
}
