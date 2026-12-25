import SwiftUI
import Charts

// MARK: - Accueil : la séance du jour en plein écran, et le reste dans un panneau qui monte par-dessus.

struct V3Home: View {
    let d: V3
    let open: (String) -> Void
    let goTab: (String) -> Void
    var push: (V3Route) -> Void = { _ in }
    var goPerf: (Int) -> Void = { _ in }
    var goCal: () -> Void = {}
    @ObservedObject var ui = PhoneUI.shared
    @ObservedObject private var social = Social.shared
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var nut = Nut.shared
    @State private var detail: IDBox?
    @State private var planSel: V3.Slot?
    @State private var coach: CoachHome?
    @State private var brief: CoachBrief?
    @State private var busy = false
    /// Ce que l'état des muscles change à la journée.
    @State private var forme: FormeDay?
    /// Le panneau a recouvert la scène : la séance reste à portée dans une pastille.
    @State private var covered = false
    /// 0 : ma journée, 1 : la communauté.
    @State private var side = 0
    @ScaledMetric(relativeTo: .largeTitle) private var big: CGFloat = 48

    /// Le fil et les profils : avec un compte, et jamais dans Braize Solo.
    private var community: Bool { !AppMode.solo && !d.user.handle.isEmpty }
    private var stamp: String { "\(d.home.sessions)-\(d.home.done?.count ?? 0)-\(d.home.planned?.id ?? "")" }
    private var doneToday: V3.Done? { d.home.done?.first }
    /// La séance de muscu qui attend, tant que rien n'a été fait aujourd'hui.
    private var waiting: V3.Template? { !ui.session.active && doneToday == nil ? d.home.planned : nil }
    /// Les charges que le coach a préparées pour cette séance.
    private var ready: CoachBrief? {
        guard pro.unlocked, let p = waiting, let b = coach?.brief, b.sid == p.id else { return nil }
        return b
    }
    /// La même séance avec moins de séries, quand ses muscles récupèrent encore.
    private var light: FormeDay.Light? {
        guard pro.unlocked, let p = waiting, let l = forme?.gym, l.sid == p.id else { return nil }
        return l
    }
    /// « Bonsoir Léa » : l'app s'adresse à la personne, pas à un utilisateur.
    private var hello: String {
        let h = Calendar.current.component(.hour, from: Date()), n = d.user.name.split(separator: " ").first.map(String.init) ?? ""
        let s = h >= 18 || h < 5 ? "Bonsoir" : "Bonjour"
        return n.isEmpty || n == "Moi" ? s : "\(s) \(n)"
    }
    private var dayText: String { Date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Self.fr)) }
    fileprivate static let fr = Locale(identifier: "fr_FR")

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    hero.v3Lag().id("today")
                    panel.zIndex(1)
                }
            }
            .scrollIndicators(.hidden)
            .refreshable { if AppMode.solo { ui.command("acctdo", "save"); try? await Task.sleep(nanoseconds: 1_200_000_000) } else { await social.refresh() } }
            .background(V3Scene())
            .overlay(alignment: .top) { topFade }
            .overlay(alignment: .top) { pill { withAnimation(V3Motion.pass) { proxy.scrollTo("today", anchor: .top) } } }
            // La visite guidée amène chaque élément à l'écran avant de le montrer.
            .onReceive(V3Tour.shared.$index) { i in
                guard let i, let a = V3Tour.steps[i].anchor, V3Tour.steps[i].tab == "home" else { return }
                let top = a == "today" || a == "avatar" || a == "feed"
                side = a == "feed" ? 1 : 0
                // Au tour suivant, quand le bon côté est affiché.
                DispatchQueue.main.async { withAnimation(V3Motion.pass) { proxy.scrollTo(a == "avatar" ? "today" : a, anchor: top ? .top : .center) } }
            }
        }
        // Le fil se charge d'avance : la pastille « Communauté » est juste, et il est prêt quand on l'ouvre.
        .task { if community, !social.loaded { await social.refresh() } }
        .onChange(of: social.openProfile) { _, u in if let u { social.openProfile = nil; if !AppMode.solo { push(.person(u)) } } }
        .sheet(item: $detail) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
        .sheet(item: $brief) { CoachBriefSheet(b: $0).presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
        .sheet(item: $planSel) { p in V3PlanSheet(item: p, edit: { id in push(.modelEdit(id)) }) }
        .task(id: "\(stamp)-\(nut.rev)-\(pro.unlocked)") {
            if pro.unlocked, let v = await nut.get(CoachHome.self, "coachhome") { withAnimation(.easeOut(duration: 0.25)) { coach = v } }
            if let v = await nut.get(FormeDay.self, "formeday") { withAnimation(V3Motion.pass) { forme = v } }
        }
    }

    /// Lance la séance, avec les charges du coach s'il en a préparé.
    /// `full` garde toutes les séries, même quand l'app conseille d'en retirer.
    private func start(_ id: String, full: Bool = false) {
        guard !busy else { return }
        Haptic.hit(.medium)
        let loads = ready?.sid == id, less = !full && light?.sid == id
        guard loads || less else { ui.command("start", id); return }
        busy = true
        Task {
            if loads { await Nut.shared.act("coachtake", ["sid": id]) }
            if less { await Nut.shared.act("formelight", ["sid": id]) }
            ui.command("start", id); busy = false
        }
    }

    // MARK: La scène

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(hello).font(.title.weight(.bold)).tracking(-0.4).foregroundStyle(V3C.ink).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 12)
                avatar
            }.padding(.horizontal, 20)
            stage.padding(.top, 10)
        }
        .foregroundStyle(V3C.ink)
        .padding(.top, 4).padding(.bottom, 50)
        .frame(maxWidth: .infinity, alignment: .leading)
        .v3StageCard().tourAnchor("today")
    }

    private var avatar: some View {
        Button { push(community ? .socProfile : .settings) } label: {
            V3Avatar(name: d.user.name, size: 40)
                .overlay(alignment: .topTrailing) {
                    if social.fresh > 0 { Circle().fill(Color.red).frame(width: 13, height: 13).overlay(Circle().stroke(Color.black, lineWidth: 2)).offset(x: 2, y: -2) }
                }
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(V3PressStyle()).tourAnchor("avatar")
        .accessibilityLabel(!community ? "Réglages" : social.fresh > 0 ? "Mon profil, \(social.fresh) nouveautés" : "Mon profil")
    }

    /// Une seule information et une seule action, selon le moment de la journée.
    @ViewBuilder private var stage: some View {
        if ui.session.active { live }
        else if let a = doneToday { finished(a) }
        else if let p = d.home.planned { planned(p) }
        else if let p = d.home.todayPlans?.first(where: { !$0.done && $0.kind != "gym" }) { outing(p) }
        else if let n = tomorrow { nextDay(n) }
        else { rest }
    }

    private func head(_ when: String, _ title: String, _ note: String = "") -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(when).font(.headline).foregroundStyle(V3C.light ? V3C.ink.opacity(0.7) : V3C.accentSoft)
            Text(title).font(.system(size: big, weight: .heavy)).tracking(-1.2).lineLimit(2).minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if !note.isEmpty { Text(note).font(.body).foregroundStyle(V3C.ink.opacity(0.78)).fixedSize(horizontal: false, vertical: true) }
        }.padding(.horizontal, 20)
    }
    /// La barre traverse l'écran d'un bord à l'autre.
    private func barbell(_ loads: [Double], current: Int? = nil) -> some View {
        V3Barbell(loads: loads, current: current, height: 132, enter: true).padding(.horizontal, -10).padding(.vertical, 24)
    }
    /// Juste sous la barre : la pointe de la bulle touche les plaques.
    private var barHint: some View {
        V3Hint(key: "barre", title: "Ta séance, c'est cette barre", text: "Une plaque de chaque côté pour chaque exercice. Elles sont vides au départ et se remplissent à chaque série validée.")
            .padding(.horizontal, 16).padding(.top, -14).padding(.bottom, 20)
    }
    private func figures(_ f: [(String, String)]) -> some View {
        HStack(alignment: .top, spacing: 28) {
            ForEach(Array(f.enumerated()), id: \.offset) { _, x in
                VStack(alignment: .leading, spacing: 0) {
                    Text(x.0).font(.title.weight(.bold)).monospacedDigit().contentTransition(.numericText())
                    Text(x.1).font(.footnote).foregroundStyle(V3C.ink.opacity(0.78))
                }.lineLimit(1).minimumScaleFactor(0.6).accessibilityElement(children: .combine)
            }
        }.padding(.horizontal, 20)
    }
    private func action(_ title: String, _ icon: String? = nil, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            if let icon { Label(title, systemImage: icon) } else { Text(title) }
        }.buttonStyle(V3SceneButton()).padding(.horizontal, 20).padding(.top, 20)
    }
    private func picto(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 96, weight: .light)).foregroundStyle(V3C.ink.opacity(0.9))
            .frame(maxWidth: .infinity).frame(height: 132).padding(.vertical, 24).accessibilityHidden(true)
    }

    @ViewBuilder private func planned(_ p: V3.Template) -> some View {
        if let l = light { lighter(p, l) } else { usual(p) }
    }
    private func lighter(_ p: V3.Template, _ l: FormeDay.Light) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            head(l.t, p.name)
            barbell(Array(repeating: 0, count: p.count))
            barHint
            figures([("\(p.count)", p.count > 1 ? "exercices" : "exercice"), ("\(l.to)", "séries au lieu de \(l.from)"), ("\(max(p.minutes - l.saved, 5))", "minutes environ")])
            Text(l.s).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 20).padding(.top, 16)
            action("Commencer allégée", "play.fill") { start(p.id) }
            Button { start(p.id, full: true) } label: {
                Text("Garder les \(l.from) séries").font(.body.weight(.semibold)).foregroundStyle(V3C.ink).frame(maxWidth: .infinity).frame(height: 48).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle())
        }
    }
    private func usual(_ p: V3.Template) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            head(dayText.prefix(1).uppercased() + dayText.dropFirst(), p.name, ready == nil ? "" : "Tes charges sont prêtes")
            barbell(Array(repeating: 0, count: p.count))
            barHint
            figures([("\(p.count)", p.count > 1 ? "exercices" : "exercice"), ("\(p.minutes)", "minutes environ"), ("\(p.muscles.count)", p.muscles.count > 1 ? "muscles" : "muscle")])
            action("Commencer", "play.fill") { start(p.id) }
        }
    }

    private var live: some View {
        VStack(alignment: .leading, spacing: 0) {
            head("Séance en cours", ui.session.session ?? "Séance", ui.session.isResting ? "" : ui.session.detail)
            if let w = d.workout { barbell(w.loads, current: w.index) } else { Color.clear.frame(height: 24) }
            if ui.session.isResting, let end = ui.session.restEndDate {
                VStack(alignment: .leading, spacing: 0) {
                    Text(timerInterval: Date()...max(end, Date()), countsDown: true).font(.title.weight(.bold)).monospacedDigit()
                    Text("de repos restant").font(.footnote).foregroundStyle(V3C.ink.opacity(0.78))
                }.padding(.horizontal, 20)
            } else if let w = d.workout {
                figures([("\(w.loads.filter { $0 >= 1 }.count)/\(w.loads.count)", "exercices finis")])
            }
            action("Reprendre", "play.fill") { ui.command("view", "workout") }
        }
    }

    private func finished(_ a: V3.Done) -> some View {
        let n = d.home.done?.count ?? 1, plates = a.kind == "gym" ? a.ex ?? 0 : 0
        return VStack(alignment: .leading, spacing: 0) {
            head(n > 1 ? "Fait aujourd'hui, \(n) activités" : "Fait aujourd'hui", a.name)
            if plates > 0 { barbell(Array(repeating: 1, count: plates)) } else { picto(Fmt.symbol(a.kind)) }
            figures(results(a))
            action("Voir le détail") { Haptic.hit(.light); detail = IDBox(id: a.id) }
        }
    }
    /// Les chiffres qui comptent pour ce sport, trois au plus.
    private func results(_ a: V3.Done) -> [(String, String)] {
        var f: [(String, String)] = []
        if a.kind == "gym" {
            if a.min > 0 { f.append((Fmt.minutes(a.min), "durée")) }
            f.append((Fmt.tons(a.vol), "soulevés"))
            if a.prs > 0 { f.append(("\(a.prs)", a.prs > 1 ? "records" : "record")) }
            return f
        }
        f.append((Fmt.num(a.km, a.km >= 100 ? 0 : 1) + " km", "distance"))
        if a.sec > 0 { f.append((Fmt.minutes(Int(a.sec / 60)), "durée")) }
        if a.km > 0 && a.sec > 0 {
            if a.kind == "run" { let p = Int(a.sec / a.km); f.append(("\(p / 60):" + String(format: "%02d", p % 60), "par km")) }
            else { f.append((Fmt.num(a.km / a.sec * 3600), "km/h")) }
        }
        return f
    }

    /// Des jambes encore fatiguées : l'app conseille une sortie tranquille.
    private func tip(_ p: V3.Slot) -> String? {
        guard pro.unlocked, let t = forme?.cardio, t.k == p.kind else { return nil }
        return "\(t.t). \(t.s)"
    }
    private func outing(_ p: V3.Slot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            head("Aujourd'hui" + (p.moment.isEmpty ? "" : ", " + p.moment.lowercased()), p.name, tip(p) ?? p.note)
            picto(Fmt.symbol(p.kind))
            action("Voir la séance") { Haptic.select(); planSel = p }.padding(.top, -20)
        }
    }

    /// Le soir d'un jour de repos, la scène prépare déjà la séance du lendemain.
    private var tomorrow: V3.Upcoming? {
        guard Calendar.current.component(.hour, from: Date()) >= 18 else { return nil }
        return d.home.upcoming.first { u in Self.days(u) == 1 }
    }
    private func nextDay(_ n: V3.Upcoming) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            head("Demain", n.name, n.sub)
            if let t = d.templates.first(where: { $0.id == n.sid }) { barbell(Array(repeating: 0, count: t.count)) } else { picto(Fmt.symbol(n.kind)) }
            action("Voir la séance") { Haptic.select(); if let s = n.plan { planSel = s } else { goCal() } }.padding(.top, -20)
        }
    }

    private var rest: some View {
        VStack(alignment: .leading, spacing: 0) {
            head(dayText.prefix(1).uppercased() + dayText.dropFirst(), "Jour de repos",
                 d.home.upcoming.first.map { "Ensuite : \($0.name), \($0.day)" } ?? "Rien de prévu. Envie de bouger quand même ?")
            picto("figure.cooldown")
            action("Choisir une séance") { goTab("program") }.padding(.top, -20)
        }
    }

    // MARK: La pastille

    /// Le contenu s'efface sous l'heure quand le panneau monte.
    private var topFade: some View {
        LinearGradient(colors: [V3C.sheet, V3C.sheet.opacity(0)], startPoint: .center, endPoint: .bottom)
            .ignoresSafeArea(edges: .top).frame(height: 24)
            .opacity(covered ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true)
    }
    @ViewBuilder private func pill(_ top: @escaping () -> Void) -> some View {
        if covered, let p = waiting {
            HStack(spacing: 8) {
                Button(action: top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.name).font(.subheadline.weight(.semibold))
                        Text("\(p.count) exercices, \(p.minutes) min").font(.caption).foregroundStyle(.secondary)
                    }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityHint("Remonte en haut de l'accueil")
                Button { start(p.id) } label: {
                    Image(systemName: "play.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 44, height: 44).background(V3C.accentGradient, in: Circle())
                }.buttonStyle(V3PressStyle()).accessibilityLabel("Commencer \(p.name)")
            }
            .foregroundStyle(V3C.ink).padding(.leading, 20).padding(.trailing, 5).frame(height: 54)
            .v3Glass(Capsule()).padding(.horizontal, 16).padding(.top, 4)
            .transition(drop)
        }
    }
    private var drop: AnyTransition {
        V3Motion.calm ? AnyTransition.opacity : AnyTransition.opacity.combined(with: .offset(x: 0, y: -18)).combined(with: .scale(scale: 0.95))
    }

    // MARK: Le panneau

    private var panel: some View {
        VStack(alignment: .leading, spacing: 26) {
            V3Grip()
            V3RecapBanner(d: d)
            if community { V3Segment(options: ["Ma journée", social.fresh > 0 ? "Communauté (\(social.fresh))" : "Communauté"], selected: $side) }
            if side == 1 && community { SFeedSection(d: d).tourAnchor("feed").id("feed").transition(.opacity) }
            else { mine.transition(.opacity) }
        }
        .modifier(V3Panel(covered: $covered))
    }

    /// Ni séance en cours, ni séance faite, ni rien de prévu aujourd'hui.
    private var resting: Bool {
        !ui.session.active && doneToday == nil && d.home.planned == nil && !(d.home.todayPlans ?? []).contains { !$0.done }
    }

    /// « Ma journée » : ce qui m'attend, ma semaine et ma flamme. La tendance et les bilans sont dans Progrès.
    @ViewBuilder private var mine: some View {
        if pro.unlocked, let c = coach {
            CoachDayCard(home: d.home, rest: resting, c: c, brief: ready, why: { brief = ready }, push: push, detail: { detail = IDBox(id: $0) }).v3Arrive()
        }
        if let n = forme?.rec, n > 0 {
            Button { Haptic.select(); push(.recovery) } label: { V3Row(leading: V3Badge("🫀"), title: "Voir ma récupération", subtitle: "\(n) muscle\(n > 1 ? "s" : "") récupère\(n > 1 ? "nt" : "") encore").v3Card(22) }
                .buttonStyle(V3PressStyle()).v3Arrive()
        }
        V3FuelSection(stamp: stamp, push: push)
        week.tourAnchor("week").id("week").v3Arrive()
        // Avec le coach, la flamme est déjà en tête de sa carte : une seule par écran.
        if !(pro.unlocked && coach != nil) {
            V3FlameCard(home: d.home, rest: resting) { push(.flame) }
                .tourAnchor("flame").id("flame").v3Arrive()
        }
        V3VolumeChart(weeks: d.progress.weekly) { goTab("progress") }.v3Arrive()
        if !d.home.upcoming.isEmpty { upcoming.v3Arrive() }
        V3ForYouSection(push: push, goTab: goTab, stamp: stamp)
    }

    private func title(_ t: String) -> some View {
        Text(t).font(.title2.weight(.bold)).foregroundStyle(V3C.ink).accessibilityAddTraits(.isHeader)
    }

    private var week: some View {
        Button { Haptic.select(); goCal() } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    title("Cette semaine")
                    Spacer()
                    Text("Calendrier").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(V3C.accentSoft)
                }
                VStack(spacing: 14) {
                    HStack(spacing: 0) { ForEach(0..<7, id: \.self) { day($0) } }.padding(.horizontal, 8)
                    goal.padding(.horizontal, 16)
                }.padding(.vertical, 14).v3Card()
            }.contentShape(Rectangle())
        }.buttonStyle(V3PressStyle())
    }
    /// L'objectif de la semaine : une case par séance.
    private var goal: some View {
        let n = d.home.sessions, g = max(d.home.goal, 1), ok = n >= g
        return HStack(spacing: 12) {
            HStack(spacing: 5) {
                ForEach(0..<min(g, 10), id: \.self) { i in Capsule().fill(i < n ? (ok ? V3C.green : V3C.accent) : V3C.track).frame(height: 8) }
            }
            Text(ok ? "Objectif atteint" : "\(n) sur \(g) séance\(g > 1 ? "s" : "")").font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(ok ? V3C.green : V3C.ink).fixedSize()
        }.animation(V3Motion.land, value: n).accessibilityElement(children: .combine)
    }
    private func day(_ i: Int) -> some View {
        let cal = Calendar.current, s = i < d.home.week.count ? d.home.week[i] : 0
        let today = (cal.component(.weekday, from: Date()) + 5) % 7
        let date = cal.date(byAdding: .day, value: i - today, to: Date()) ?? Date()
        let plan = i > today && d.home.upcoming.contains { u in Self.days(u) == i - today }
        return VStack(spacing: 8) {
            Text(["L", "M", "M", "J", "V", "S", "D"][i]).font(.caption.weight(.semibold)).foregroundStyle(i == today ? V3C.ink : V3C.ink.opacity(0.6))
            ZStack {
                if s == 1 {
                    Circle().fill(V3C.accent)
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                } else {
                    Circle().fill(V3C.track)
                    if i == today { Circle().strokeBorder(V3C.accentSoft, lineWidth: 2) }
                    Text("\(cal.component(.day, from: date))").font(.system(size: 14, weight: plan || i == today ? .bold : .medium)).monospacedDigit()
                        .foregroundStyle(plan ? V3C.accentSoft : i == today ? V3C.ink : V3C.ink.opacity(0.6))
                }
            }.frame(width: 36, height: 36)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).day().locale(Self.fr)) + (s == 1 ? ", entraînement fait" : plan ? ", séance prévue" : ""))
    }

    /// Dans combien de jours, en jours de calendrier.
    fileprivate static func days(_ u: V3.Upcoming) -> Int? {
        guard let at = u.at else { return nil }
        let c = Calendar.current
        return c.dateComponents([.day], from: c.startOfDay(for: Date()), to: c.startOfDay(for: Date(timeIntervalSince1970: at / 1000))).day
    }

    private var upcoming: some View {
        VStack(alignment: .leading, spacing: 10) {
            title("Ensuite")
            V3Group {
                ForEach(Array(d.home.upcoming.enumerated()), id: \.offset) { i, u in
                    if i > 0 { V3Divider(inset: 80) }
                    nextRow(u)
                }
            }
        }
    }
    private func nextRow(_ u: V3.Upcoming) -> some View {
        let n = Self.days(u) ?? 0
        let when = u.at.map { Date(timeIntervalSince1970: $0 / 1000).formatted(.dateTime.weekday(.wide).locale(Self.fr)) } ?? u.day
        let line = [n == 1 ? "demain" : when, u.sub].filter { !$0.isEmpty }.joined(separator: " · ")
        return Button { Haptic.select(); show(u) } label: {
            HStack(spacing: 14) {
                VStack(spacing: 0) {
                    if n > 0 {
                        Text("\(n)").font(.title2.weight(.bold)).monospacedDigit().contentTransition(.numericText())
                        Text(n > 1 ? "jours" : "jour").font(.caption).foregroundStyle(.secondary)
                    } else { Image(systemName: Fmt.symbol(u.kind)).font(.title3).foregroundStyle(V3C.accentSoft) }
                }.frame(width: 50)
                VStack(alignment: .leading, spacing: 2) {
                    Text(u.name).font(.headline)
                    Text(line.prefix(1).uppercased() + line.dropFirst()).font(.subheadline).foregroundStyle(.secondary)
                }.lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .foregroundStyle(V3C.ink).padding(.leading, 12).padding(.trailing, 16).frame(minHeight: 70).contentShape(Rectangle())
        }
        .buttonStyle(V3PressStyle())
        // Un appui long donne les mêmes actions, sans quitter l'accueil.
        .contextMenu {
            if !u.sid.isEmpty && !ui.session.active {
                Button { Haptic.hit(.medium); ui.command("start", u.sid) } label: { Label("Commencer maintenant", systemImage: "play.fill") }
            }
            Button { show(u) } label: { Label("Voir la séance", systemImage: "list.bullet") }
            Button { goCal() } label: { Label("Ouvrir le calendrier", systemImage: "calendar") }
        }
    }
    private func show(_ u: V3.Upcoming) { if let s = u.plan { planSel = s } else { goCal() } }
}

