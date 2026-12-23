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
    }

    @ViewBuilder func tabs(_ d: V3) -> some View {
        TabView(selection: Binding(get: { tab }, set: { t in tab = t; ui.command("view", t); Haptic.select() })) {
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
    /// Fait partie de Premium : une petite étoile dorée suit le titre.
    var pro = false
    var body: some View {
        HStack(spacing: 12) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(V3C.ink)
                    if pro { V3ProStar() }
                }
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
                    Text(name).font(.system(size: 26, weight: .heavy)).foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal, 30)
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

// MARK: - Accueil

struct V3Home: View {
    let d: V3
    let open: (String) -> Void
    let goTab: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    var goPerf: (Int) -> Void = { _ in }
    var goCal: () -> Void = {}
    @ObservedObject var ui = PhoneUI.shared
    @ObservedObject private var social = Social.shared
    @State private var detail: IDBox?
    @State private var planSel: V3.Slot?
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var nut = Nut.shared
    @State private var coach: CoachHome?
    @State private var brief: CoachBrief?
    private var stamp: String { "\(d.home.sessions)-\(d.home.done?.count ?? 0)-\(d.home.planned?.id ?? "")" }
    /// Le coach remplace la carte « Prévu aujourd'hui » quand une séance de muscu attend.
    private var ready: CoachBrief? { pro.unlocked && !ui.session.active && d.home.done?.isEmpty != false && d.home.planned?.id == coach?.brief?.sid ? coach?.brief : nil }
    private var dateText: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "EEEE d MMMM"; return f.string(from: Date())
    }
    /// « Bonsoir Léa » : l'app s'adresse à la personne, pas à un utilisateur.
    private var hello: String {
        let h = Calendar.current.component(.hour, from: Date()), n = d.user.name.split(separator: " ").first.map(String.init) ?? ""
        let s = h >= 18 || h < 5 ? "Bonsoir" : "Bonjour"
        return n.isEmpty || n == "Moi" ? s : "\(s) \(n)"
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                V3Title(title: hello, caption: dateText,
                        trailing: AnyView(Button { push(d.user.handle.isEmpty ? .settings : .socProfile) } label: {
                            V3Avatar(name: d.user.name, size: 40)
                                .overlay(alignment: .topTrailing) { if social.fresh > 0 { Circle().fill(Color.red).frame(width: 13, height: 13).overlay(Circle().stroke(Color.black, lineWidth: 2)).offset(x: 2, y: -2) } }
                        }.buttonStyle(V3PressStyle()).accessibilityLabel("Mon profil").tourAnchor("avatar")))
                V3RecapBanner(d: d)
                Group { if let b = ready { CoachBriefCard(b: b, plates: d.home.planned?.count ?? 0, why: { brief = b }) } else { today } }.v3StageCard().tourAnchor("today")
                if d.home.planned != nil && d.home.done?.isEmpty != false {
                    V3Hint(key: "barre", title: "Ta séance, c'est cette barre", text: "Une plaque de chaque côté pour chaque exercice. Elles sont vides au départ et se remplissent à chaque série validée.")
                }
                if pro.unlocked, let c = coach { CoachHomeRows(c: c, push: push, detail: { detail = IDBox(id: $0) }) }
                V3ForYouSection(push: push, goTab: goTab, stamp: stamp)
                week.tourAnchor("week")
                flame.tourAnchor("flame")
                SFeedSection(d: d).tourAnchor("feed")
            }.padding(.horizontal, 16).padding(.bottom, 140)
        }
        .scrollIndicators(.hidden)
        .refreshable { await social.refresh() }
        .background(V3Background())
        .onChange(of: social.openProfile) { _, u in if let u { social.openProfile = nil; push(.person(u)) } }
        .sheet(item: $detail) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
        .sheet(item: $brief) { CoachBriefSheet(b: $0).presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
        .task(id: "\(stamp)-\(nut.rev)-\(pro.unlocked)") { if pro.unlocked, let v = await nut.get(CoachHome.self, "coachhome") { withAnimation(.easeOut(duration: 0.25)) { coach = v } } }
        .sheet(item: $planSel) { p in V3PlanSheet(item: p, edit: { id in push(.modelEdit(id)) }) }
    }

    /// Dernière activité du jour : ses chiffres, et le détail au toucher.
    func doneCard(_ a: V3.Done, count: Int) -> some View {
        Button { Haptic.hit(.light); detail = IDBox(id: a.id) } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(count > 1 ? "Fait aujourd'hui · \(count) activités" : "Fait aujourd'hui").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    Spacer()
                    Text(Date(timeIntervalSince1970: a.at / 1000).formatted(.dateTime.hour().minute().locale(Locale(identifier: "fr_FR")))).font(.footnote).foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    if a.kind != "gym" { Image(systemName: Fmt.symbol(a.kind)).font(.title2.weight(.medium)).foregroundStyle(V3C.accentSoft).accessibilityHidden(true) }
                    Text(a.name).font(.title.weight(.bold)).lineLimit(2).multilineTextAlignment(.leading)
                }
                if a.kind == "gym", let n = a.ex, n > 0 { V3Barbell(loads: Array(repeating: 1, count: n), height: 72).padding(.top, 10) }
                HStack(spacing: 18) {
                    if a.kind == "gym" {
                        stat(a.min > 0 ? Fmt.minutes(a.min) : "—", "durée")
                        stat(Fmt.tons(a.vol), "soulevés")
                        if a.prs > 0 { stat("\(a.prs)", "record\(a.prs > 1 ? "s" : "")") }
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

    /// Le soir d'un jour de repos, la carte prépare déjà la séance du lendemain.
    private var tomorrow: V3.Upcoming? {
        guard Calendar.current.component(.hour, from: Date()) >= 18 else { return nil }
        return d.home.upcoming.first { u in u.at.map { Calendar.current.isDateInTomorrow(Date(timeIntervalSince1970: $0 / 1000)) } ?? false }
    }

    @ViewBuilder var today: some View {
        VStack(alignment: .leading, spacing: 4) {
            if ui.session.active {
                Text("Séance en cours").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                Text(ui.session.session ?? "Séance").font(.title.weight(.bold))
                if ui.session.isResting, let end = ui.session.restEndDate {
                    (Text("Repos, encore ") + Text(timerInterval: Date()...max(end, Date()), countsDown: true)).monospacedDigit().foregroundStyle(.secondary)
                } else { Text(ui.session.detail).foregroundStyle(.secondary) }
                if let w = d.workout { V3Barbell(loads: w.loads, current: w.index, height: 72).padding(.top, 14) }
                Button { ui.command("view", "workout") } label: { Label("Reprendre", systemImage: "play.fill") }
                    .buttonStyle(V3PrimaryStyle(height: 50)).padding(.top, 12)
            } else if let a = d.home.done?.first {
                doneCard(a, count: d.home.done?.count ?? 1)
            } else if let p = d.home.planned {
                Text("Prévu aujourd'hui").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                Text(p.name).font(.title.weight(.bold))
                Text("\(p.count) exercices · environ \(p.minutes) min").foregroundStyle(.secondary)
                Text(p.muscles.joined(separator: ", ")).foregroundStyle(.secondary).lineLimit(1)
                V3Barbell(loads: Array(repeating: 0, count: p.count), height: 72).padding(.top, 14)
                Button { Haptic.hit(.medium); ui.command("start", p.id) } label: {
                    Label("Commencer", systemImage: "play.fill")
                }.buttonStyle(V3PrimaryStyle(height: 50)).padding(.top, 12)
            } else if let p = d.home.todayPlans?.first(where: { !$0.done && $0.kind != "gym" }) {
                Button { Haptic.select(); planSel = p } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Prévu aujourd'hui" + (p.moment.isEmpty ? "" : " · " + p.moment.lowercased())).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: Fmt.symbol(p.kind)).font(.title2.weight(.medium)).foregroundStyle(V3C.accentSoft).accessibilityHidden(true)
                            Text(p.name).font(.title2.weight(.bold)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        if !p.note.isEmpty { Text(p.note).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                        HStack { Spacer(); Text("Voir la séance").font(.footnote.weight(.semibold)); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }
                            .foregroundStyle(V3C.accentSoft).padding(.top, 6)
                    }.foregroundStyle(V3C.ink).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle())
            } else if let n = tomorrow {
                Text("Demain").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                Text(n.name).font(.title.weight(.bold))
                if !n.sub.isEmpty { Text(n.sub).foregroundStyle(.secondary) }
                if let t = d.templates.first(where: { $0.id == n.sid }) { V3Barbell(loads: Array(repeating: 0, count: t.count), height: 72).padding(.top, 14) }
                Button { Haptic.select(); if let s = n.plan { planSel = s } else { goCal() } } label: { Text("Voir la séance") }
                    .buttonStyle(CoachSoftButton()).padding(.top, 12)
            } else {
                Text("Aujourd'hui").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                Text("Jour de repos").font(.title.weight(.bold))
                Text(d.home.upcoming.first.map { "Ensuite : \($0.name), \($0.day)" } ?? "Rien de prévu. Envie de bouger quand même ?").foregroundStyle(.secondary)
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
        Button { Haptic.select(); goCal() } label: { weekBody }.buttonStyle(V3PressStyle())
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
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                V3Title(title: "Séances")
                V3Segment(options: ["Modèles", "Calendrier", "Exercices"], selected: $seg)
                if seg == 1 { V3CalendarBody(d: d, open: open, goPerf: goPerf, push: push).transition(.opacity) }
                else if seg == 2 { V3ExerciseLibrary(d: d, open: open).transition(.opacity) }
                else { models }
            }.padding(.horizontal, 16).padding(.bottom, 140)
            .animation(V3Motion.pass, value: seg)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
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
                                    Haptic.hit(.medium); ui.command("start", t.id)
                                }
                            }.padding(.horizontal, 14).frame(minHeight: 70)
                        }
                    }
                }
                V3Group {
                    Button { newName = ""; naming = true } label: {
                        Label("Nouvelle séance", systemImage: "plus").foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 52)
                    }
                    V3Divider()
                    Button { push(.generator) } label: {
                        Label("Créer un programme personnalisé", systemImage: "sparkles").foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 52)
                    }
                    V3Divider()
                    Button { push(.salle) } label: {
                        Label("Ma salle et mon matériel", systemImage: "mappin.and.ellipse").foregroundStyle(V3C.accentSoft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 52)
                    }
                }
        }
    }
}

// MARK: - Progrès


// MARK: - Outils

struct V3Tools: View {
    let open: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    @ObservedObject private var store = V3Store.shared
    @ObservedObject private var pro = Premium.shared
    @State private var buy = false
    /// Premium : le Coach et la partie avancée de l'alimentation. Le journal, le scanner, les recettes, l'objectif et les goûts restent gratuits.
    /// Ajouter un outil ici suffit : il prend l'étoile et se verrouille.
    static let premium: Set<String> = ["tool:coach", "tool:bilan"]
    func locked(_ k: String) -> Bool { Self.premium.contains(k) && !pro.unlocked }
    let groups: [(String, [(String, String, String, String)])] = [
        ("Entraînement", [("🏋️", "Charge max", "Estimer mon maximum et mes charges", "tool:cm"),
                          ("⏱️", "Chronos", "Repos, minuteur et intervalles", "tool:chrono"),
                          ("🏃", "Allures", "Vitesse, distance et temps", "tool:al")]),
        ("Alimentation", [("🍎", "Nutrition", "Ta journée, tes repas et l'eau", "tool:nutri"),
                          ("📷", "Scanner", "Le code-barres d'un produit, deux notes", "tool:scan"),
                          ("🍳", "Recettes", "Plus de 200 idées, et les plats des membres", "tool:rec"),
                          ("🔥", "Calories", "Objectif, dépense, répartition et projection", "tool:cal"),
                          ("📈", "Bilan et analyses", "Ta vraie dépense et tes graphiques", "tool:bilan"),
                          ("❤️", "Mes goûts", "Régime, temps, ce que tu n'aimes pas", "tool:prefs")]),
        ("Accompagnement", [("💬", "Coach", "Mon suivi, mes analyses et mes bilans", "tool:coach")]),
    ]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                V3Title(title: "Outils")
                ForEach(groups, id: \.0) { g in
                    VStack(alignment: .leading, spacing: 8) {
                        V3Header(g.0, pro: g.0 == "Alimentation")
                        V3Group {
                            ForEach(Array(g.1.enumerated()), id: \.offset) { i, r in
                                if i > 0 { V3Divider(inset: 62) }
                                Button {
                                    if locked(r.3) { buy = true; return }
                                    switch r.3 { case "tool:cm": push(.chargeMax); case "tool:chrono": push(.chronos); case "tool:nutri": push(.nutrition); case "tool:al": push(.pace); case "tool:cal": push(.nutGoal); case "tool:scan": push(.scanner); case "tool:rec": push(.recipes); case "tool:bilan": push(.nutReview); case "tool:prefs": push(.nutPrefs); case "tool:coach": push(.coach); default: open(r.3) }
                                } label: {
                                    V3Row(leading: Text(r.0).font(.system(size: 24)).frame(width: 34), title: r.1, subtitle: r.2, pro: Self.premium.contains(r.3))
                                }.buttonStyle(V3PressStyle())
                            }
                        }
                    }
                }
            }.padding(.horizontal, 16).padding(.bottom, 140)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
        .sheet(isPresented: $buy) { V3Paywall() }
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
                HStack { Spacer(); Text("ANTARES").font(.system(size: 14, weight: .heavy)).tracking(2.2) }
                HStack(spacing: 14) {
                    V3Avatar(name: d.user.name, size: 72, ring: .white)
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
                    QRCodeView(text: Social.link(d.user.handle.isEmpty ? d.user.name : d.user.handle)).frame(width: 118, height: 118)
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
                V3CompCard(d: d)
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