/// La flamme et ses semaines de suite. Sans fond : elle ouvre la carte du coach, ou fait sa propre carte sans Premium.
struct V3FlameLine: View {
    let home: V3.Home
    /// Rien de prévu aujourd'hui : elle se repose.
    let rest: Bool
    let open: () -> Void
    var body: some View {
        // La flamme est posée sur le bouton, pas dedans : la toucher la fait frétiller, toucher le texte ouvre le calendrier.
        let flame = V3Flame(weeks: home.flame, base: 60, mood: rest ? .repos : .present)
        ZStack(alignment: .leading) {
            Button { Haptic.select(); open() } label: { line(flame.side) }.buttonStyle(V3PressStyle()).accessibilityHint("Ouvre le calendrier de ta flamme")
            flame.padding(.leading, 16).accessibilityHidden(true)
        }
    }
    private func line(_ side: CGFloat) -> some View {
        let n = home.flame, left = max(home.goal, 1) - home.sessions
        return HStack(spacing: 16) {
            Color.clear.frame(width: side, height: side)
            VStack(alignment: .leading, spacing: 2) {
                Text(n > 0 ? "\(n) semaine\(n > 1 ? "s" : "")" : "C'est parti").font(.title2.weight(.bold)).contentTransition(.numericText())
                Text(n > 0 ? (left <= 0 ? "de suite · cette semaine est validée" : "de suite · encore \(left) séance\(left > 1 ? "s" : "") pour la garder") : "Ta flamme s'allume dès ta première semaine validée")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 5) {
                    ForEach(0..<8, id: \.self) { i in Capsule().fill(i < min(n, 8) ? V3C.accent : V3C.ink.opacity(0.15)).frame(maxWidth: 18).frame(height: 6) }
                }.padding(.top, 6).accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(V3C.ink.opacity(0.4)).accessibilityHidden(true)
        }
        .foregroundStyle(V3C.ink).padding(16).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}
struct V3FlameCard: View {
    let home: V3.Home
    let rest: Bool
    let open: () -> Void
    var body: some View {
        V3FlameLine(home: home, rest: rest, open: open)
            .background(LinearGradient(colors: [V3C.accent.opacity(0.22), .clear], startPoint: .topLeading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .v3Card()
    }
}

// MARK: - Le décor et ses pièces

/// Le fond de la scène, aux couleurs du thème. Il ne bouge pas : ce sont la séance et le panneau qui bougent.
struct V3Scene: View {
    var body: some View {
        let p = V3C.palette
        ZStack {
            V3C.sheet
            if V3C.light {
                LinearGradient(colors: [p.gradient[0].opacity(0.6), p.gradient[0].opacity(0.28), .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.75))
                RadialGradient(colors: [p.gradient[1].opacity(0.2), .clear], center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: 320)
            } else {
                LinearGradient(colors: [p.gradient[2], p.glow, .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.8))
                RadialGradient(colors: [p.gradient[1].opacity(0.45), .clear], center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: 320)
                if p == .carbone { V3ThemeTexture(p: p).opacity(0.6) }
            }
        }.ignoresSafeArea()
    }
}

extension V3C {
    /// Le fond du panneau qui recouvre la scène.
    static var sheet: Color { light ? Color(red: 0.965, green: 0.957, blue: 0.95) : Color(red: 0.055, green: 0.048, blue: 0.063) }
}

/// Bouton de la scène : plein et neutre, il se détache des couleurs de tous les thèmes.
struct V3SceneButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(V3C.light ? Color.white : Color.black.opacity(0.88))
            .frame(maxWidth: .infinity).frame(minHeight: 56).background(V3C.ink, in: Capsule()).contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1).opacity(configuration.isPressed ? 0.85 : 1)
            .animation(V3Motion.touch, value: configuration.isPressed)
    }
}

extension View {
    /// La scène monte moins vite que le panneau et s'efface dessous : on voit qu'elle est derrière.
    func v3Lag() -> some View {
        let calm = V3Motion.calm
        return visualEffect { c, g in
            let y = g.frame(in: .scrollView).minY, up = max(0, -y), down = max(0, y)
            return c
                .scaleEffect(calm ? 1 : 1 - min(up, 400) / 4000 + min(down, 200) / 2500, anchor: .top)
                .offset(y: calm ? 0 : up * 0.6)
                .opacity(1 - min(Double(up) / 320, 1))
        }
    }
    /// Les blocs du panneau se posent en arrivant à l'écran.
    @ViewBuilder func v3Arrive() -> some View {
        if V3Motion.calm { self } else {
            scrollTransition(.interactive, axis: .vertical) { c, p in
                c.opacity(p.value > 0 ? 1 - p.value * 0.7 : 1).scaleEffect(p.value > 0 ? 1 - p.value * 0.05 : 1)
            }
        }
    }
}

// MARK: - Le graphique

/// Huit semaines de charge soulevée. Le message principal se lit sans toucher ; le doigt donne le détail d'une semaine.
struct V3VolumeChart: View {
    let weeks: [Int]
    let more: () -> Void
    @State private var sel: Int?

    private var last: Int { weeks.count - 1 }
    private var at: Int { sel.map { min(max($0, 0), last) } ?? last }
    /// Moyenne des semaines terminées, à partir de la première où la personne s'est entraînée.
    private var mean: Int {
        let past = Array(weeks.dropLast().drop(while: { $0 == 0 }))
        return past.isEmpty ? 0 : past.reduce(0, +) / past.count
    }
    private func name(_ i: Int) -> String { i == last ? "Cette semaine" : i == last - 1 ? "La semaine dernière" : "Il y a \(last - i) semaines" }
    private func kg(_ v: Int) -> String { Fmt.num(Double(v), 0) + " kg" }

    var body: some View {
        if weeks.contains(where: { $0 > 0 }) {
            VStack(alignment: .leading, spacing: 14) {
                Button { Haptic.select(); more() } label: { summary }.buttonStyle(.plain).accessibilityHint("Ouvre tes progrès")
                chart
            }
            .padding(18).v3Card()
        }
    }
    private var summary: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Charge soulevée").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                Text(kg(weeks[at])).font(.largeTitle.weight(.bold)).monospacedDigit().contentTransition(.numericText())
                    .animation(V3Motion.touch, value: at)
                Text(sel == nil && mean > 0 ? "cette semaine, \(kg(mean)) en moyenne" : name(at).prefix(1).lowercased() + name(at).dropFirst())
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).padding(.top, 4)
        }.foregroundStyle(V3C.ink).contentShape(Rectangle())
    }
    private func fill(_ i: Int) -> AnyShapeStyle {
        guard i == at else { return AnyShapeStyle(V3C.ink.opacity(0.18)) }
        return AnyShapeStyle(LinearGradient(colors: [V3C.gradient[0], V3C.gradient[1]], startPoint: .top, endPoint: .bottom))
    }
    private var chart: some View {
        VStack(spacing: 6) {
            bars
            HStack { Text("il y a \(last) semaines"); Spacer(); Text("maintenant") }
                .font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }
    private var bars: some View {
        Chart {
            ForEach(Array(weeks.enumerated()), id: \.offset) { i, v in
                BarMark(x: .value("Semaine", String(i)), y: .value("Kilos", v), width: .ratio(0.72))
                    .foregroundStyle(fill(i)).cornerRadius(6)
                    .accessibilityLabel(name(i)).accessibilityValue(kg(v))
            }
            if mean > 0 {
                RuleMark(y: .value("Moyenne", mean)).foregroundStyle(V3C.ink.opacity(0.4)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .accessibilityLabel("Moyenne").accessibilityValue(kg(mean))
            }
        }
        .chartYAxis(.hidden).chartXAxis(.hidden)
        .frame(height: 150)
        .v3PickBar(count: weeks.count, $sel)
        .animation(V3Motion.touch, value: at)
    }
}
