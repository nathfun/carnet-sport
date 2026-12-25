import SwiftUI
import Charts

/// Pages natives ouvertes depuis les onglets (navigation iOS, retour par glissement).
enum V3Route: Hashable {
    case calendar, flame, perf, succes, settings, chargeMax, chronos, nutrition, compare, history, pace, photos
    case model(String), modelEdit(String), exercises, exercise(String), appearance, account, calories, coach, generator, backup, security, accounts
    case socProfile, person(String), socFriends(Int), socPrivacy, socAct(String, String), socNotifs, legal, socBlocked, socReports, premium
    case versus(String, String)
    case scanner, recipes, nutGoal, nutReview, nutTrain, nutPrefs, salle, coachMe, coachWeek(Double), feedback, feedbacks, fuel
    case recovery, fitness, effort, proteins, progressions, progression(String), forecast(String)
}

struct V3RouteView: View {
    let route: V3Route
    let open: (String) -> Void
    @ObservedObject var store = V3Store.shared
    var body: some View {
        Group {
            if let d = store.data {
                switch route {
                case .calendar: V3CalendarPage(d: d, open: open)
                case .flame: V3FlamePage(d: d)
                case .perf: V3PerfPage(d: d)
                case .succes: V3BadgesPage(d: d)
                case .settings: V3SettingsPage(d: d, open: open)
                case .chargeMax: V3ChargeMaxPage(d: d)
                case .chronos: V3ChronosPage()
                case .nutrition: V3NutritionPage()
                case .scanner: V3ScannerPage()
                case .recipes: V3RecipesPage()
                case .nutGoal: V3CaloriesPage()
                case .nutReview: V3ProGate(title: "Bilan", head: "Ta vraie dépense, pas une estimation", text: "L'app compare tes repas et ton poids pour trouver combien tu dépenses vraiment, puis te propose d'ajuster ton objectif. Avec tes graphiques sur 7, 30 ou 90 jours.") { V3NutReviewPage() }
                case .nutTrain: V3ProGate(title: "Autour de ta séance", head: "Quoi manger, et quand", text: "Avant et après ta séance, selon son heure et son contenu. Avec un point sur les exercices où tu stagnes.") { V3NutTrainPage() }
                case .nutPrefs: V3NutPrefsPage()
                case .fuel: V3ProGate(title: "Rappels nutrition", head: "Mange et bois au bon moment", text: "Tes collations et tes protéines selon ton programme, et ton eau si tu le veux. Tu réponds depuis la notification, sans ouvrir l'app.") { V3FuelPage() }
                case .salle: V3SallePage()
                case .recovery: V3RecoveryPage()
                case .fitness: V3FitnessPage()
                case .effort: V3EffortPage()
                case .progressions: V3ProgressionsPage()
                case .forecast(let k): V3ForecastPage(k: k)
                case .progression(let id): V3ProgressionPage(id: id)
                case .proteins: V3ProGate(title: "Protéines et force", head: "Est-ce que manger plus te fait progresser ?", text: "L'app compare tes semaines où tu atteins ton objectif de protéines avec les autres, et regarde ce que ta force en dit.") { V3ProteinPage() }
                case .compare: V3ComparePage(d: d, open: open)
                case .model(let id): V3ModelPage(d: d, id: id, open: open)
                case .modelEdit(let id): V3ModelEditor(d: d, id: id)
                case .history: V3HistoryPage()
                case .pace: V3PacePage()
                case .photos: V3PhotosPage(push: { _ in })
                case .exercises: V3ExosPage(d: d)
                case .appearance: V3AppearancePage()
                case .account: V3AccountPage(open: open)
                case .calories: V3CaloriesPage()
                case .coach: V3CoachPage()
                case .coachMe: V3CoachMePage()
                case .feedback: V3FeedbackPage()
                case .feedbacks: V3FeedbackListPage()
                case .coachWeek(let t): V3CoachWeekPage(t: t)
                case .generator: V3GeneratorPage()
                case .security: V3SecurityPage()
                case .accounts: V3AccountsPage()
                case .backup: V3Page(title: "Sauvegarde") { if AppMode.solo { V3SoloImport() }; V3BackupSection() }
                case .exercise(let id): V3ExoPage(id: id)
                case .socProfile: SMyProfilePage(d: d)
                case .person(let u): SPersonPage(u: u)
                case .socFriends(let t): SFriendsPage(tab: t)
                case .socPrivacy: SPrivacyPage()
                case .socAct(let o, let id): SActPage(owner: o, id: id)
                case .versus(let u, let ex): SVersusPage(u: u, ex: ex)
                case .socNotifs: SNotifsPage()
                case .legal: V3LegalPage()
                case .socBlocked: SBlockedPage()
                case .socReports: SReportsPage()
                case .premium: V3PremiumPage()
                }
            }
        }
        .background(V3Background())
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

/// Mise en page commune des pages poussées.
struct V3Page<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content }.padding(.horizontal, 16).padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .navigationTitle(title).navigationBarTitleDisplayMode(.large)
    }
}

struct V3Bars: View {
    let values: [Double]
    var labels: [String] = []
    var showValues = true
    var height: CGFloat = 100
    var fmt: (Double) -> String = { Fmt.num($0) }
    var body: some View {
        Chart(Array(values.enumerated()), id: \.offset) { i, v in
            BarMark(x: .value("x", labels.indices.contains(i) ? labels[i] : "\(i)"), y: .value("y", v), width: .ratio(0.62))
                .foregroundStyle(i == values.count - 1 ? V3C.accent : V3C.accent.opacity(0.35)).cornerRadius(5)
                .annotation(position: .top) { if showValues && v > 0 { Text(fmt(v)).font(.system(.caption2, design: .rounded)).foregroundStyle(.secondary) } }
        }
        .chartYAxis(.hidden)
        .chartXAxis(labels.isEmpty ? .hidden : .automatic)
        .frame(height: height)
    }
}

// MARK: - Calendrier

struct V3CalendarPage: View {
    let d: V3
    let open: (String) -> Void
    var body: some View { V3Page(title: "Calendrier") { V3CalendarBody(d: d, open: open) } }
}

struct V3CalendarBody: View {
    let d: V3
    let open: (String) -> Void
    var goPerf: ((Int) -> Void)? = nil
    var push: ((V3Route) -> Void)? = nil
    @State private var detailID: IDBox?
    @State private var planSel: V3.Slot?
    @State private var planNew = false
    @State private var month = Date()
    @State private var selected = Date()
    private let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.firstWeekday = 2; c.locale = Locale(identifier: "fr_FR"); return c }()
    static func key(_ date: Date) -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date) }
    static func color(_ k: String) -> Color { k == "run" ? .blue : k == "bike" ? V3C.green : V3C.accent }

    var days: [Date?] {
        guard let start = cal.date(from: cal.dateComponents([.year, .month], from: month)),
              let range = cal.range(of: .day, in: .month, for: start) else { return [] }
        let lead = (cal.component(.weekday, from: start) + 5) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: start) }
    }
    var monthTitle: String { let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "LLLL yyyy"; return f.string(from: month).capitalized }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(monthTitle).font(.title2.weight(.bold)).contentTransition(.numericText()).accessibilityAddTraits(.isHeader)
                Spacer()
                // Un retour direct, seulement quand on s'est éloigné.
                if !cal.isDate(month, equalTo: Date(), toGranularity: .month) {
                    Button("Aujourd'hui") { Haptic.select(); withAnimation(V3Motion.pass) { month = Date(); selected = Date() } }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(minHeight: 44).transition(.opacity)
                }
                V3RoundButton(symbol: "chevron.left", tint: V3C.ink) { shift(-1) }.accessibilityLabel("Mois précédent")
                V3RoundButton(symbol: "chevron.right", tint: V3C.ink) { shift(1) }.accessibilityLabel("Mois suivant")
            }
            VStack(spacing: 8) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                    ForEach(["L", "M", "M", "J", "V", "S", "D"].indices, id: \.self) { i in
                        Text(["L", "M", "M", "J", "V", "S", "D"][i]).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        if let day { cell(day) } else { Color.clear.frame(height: 46) }
                    }
                }.id(monthTitle).transition(.opacity)
                HStack(spacing: 16) {
                    legend(V3C.accent, "Muscu"); if d.hasRun { legend(.blue, "Course") }; if d.hasBike { legend(V3C.green, "Vélo") }
                }.font(.caption).foregroundStyle(.secondary).padding(.top, 4)
            }.padding(12).v3Card()
            dayDetail
            monthSummary
        }
        .sheet(item: $detailID) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
        .sheet(item: $planSel) { p in V3PlanSheet(item: p, edit: push == nil ? nil : { id in push?(.modelEdit(id)) }) }
        .sheet(isPresented: $planNew) { V3PlanNew(date: selected) }
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { g in if abs(g.translation.width) > 60 && abs(g.translation.width) > abs(g.translation.height) * 1.5 { shift(g.translation.width < 0 ? 1 : -1) } })
    }
    func legend(_ c: Color, _ t: String) -> some View { HStack(spacing: 5) { Circle().fill(c).frame(width: 8, height: 8); Text(t) } }
    func shift(_ n: Int) { withAnimation(V3Motion.pass) { month = cal.date(byAdding: .month, value: n, to: month) ?? month } }
    func cell(_ day: Date) -> some View {
        let info = d.cal[Self.key(day)]
        let isToday = cal.isDateInToday(day), isSel = cal.isDate(day, inSameDayAs: selected)
        let kinds = Array(Set(info?.k ?? [])).sorted()
        let planned = !(info?.p.isEmpty ?? true)
        return Button { Haptic.select(); withAnimation(V3Motion.touch) { selected = day } } label: {
            VStack(spacing: 3) {
                Text("\(cal.component(.day, from: day))").font(.system(size: 16, weight: isToday || isSel ? .bold : .medium))
                HStack(spacing: 2) {
                    ForEach(kinds, id: \.self) { Circle().fill(Self.color($0)).frame(width: 6, height: 6) }
                    if kinds.isEmpty && planned { Circle().stroke(Color.secondary, lineWidth: 1).frame(width: 6, height: 6) }
                }.frame(height: 6)
            }
            .frame(maxWidth: .infinity).frame(height: 46)
            .background { if isSel { Circle().fill(V3C.accent).frame(width: 44, height: 44) } else if isToday { Circle().stroke(V3C.accent, lineWidth: 2).frame(width: 42, height: 42) } }
            .foregroundStyle(isSel ? Color.white : V3C.ink).contentShape(Rectangle())
        }.buttonStyle(.plain)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))) + (kinds.isEmpty ? planned ? ", séance prévue" : "" : ", entraînement fait"))
        .accessibilityAddTraits(isSel ? .isSelected : [])
    }
    var dayDetail: some View {
        let info = d.cal[Self.key(selected)]
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "EEEE d MMMM"
        return VStack(alignment: .leading, spacing: 8) {
            V3Header(f.string(from: selected))
            V3Group {
                ForEach(Array((info?.n ?? []).enumerated()), id: \.offset) { i, n in
                    if i > 0 { V3Divider(inset: 62) }
                    let id = (info?.i ?? []).count > i ? info!.i![i] : ""
                    let sub = (info?.s ?? []).count > i ? info!.s![i] : ""
                    Button { if !id.isEmpty { Haptic.select(); detailID = IDBox(id: id) } } label: {
                        V3Row(leading: V3Badge(Fmt.emoji(info?.k[i] ?? "gym")), title: n, subtitle: sub.isEmpty ? "Faite" : "Faite · " + sub, chevron: !id.isEmpty)
                    }.buttonStyle(V3PressStyle()).disabled(id.isEmpty)
                }
                ForEach(Array((info?.pp ?? []).enumerated()), id: \.offset) { i, p in
                    if i > 0 || !(info?.n.isEmpty ?? true) { V3Divider(inset: 62) }
                    Button { Haptic.select(); planSel = p } label: {
                        V3Row(leading: V3Badge(Fmt.emoji(p.kind)), title: p.name, subtitle: (p.done ? "Faite" : "Prévue") + (p.moment.isEmpty ? "" : " · " + p.moment.lowercased()))
                    }.buttonStyle(V3PressStyle())
                    .contextMenu {
                        if !p.sid.isEmpty && !p.done { Button { Haptic.hit(.medium); PhoneUI.shared.command("start", p.sid) } label: { Label("Commencer maintenant", systemImage: "play.fill") } }
                        Button { planSel = p } label: { Label("Voir la séance", systemImage: "list.bullet") }
                    }
                }
                if !(info?.n.isEmpty ?? true) || !(info?.pp ?? []).isEmpty { V3Divider(inset: 62) }
                Button { planNew = true } label: {
                    V3Row(leading: Image(systemName: "plus").font(.title3).foregroundStyle(V3C.accentSoft).frame(width: 34), title: "Planifier une séance")
                }.buttonStyle(V3PressStyle())
            }
        }
    }
    var monthSummary: some View {
        let prefix = String(Self.key(month).prefix(7))
        let entries = d.cal.filter { $0.key.hasPrefix(prefix) }.flatMap { $0.value.k }
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "LLLL"
        return VStack(alignment: .leading, spacing: 8) {
            V3Header("Bilan de \(f.string(from: month))")
            HStack(spacing: 10) {
                Button { goPerf?(0) } label: { V3Tile(emoji: "🏋️", value: "\(entries.filter { $0 == "gym" }.count)", label: "muscu") }.buttonStyle(V3PressStyle())
                if d.hasRun { Button { goPerf?(1) } label: { V3Tile(emoji: "🏃", value: "\(entries.filter { $0 == "run" }.count)", label: "courses") }.buttonStyle(V3PressStyle()) }
                if d.hasBike { Button { goPerf?(2) } label: { V3Tile(emoji: "🚴", value: "\(entries.filter { $0 == "bike" }.count)", label: "sorties vélo") }.buttonStyle(V3PressStyle()) }
            }.disabled(goPerf == nil)
        }
    }
}

// MARK: - Performances

struct V3PerfPage: View {
    let d: V3
    @State private var seg = 0
    var body: some View {
        V3Page(title: "Performances") {
            let kinds = ["gym"] + (d.hasRun ? ["run"] : []) + (d.hasBike ? ["bike"] : [])
            if kinds.count > 1 { V3Segment(options: kinds.map { $0 == "gym" ? "Muscu" : $0 == "run" ? "Course" : "Vélo" }, selected: $seg) }
            let k = kinds[min(seg, kinds.count - 1)]
            if k == "gym" { gym } else { cardio(k == "run" ? d.perf.run : d.perf.bike, run: k == "run") }
        }
    }
    @ViewBuilder var gym: some View {
        let g = d.perf.gym
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            V3Tile(emoji: "🏋️", value: "\(g.count)", label: "séances au total")
            V3Tile(emoji: "💪", value: Fmt.tons(Int(g.tons)), label: "soulevées")
            V3Tile(emoji: "🏆", value: "\(g.records)", label: "records battus")
            V3Tile(emoji: "⏱️", value: "\(g.avg) min", label: "par séance")
        }
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text("Séances par semaine").font(.headline); Spacer(); Text("12 semaines").font(.footnote).foregroundStyle(.secondary) }
            V3Bars(values: g.weeks, fmt: { "\(Int($0))" })
        }.padding(16).v3Card()
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text("Kilos soulevés par mois").font(.headline); Spacer(); Text(Fmt.tons(Int(g.months.last?.t ?? 0))).v3Rounded(15).foregroundStyle(V3C.accentSoft) }
            V3Bars(values: g.months.map(\.t), labels: g.months.map(\.m), fmt: { $0 >= 1000 ? Fmt.num($0 / 1000) : Fmt.num($0, 0) })
        }.padding(16).v3Card()
        if !g.e1.isEmpty {
            V3Header("1RM estimés")
            V3Group {
                ForEach(Array(g.e1.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { V3Divider(inset: 62) }
                    HStack(spacing: 12) {
                        V3Badge("🏋️")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.n).font(.callout.weight(.semibold)).lineLimit(1)
                            Text("Record \(Fmt.num(r.kg)) kg × \(r.r)").font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(Fmt.num(r.e1)) kg").v3Rounded(17)
                    }.padding(.horizontal, 16).frame(minHeight: 56)
                }
            }
        }
        if !g.ex.isEmpty {
            V3Header("Par exercice")
            V3Group {
                ForEach(Array(g.ex.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { V3Divider(inset: 16) }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.n).font(.callout.weight(.semibold)).lineLimit(1)
                            if !e.rec.isEmpty { Text("Record \(e.rec)").font(.footnote).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        if e.hist.count > 1 {
                            Chart(Array(e.hist.enumerated()), id: \.offset) { j, v in
                                LineMark(x: .value("s", j), y: .value("kg", v)).foregroundStyle(V3C.accent).interpolationMethod(.monotone)
                            }.chartXAxis(.hidden).chartYAxis(.hidden).chartYScale(domain: .automatic(includesZero: false)).frame(width: 70, height: 28)
                        }
                    }.padding(.horizontal, 16).frame(minHeight: 56)
                }
            }
        }
    }
    @ViewBuilder func cardio(_ c: V3.CardioPerf, run: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            V3Tile(emoji: run ? "🏃" : "🚴", value: "\(c.count)", label: run ? "courses" : "sorties")
            V3Tile(emoji: "📏", value: Fmt.num(c.km, run ? 1 : 0), unit: " km", label: "au total")
            V3Tile(emoji: "🏁", value: Fmt.num(c.longest, run ? 1 : 0), unit: " km", label: "la plus longue")
            if run { V3Tile(emoji: "⚡️", value: paceText(c.pace ?? 0), unit: " /km", label: "meilleure allure") }
            else { V3Tile(emoji: "📈", value: Fmt.num(c.count > 0 ? c.km / Double(c.count) : 0, 0), unit: " km", label: "en moyenne") }
        }
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text("Kilomètres par semaine").font(.headline); Spacer(); Text("12 semaines").font(.footnote).foregroundStyle(.secondary) }
            V3Bars(values: c.weeks, fmt: { Fmt.num($0, 0) })
        }.padding(16).v3Card()
    }
    func paceText(_ s: Double) -> String { s <= 0 ? "—" : "\(Int(s) / 60):\(String(format: "%02d", Int(s) % 60))" }
}

// MARK: - Succès

struct V3Medal: View {
    let b: V3.Badge
    var size: CGFloat = 74
    var colors: [Color] {
        if b.won <= 0 { return [Color(white: 0.3), Color(white: 0.16)] }
        switch b.t {
        case 1: return [Color(red: 1, green: 0.84, blue: 0.69), Color(red: 0.79, green: 0.51, blue: 0.29), Color(red: 0.48, green: 0.29, blue: 0.13)]
        case 2: return [.white, Color(red: 0.73, green: 0.75, blue: 0.78), Color(red: 0.43, green: 0.45, blue: 0.49)]
        case 3: return [Color(red: 1, green: 0.91, blue: 0.66), Color(red: 0.85, green: 0.65, blue: 0.18), Color(red: 0.54, green: 0.38, blue: 0.07)]
        default: return [Color(red: 0.85, green: 0.95, blue: 1), Color(red: 0.45, green: 0.75, blue: 0.95), Color(red: 0.2, green: 0.35, blue: 0.6)]
        }
    }
    var body: some View {
        V3Glyph(b.i, size: size * 0.42, tint: b.won > 0 ? Color.black.opacity(0.7) : .white)
            .frame(width: size, height: size)
            .background(Circle().fill(RadialGradient(colors: colors, center: UnitPoint(x: 0.35, y: 0.3), startRadius: 1, endRadius: size * 0.75)))
            .overlay(Circle().stroke(V3C.ink.opacity(0.35), lineWidth: 1).padding(2))
            .shadow(color: .black.opacity(0.4), radius: 8, y: 5)
            .grayscale(b.won > 0 ? 0 : 1).opacity(b.won > 0 ? 1 : 0.55)
    }
}

struct V3BadgesPage: View {
    let d: V3
    @State private var picked: V3.Badge?
    var body: some View {
        let list = d.badges.list, won = list.filter { $0.won > 0 }.count
        let fams = list.reduce(into: [String]()) { if !$0.contains($1.f) { $0.append($1.f) } }
        V3Page(title: "Succès") {
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(V3C.track, lineWidth: 8)
                    Circle().trim(from: 0, to: list.isEmpty ? 0 : Double(won) / Double(list.count)).stroke(V3C.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
                }.frame(width: 64, height: 64)
                VStack(alignment: .leading) {
                    Text("\(won) sur \(list.count)").v3Rounded(26, .bold)
                    Text("succès débloqués · \(fams.count) familles").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }.padding(16).v3Card()
            if let c = d.badges.ch {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Défi de \(c.month) · encore \(c.left) jour\(c.left > 1 ? "s" : "")").font(.footnote.weight(.semibold)).foregroundStyle(.orange)
                    Text(symbol: "target", "\(c.n)").font(.title3.weight(.bold))
                    ProgressView(value: min(c.v, c.g), total: max(c.g, 1)).tint(V3C.accent)
                    Text("\(Fmt.num(min(c.v, c.g)))\(c.u) sur \(Fmt.num(c.g))\(c.u)\(c.done ? " · réussi !" : "")").v3Rounded(13, .medium).foregroundStyle(.secondary)
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [V3C.accent.opacity(0.25), V3C.card], startPoint: .topLeading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
            ForEach(fams, id: \.self) { f in
                V3Header(f)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 18) {
                    ForEach(list.filter { $0.f == f }) { b in
                        Button { picked = b } label: {
                            VStack(spacing: 6) {
                                V3Medal(b: b)
                                Text(b.n).font(.footnote.weight(.semibold)).multilineTextAlignment(.center).lineLimit(2).foregroundStyle(V3C.ink)
                                if b.won <= 0 { ProgressView(value: b.prog).tint(V3C.accent).frame(width: 56) }
                            }
                        }.buttonStyle(V3PressStyle())
                    }
                }.padding(.vertical, 16).padding(.horizontal, 8).v3Card()
            }
        }
        .sheet(item: $picked) { b in
            VStack(spacing: 12) {
                V3Medal(b: b, size: 110).v3Cheer().padding(.top, 24)
                Text(b.n).font(.title2.weight(.bold))
                Text(b.d).multilineTextAlignment(.center).foregroundStyle(.secondary)
                if b.won > 0 {
                    Text("Obtenu le \(Date(timeIntervalSince1970: b.won / 1000).formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "fr_FR"))))").font(.footnote).foregroundStyle(V3C.accentSoft)
                } else { ProgressView(value: b.prog).tint(V3C.accent).frame(width: 160); Text("\(Int(b.prog * 100)) %").v3Rounded(13).foregroundStyle(.secondary) }
                Spacer()
            }.padding(.horizontal, 24).presentationDetents([.height(340)]).presentationDragIndicator(.visible).preferredColorScheme(V3C.scheme)
        }
    }
}

// MARK: - Réglages

struct V3SettingsPage: View {
    let d: V3
    let open: (String) -> Void
    @ObservedObject private var pro = Premium.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var pace = 0
    @State private var fcmax = 190
    @State private var ftp = 0
    @State private var perWeek = 3
    @State private var exRest = 90
    @State private var sports: Set<String> = ["gym", "run", "bike"]
    @State private var loaded = false
    func set(_ k: String, _ v: Int) { Haptic.select(); ui.command("setpref", String(v), extra: ["key": k]) }
    func paceText(_ s: Int) -> String { s <= 0 ? "—" : "\(s / 60):\(String(format: "%02d", s % 60)) /km" }
    func restText(_ s: Int) -> String { s >= 60 ? "\(s / 60) min\(s % 60 > 0 ? " \(s % 60)" : "")" : "\(s) s" }
    func stepRow(_ symbol: String, _ title: String, _ value: String, _ minus: @escaping () -> Void, _ plus: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
            VStack(alignment: .leading, spacing: 0) { Text(title).font(.callout); Text(value).v3Rounded(15).foregroundStyle(.secondary) }
            Spacer()
            V3RoundButton(symbol: "minus", size: 34, action: minus)
            V3RoundButton(symbol: "plus", size: 34, action: plus)
        }.padding(.horizontal, 16).frame(minHeight: 58)
    }
    var sportsRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "figure.strengthtraining.traditional").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
            Text("Sports").font(.callout)
            Spacer()
            ForEach([("gym", "🏋️"), ("run", "🏃"), ("bike", "🚴")], id: \.0) { k in
                Button {
                    if k.0 == "gym" { return }; if sports.contains(k.0) { sports.remove(k.0) } else { sports.insert(k.0) }; sports.insert("gym")
                    ui.command("setpref", ["gym", "run", "bike"].filter { sports.contains($0) }.joined(separator: ","), extra: ["key": "sports"])
                } label: {
                    V3Glyph(k.1, size: 17, tint: sports.contains(k.0) ? V3C.accentSoft : .secondary).frame(width: 44, height: 44)
                        .background(Circle().fill(sports.contains(k.0) ? V3C.accent.opacity(0.35) : V3C.fill))
                        .overlay(Circle().stroke(sports.contains(k.0) ? V3C.accent : .clear, lineWidth: 1.5))
                }.buttonStyle(.plain)
            }
        }.padding(.horizontal, 16).frame(minHeight: 58)
    }
    func row(_ symbol: String, _ title: String, _ value: String = "", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                Text(title).font(.body).foregroundStyle(V3C.ink)
                Spacer()
                if !value.isEmpty { Text(value).foregroundStyle(.secondary).lineLimit(1) }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle())
    }
    var body: some View {
        V3Page(title: "Réglages") {
            NavigationLink(value: V3Route.account) {
                HStack(spacing: 14) {
                    V3Avatar(name: d.user.name, size: 54)
                    VStack(alignment: .leading) { Text(d.user.name).font(.title3.weight(.semibold)); Text("Compte, synchro, mes données").font(.subheadline).foregroundStyle(.secondary) }
                    Spacer(); Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }.padding(16).v3Card().foregroundStyle(V3C.ink)
            }.buttonStyle(V3PressStyle())
            NavigationLink(value: V3Route.premium) {
                V3Row(leading: V3StarShape().fill(V3Gold.ink).frame(width: 20, height: 20).frame(width: 32, height: 32).background(V3Gold.fill, in: RoundedRectangle(cornerRadius: 9)),
                      title: AppMode.free ? "Tout est inclus" : "Premium", subtitle: AppMode.solo ? "Coach, alimentation et thèmes" : AppMode.free ? "Tu fais partie des premiers" : pro.gift ? "Offert, à vie" : pro.active || pro.granted ? "Actif" : "Coach, alimentation avancée et thèmes exclusifs")
            }.buttonStyle(V3PressStyle()).v3Card()
            if !AppMode.solo { V3Group {
                NavigationLink(value: V3Route.feedback) { V3Row(leading: Image(systemName: "exclamationmark.bubble").font(.system(size: 19)).foregroundStyle(V3C.accentSoft).frame(width: 32), title: "Signaler un problème", subtitle: "Un bug, une idée, une remarque") }.buttonStyle(V3PressStyle())
                if d.user.admin == true { V3Divider(inset: 62); NavigationLink(value: V3Route.feedbacks) { V3Row(leading: Image(systemName: "tray.full").font(.system(size: 18)).foregroundStyle(V3C.accentSoft).frame(width: 32), title: "Messages reçus", subtitle: "Toi seul les vois") }.buttonStyle(V3PressStyle()) }
            } }
            V3Header("Profil sportif")
            V3Group {
                sportsRow; V3Divider(inset: 58)
                stepRow("figure.run", "Objectif d'allure", paceText(pace), { pace = max(150, pace - 5); set("goalPace", pace) }, { pace = min(600, pace + 5); set("goalPace", pace) }); V3Divider(inset: 58)
                stepRow("heart", "FC max", "\(fcmax)", { fcmax = max(121, fcmax - 1); set("fcmax", fcmax) }, { fcmax = min(229, fcmax + 1); set("fcmax", fcmax) })
                if sports.contains("bike") { V3Divider(inset: 58)
                    stepRow("bolt", "FTP (vélo)", ftp > 0 ? "\(ftp) W" : "À régler", { ftp = ftp > 0 ? max(80, ftp - 5) : 200; set("ftp", ftp) }, { ftp = ftp > 0 ? min(600, ftp + 5) : 200; set("ftp", ftp) })
                }
            }
            V3Header("Séances")
            V3Group {
                stepRow("flame", "Séances par semaine", "\(perWeek)", { perWeek = max(1, perWeek - 1); set("goal", perWeek) }, { perWeek = min(14, perWeek + 1); set("goal", perWeek) }); V3Divider(inset: 58)
                stepRow("timer", "Repos entre exercices", restText(exRest), { exRest = max(15, exRest - 15); set("exRest", exRest) }, { exRest = min(600, exRest + 15); set("exRest", exRest) })
            }
            V3Header("iPhone et montre")
            V3Group {
                V3HapticToggle(); V3Divider(inset: 58)
                row("heart.fill", "Apple Santé et rappels") { ui.openSettings = true }; V3Divider(inset: 58)
                row("bell", "Notifications") { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) } }; V3Divider(inset: 58)
                NavigationLink(value: V3Route.appearance) {
                    HStack(spacing: 14) {
                        Image(systemName: "paintpalette").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                        Text("Apparence").font(.body).foregroundStyle(V3C.ink)
                        Spacer()
                        Text(V3C.palette.name + (V3C.light ? " · clair" : "")).foregroundStyle(.secondary).lineLimit(1)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle())
            }
            V3Header("Rappels")
            V3RemindersCard(initial: d.settings.rem ?? V3.Rem())
            V3Group { V3FuelLink() }
            V3Header("Données")
            V3Group {
                NavigationLink(value: V3Route.backup) {
                    HStack(spacing: 14) {
                        Image(systemName: "externaldrive").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                        Text("Sauvegarde et import").font(.body).foregroundStyle(V3C.ink)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle())
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            let st = d.settings
            fcmax = st.fcmax > 0 ? st.fcmax : 190; ftp = st.ftp; perWeek = st.perWeek; exRest = st.exRest
            let p = st.pace.split(separator: ":").compactMap { Int($0) }; pace = p.count == 2 ? p[0] * 60 + p[1] : 0
            let names = st.sports.lowercased()
            sports = Set([names.contains("muscu") ? "gym" : nil, names.contains("course") ? "run" : nil, names.contains("vélo") ? "bike" : nil].compactMap { $0 })
            if sports.isEmpty { sports = ["gym", "run", "bike"] }
        }
    }
}

// MARK: - Charge max

struct V3ChargeMaxPage: View {
    let d: V3
    @State private var kg: Double = 100
    @State private var reps = 5
    @State private var pick: String = ""
    private var rec: V3.Rec? { d.records.first { $0.id == pick } }
    private var eq: String { rec?.eq ?? "B" }
    private var e1: Double { reps <= 1 ? kg : kg * (1 + Double(reps) / 30) }
    func r25(_ x: Double) -> Double { (x / 2.5).rounded() * 2.5 }
    var plates: [Double] {
        var side = max(0, (ceil(e1 / 2.5) * 2.5 - 20) / 2), out: [Double] = []
        for p in [25, 20, 15, 10, 5, 2.5, 1.25] { while side >= p - 0.001 { out.append(p); side -= p } }
        return out
    }
    func plateColor(_ p: Double) -> Color {
        switch p { case 25: return .red; case 20: return .blue; case 15: return .yellow; case 10: return V3C.green; case 5: return .white; case 2.5: return Color(white: 0.25); default: return Color(white: 0.7) }
    }
    var body: some View {
        V3Page(title: "Charge max") {
            Menu {
                Button("Barre libre (sans exercice)") { pick = "" }
                ForEach(d.records) { r in Button(r.n) { pick = r.id; kg = r.kg; reps = r.r } }
            } label: {
                HStack { V3Badge("🏋️"); VStack(alignment: .leading) { Text(rec?.n ?? "Barre libre").font(.headline).foregroundStyle(V3C.ink).lineLimit(1); Text("Changer d'exercice").font(.footnote).foregroundStyle(.secondary) }; Spacer(); Image(systemName: "chevron.up.chevron.down").foregroundStyle(.secondary) }
                    .padding(16).v3Card()
            }
            VStack(spacing: 10) {
                Text("Charge soulevée").font(.footnote).foregroundStyle(.secondary)
                HStack(spacing: 18) {
                    V3RoundButton(symbol: "minus") { kg = max(0, kg - 2.5); Haptic.select() }
                    (Text(Fmt.num(kg)).font(.system(size: 52, weight: .bold, design: .rounded)) + Text(" kg").font(.title3).foregroundColor(.secondary)).monospacedDigit()
                    V3RoundButton(symbol: "plus") { kg += 2.5; Haptic.select() }
                }
                Text("Répétitions faites").font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(40), spacing: 7), count: 6), spacing: 7) {
                    ForEach(1...12, id: \.self) { r in
                        Button { withAnimation(V3Motion.touch) { reps = r }; Haptic.select() } label: {
                            Text("\(r)").v3Rounded(15).frame(width: 40, height: 40).background(Circle().fill(r == reps ? V3C.accent : V3C.fill)).foregroundStyle(r == reps ? Color.white : V3C.ink)
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(16).frame(maxWidth: .infinity).v3Card()
            VStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline) { Text("Ton 1RM estimé").font(.headline); Spacer(); Text("\(Fmt.num(r25(e1))) kg").v3Rounded(30, .bold) }
                if eq == "B" || eq == "S" {
                    barbell
                    Text("Barre 20 kg · de chaque côté : \(plates.map { Fmt.num($0, 2) }.joined(separator: " + "))").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                } else if eq == "H" || eq == "K" {
                    Text("Environ \(Fmt.num((e1 / 2).rounded() * 2, 0)) kg par \(eq == "H" ? "haltère" : "kettlebell").").font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text("Mets la goupille au plus près de \(Fmt.num((e1 / 5).rounded() * 5, 0)) kg.").font(.footnote).foregroundStyle(.secondary)
                }
            }.padding(16).background(LinearGradient(colors: [V3C.accent.opacity(0.22), V3C.card], startPoint: .topLeading, endPoint: .center), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            V3Header("Tes charges de travail")
            V3Group {
                ForEach(Array([(90, "Force · 3 à 5 rép."), (80, "Hypertrophie · 8 à 10 rép."), (70, "Endurance · 12 à 15 rép.")].enumerated()), id: \.offset) { i, p in
                    if i > 0 { V3Divider() }
                    HStack { Text("\(p.0) %").v3Rounded(15).foregroundStyle(.secondary).frame(width: 48, alignment: .leading); Text(p.1).font(.subheadline.weight(.semibold)); Spacer(); Text("\(Fmt.num(r25(e1 * Double(p.0) / 100))) kg").v3Rounded(17) }
                        .padding(.horizontal, 16).frame(minHeight: 48)
                }
            }
        }
    }
    var barbell: some View {
        HStack(spacing: 2) {
            Capsule().fill(Color.gray).frame(width: 20, height: 8)
            ForEach(Array(plates.reversed().enumerated()), id: \.offset) { _, p in plate(p) }
            Rectangle().fill(Color(white: 0.4)).frame(width: 6, height: 16)
            Capsule().fill(Color.gray).frame(height: 8)
            Rectangle().fill(Color(white: 0.4)).frame(width: 6, height: 16)
            ForEach(Array(plates.enumerated()), id: \.offset) { _, p in plate(p) }
            Capsule().fill(Color.gray).frame(width: 20, height: 8)
        }.frame(height: 70).animation(V3Motion.pass, value: plates)
    }
    func plate(_ p: Double) -> some View {
        RoundedRectangle(cornerRadius: 3).fill(plateColor(p)).frame(width: p >= 10 ? 12 : 8, height: CGFloat(30 + min(p, 25) * 1.6))
    }
}

// MARK: - Chronos

final class ChronoEngine: ObservableObject {
    struct Phase { let name: String; let seconds: Int; let work: Bool }
    @Published var phases: [Phase] = []
    @Published var start: Date?
    @Published var pausedAt: TimeInterval?
    var countUp = false
    func elapsed(_ now: Date) -> TimeInterval { if let p = pausedAt { return p }; guard let s = start else { return 0 }; return now.timeIntervalSince(s) }
    func current(_ now: Date) -> (index: Int, left: Double, total: Double) {
        var t = elapsed(now)
        for (i, p) in phases.enumerated() { if t < Double(p.seconds) { return (i, Double(p.seconds) - t, Double(p.seconds)) }; t -= Double(p.seconds) }
        return (phases.count, 0, 1)
    }
}

struct V3ChronosPage: View {
    @StateObject private var e = ChronoEngine()
    @Namespace private var glass
    @State private var mode = 0
    @State private var reps = 6
    @State private var work = 268
    @State private var rest = 120
    @State private var minutes = 12
    @State private var lastIndex = -1
    let modes = ["Intervalles", "Tabata", "EMOM", "AMRAP", "For time"]
    func build() {
        e.countUp = mode == 4
        switch mode {
        case 0: e.phases = (0..<reps).flatMap { i in [ChronoEngine.Phase(name: "Effort \(i + 1)/\(reps)", seconds: work, work: true)] + (i < reps - 1 ? [ChronoEngine.Phase(name: "Récup", seconds: rest, work: false)] : []) }
        case 1: e.phases = (0..<8).flatMap { i in [ChronoEngine.Phase(name: "Effort \(i + 1)/8", seconds: 20, work: true), ChronoEngine.Phase(name: "Récup", seconds: 10, work: false)] }
        case 2: e.phases = (0..<minutes).map { ChronoEngine.Phase(name: "Minute \($0 + 1)/\(minutes)", seconds: 60, work: true) }
        case 3: e.phases = [ChronoEngine.Phase(name: "AMRAP", seconds: minutes * 60, work: true)]
        default: e.phases = [ChronoEngine.Phase(name: "Chrono", seconds: 99 * 60, work: true)]
        }
    }
    func mmss(_ s: Double) -> String { let v = Int(s.rounded(.up)); return "\(v / 60):\(String(format: "%02d", v % 60))" }
    var body: some View {
        V3Page(title: "Chronos") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(modes.indices, id: \.self) { i in
                        Button { Haptic.select(); withAnimation(V3Motion.touch) { mode = i; e.start = nil; e.pausedAt = nil } } label: {
                            Text(modes[i]).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36)
                                .background(Capsule().fill(i == mode ? V3C.accent : V3C.fill)).foregroundStyle(i == mode ? Color.white : V3C.ink)
                        }.buttonStyle(.plain)
                    }
                }
            }
            TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
                let c = e.current(ctx.date)
                let running = e.start != nil
                let label = !running ? "PRÊT" : c.index >= e.phases.count ? "TERMINÉ" : e.phases[c.index].name.uppercased()
                let shown = !running ? Double(mode == 0 ? work : mode == 1 ? 20 : mode == 2 ? 60 : mode == 3 ? minutes * 60 : 0) : (e.countUp ? e.elapsed(ctx.date) : c.left)
                ZStack {
                    Circle().stroke(V3C.track, lineWidth: 12)
                    Circle().trim(from: 0, to: running && !e.countUp && c.index < e.phases.count ? c.left / c.total : 1)
                        .stroke(running && c.index < e.phases.count && !e.phases[c.index].work ? Color.cyan : V3C.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round)).rotationEffect(.degrees(-90))
                    VStack(spacing: 2) {
                        Text(label).font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(V3C.accentSoft)
                        Text(mmss(shown)).v3Rounded(60)
                    }
                }.frame(width: 230, height: 230).frame(maxWidth: .infinity)
                .onChange(of: c.index) { _, i in if running && i != lastIndex { lastIndex = i; Haptic.note(.warning) } }
            }
            if mode == 0 {
                V3Header("Modèles rapides")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach([("6 × 1000 m", 6, 268, 120), ("3 × 2 km", 3, 540, 180), ("10 × 400 m", 10, 100, 60), ("10 × 30/30", 10, 30, 30)], id: \.0) { p in
                            Button { Haptic.select(); reps = p.1; work = p.2; rest = p.3 } label: { Text(p.0).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 34).background(Capsule().fill(V3C.fill)).foregroundStyle(V3C.ink) }.buttonStyle(.plain)
                        }
                    }
                }
                V3Group {
                    stepper("Répétitions", "\(reps)", { reps = max(1, reps - 1) }, { reps += 1 }); V3Divider()
                    stepper("Effort", mmss(Double(work)), { work = max(5, work - 5) }, { work += 5 }); V3Divider()
                    stepper("Récupération", mmss(Double(rest)), { rest = max(0, rest - 5) }, { rest += 5 })
                }
            } else if mode == 2 || mode == 3 {
                V3Group { stepper("Durée", "\(minutes) min", { minutes = max(1, minutes - 1) }, { minutes += 1 }) }
            }
            V3GlassGroup(spacing: 10) { HStack(spacing: 10) {
                if e.start != nil {
                    Button { Haptic.hit(.medium); if e.pausedAt == nil { e.pausedAt = e.elapsed(Date()) } else { e.start = Date().addingTimeInterval(-(e.pausedAt ?? 0)); e.pausedAt = nil } } label: {
                        Text(e.pausedAt == nil ? "Pause" : "Reprendre").font(.headline).frame(maxWidth: .infinity).frame(height: 56)
                    }.buttonStyle(.plain).v3Glass(Capsule(), interactive: true).v3GlassID("a", glass)
                    Button { Haptic.hit(.medium); withAnimation(V3Motion.pass) { e.start = nil; e.pausedAt = nil; lastIndex = -1 } } label: { Text("Arrêter").font(.headline).frame(maxWidth: .infinity).frame(height: 56) }
                        .buttonStyle(.plain).v3Glass(Capsule(), tint: .red.opacity(0.4), interactive: true).v3GlassID("b", glass)
                } else {
                    Button { Haptic.hit(.heavy); build(); lastIndex = 0; withAnimation(V3Motion.pass) { e.start = Date() } } label: { Label("Démarrer", systemImage: "play.fill") }
                        .buttonStyle(V3PrimaryStyle()).v3GlassID("a", glass)
                }
            } }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
    func stepper(_ t: String, _ v: String, _ minus: @escaping () -> Void, _ plus: @escaping () -> Void) -> some View {
        HStack {
            Text(t).font(.body)
            Spacer()
            V3RoundButton(symbol: "minus", size: 36) { minus(); Haptic.select() }
            Text(v).v3Rounded(20).frame(width: 74)
            V3RoundButton(symbol: "plus", size: 36) { plus(); Haptic.select() }
        }.padding(.horizontal, 16).frame(minHeight: 58)
    }
}

// MARK: - Comparer

struct V3ComparePage: View {
    let d: V3
    let open: (String) -> Void
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var a = 0
    @State private var b = -1
    @State private var mode = 0
    @State private var split: CGFloat = 0.5
    func dateText(_ t: Double) -> String { Date(timeIntervalSince1970: t / 1000).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))) }
    func nearest<T>(_ list: [T], _ t: Double, _ time: (T) -> Double) -> T? { list.min { abs(time($0) - t) < abs(time($1) - t) } }
    var body: some View {
        let P = store.photos
        V3Page(title: "Comparer") {
            if P.count < 2 {
                Text(P.isEmpty ? "Chargement de tes photos…" : "Il faut au moins deux photos pour comparer.").foregroundStyle(.secondary)
                NavigationLink(value: V3Route.photos) { Label("Ajouter une photo", systemImage: "plus") }.buttonStyle(V3PrimaryStyle(height: 50))
            } else {
                let ia = min(a, P.count - 1), ib = b < 0 ? P.count - 1 : min(b, P.count - 1)
                V3Segment(options: ["Côte à côte", "Curseur"], selected: $mode)
                if mode == 0 {
                    HStack(spacing: 8) { photo(P, ia, sel: $a); photo(P, ib, sel: $b) }
                } else {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Image(uiImage: P[ib].image).resizable().scaledToFill().frame(width: g.size.width, height: 420).clipped()
                            Image(uiImage: P[ia].image).resizable().scaledToFill().frame(width: g.size.width, height: 420).clipped()
                                .mask(Rectangle().frame(width: g.size.width * split).frame(maxWidth: .infinity, alignment: .leading))
                            Rectangle().fill(.white).frame(width: 2).offset(x: g.size.width * split - 1)
                            Circle().fill(.white).frame(width: 28, height: 28).overlay(Image(systemName: "arrow.left.and.right").font(.caption.bold()).foregroundStyle(.black)).offset(x: g.size.width * split - 14)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .gesture(DragGesture(minimumDistance: 0).onChanged { v in split = min(1, max(0, v.location.x / g.size.width)) })
                    }.frame(height: 420)
                    HStack { Text(dateText(P[ia].t)); Spacer(); Text(dateText(P[ib].t)) }.font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
                deltas(P[ia].t, P[ib].t)
            }
        }
        .onAppear { ui.command("photos") }
    }
    func photo(_ P: [V3Store.Photo], _ i: Int, sel: Binding<Int>) -> some View {
        ZStack(alignment: .topLeading) {
            Image(uiImage: P[i].image).resizable().scaledToFill().frame(height: 330).frame(maxWidth: .infinity).clipped()
            Menu {
                ForEach(P.indices, id: \.self) { j in Button(dateText(P[j].t)) { sel.wrappedValue = j } }
            } label: { Text("\(dateText(P[i].t)) \(Image(systemName: "chevron.down"))").font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(height: 30).foregroundStyle(.white) }
                .v3Glass(Capsule()).padding(10)
        }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
    @ViewBuilder func deltas(_ t1: Double, _ t2: Double) -> some View {
        let w1 = nearest(d.body.weights, t1) { $0.t }, w2 = nearest(d.body.weights, t2) { $0.t }
        let m = d.body.meas.filter { $0.bras > 0 }
        let b1 = nearest(m, t1) { $0.t }, b2 = nearest(m, t2) { $0.t }
        let n = d.body.logs.filter { $0 > min(t1, t2) && $0 <= max(t1, t2) }.count
        V3Header("Entre ces deux photos")
        V3Group {
            if let w1, let w2 { line("⚖️", "Poids", w2.kg - w1.kg, "kg", lowerGood: true); V3Divider(inset: 62) }
            if let b1, let b2, b1.t != b2.t { line("💪", "Tour de bras", b2.bras - b1.bras, "cm", lowerGood: false); V3Divider(inset: 62) }
            V3Row(leading: V3Badge("🏋️"), title: "Séances", trailing: "\(n)", chevron: false)
        }
    }
    func line(_ e: String, _ t: String, _ v: Double, _ u: String, lowerGood: Bool) -> some View {
        HStack(spacing: 12) {
            V3Badge(e)
            Text(t).font(.body.weight(.semibold))
            Spacer()
            Text("\(v > 0 ? "+ " : v < 0 ? "− " : "")\(Fmt.num(abs(v))) \(u)").v3Rounded(17)
                .foregroundStyle(v == 0 ? .secondary : ((v < 0) == lowerGood ? V3C.green : .orange))
        }.padding(.horizontal, 16).frame(minHeight: 52)
    }
}

// MARK: - Éditeur de séance (aperçu natif, modification dans la vue web)

struct V3ModelPage: View {
    let d: V3
    let id: String
    let open: (String) -> Void
    @ObservedObject var ui = PhoneUI.shared
    @State private var planning = false
    var body: some View {
        let t = d.templates.first { $0.id == id }
        let m = d.models.first { $0.id == id }
        let ex = m?.ex ?? []
        V3Page(title: t?.name ?? "Séance") {
            HStack(spacing: 14) {
                BodyPair(muscles: t?.muscles ?? [], height: 100)
                VStack(alignment: .leading, spacing: 4) {
                    Text((t?.muscles ?? []).joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary)
                    Text("\(ex.count) exercices · \(ex.reduce(0) { $0 + $1.sets }) séries · ~\(t?.minutes ?? 0) min").v3Rounded(16)
                    if let last = m?.last, last > 0 {
                        Text("Dernière fois : \(Date(timeIntervalSince1970: last / 1000).formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))))").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }.padding(16).v3Card()
            V3Section("Exercices")
            V3Group {
                ForEach(Array(ex.enumerated()), id: \.offset) { i, e in
                    if i > 0 { V3Divider(inset: 72) }
                    HStack(spacing: 12) {
                        BodyPair(muscles: e.m, height: 40).frame(width: 46, height: 48).background(V3C.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.n).font(.callout.weight(.semibold)).lineLimit(2)
                            Text("\(e.sets) × \(e.reps) · repos \(e.rest >= 60 ? "\(e.rest / 60) min\(e.rest % 60 > 0 ? " \(e.rest % 60)" : "")" : "\(e.rest) s")\(e.ss ? " · superset" : "")").font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(.horizontal, 14).frame(minHeight: 64)
                }
            }
        }
        // Toujours sous le pouce, même au milieu d'une longue liste.
        .v3BottomBar(V3GlassGroup { HStack(spacing: 10) {
            Button { Haptic.select(); planning = true } label: {
                Label("Planifier", systemImage: "calendar").font(.headline).frame(maxWidth: .infinity).frame(height: 52)
            }.buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true)
            Button { Haptic.hit(.medium); ui.command("start", id) } label: { Label("Commencer", systemImage: "play.fill") }
                .buttonStyle(V3PrimaryStyle(height: 52))
        }.padding(.horizontal, 16).padding(.vertical, 8) })
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Modifier", value: V3Route.modelEdit(id))
            }
        }
        .sheet(isPresented: $planning) { V3PlanNew(sid: id) }
    }
}


// MARK: - Apparence

/// La couleur de l'app et le mode clair ou sombre. Tout se met à jour d'un coup.
struct V3AppearancePage: View {
    @AppStorage("v3Accent") private var accent = "orange"
    @AppStorage("v3Light") private var light = false
    var body: some View {
        V3Page(title: "Apparence") {
            V3Header("Thème")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(V3Palette.allCases.filter { !$0.premium }) { p in
                    Button { choose(p) } label: { V3ThemeTile(p: p, on: accent == p.rawValue) }.buttonStyle(V3PressStyle())
                }
            }
            V3PremiumThemes(current: accent, pick: choose)
            V3Header("Mode")
            HStack(spacing: 12) {
                mode(false, "Sombre", "moon.fill")
                mode(true, "Clair", "sun.max.fill")
            }
            V3Header("Aperçu")
            preview
            Text("Le thème s'applique partout : boutons, flamme, graphiques, fond, carte athlète et animation de lancement. L'écran de démarrage d'iOS, affiché une fraction de seconde, reste orange.")
                .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
    }
    func choose(_ p: V3Palette) {
        Haptic.hit(.medium)
        withAnimation(.easeInOut(duration: 0.3)) { accent = p.rawValue }
        DispatchQueue.main.async { PhoneWatchLink.shared.resend() }
    }
    func mode(_ v: Bool, _ t: String, _ icon: String) -> some View {
        let on = light == v
        return Button { Haptic.select(); withAnimation(.easeInOut(duration: 0.3)) { light = v } } label: {
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 12).fill(v ? Color(red: 0.965, green: 0.957, blue: 0.95) : Color(red: 0.05, green: 0.045, blue: 0.06))
                    .overlay(alignment: .topLeading) { Capsule().fill(V3C.accent).frame(width: 34, height: 8).padding(10) }
                    .overlay(alignment: .bottom) { RoundedRectangle(cornerRadius: 6).fill(v ? Color.white : Color(white: 0.16)).frame(height: 22).padding(8) }
                    .frame(height: 86)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.3), lineWidth: 0.5))
                Label(t, systemImage: icon).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink)
            }
            .padding(12).frame(maxWidth: .infinity).v3Card(22)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(on ? V3C.accent : .clear, lineWidth: 2))
        }.buttonStyle(V3PressStyle())
    }
    var preview: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Prévu aujourd'hui").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                    Text("Pecs A").font(.title2.weight(.bold)).foregroundStyle(V3C.ink)
                }
                Spacer()
                V3Flame(weeks: 4, base: 40)
            }
            Button {} label: { Label("Commencer", systemImage: "play.fill") }.buttonStyle(V3PrimaryStyle(height: 46)).allowsHitTesting(false)
        }.padding(16).v3Card()
    }
}


/// Rappels intelligents (notifications sur l'iPhone, même sans réseau).
struct V3RemindersCard: View {
    let initial: V3.Rem
    @ObservedObject var ui = PhoneUI.shared
    @State private var r = V3.Rem()
    @State private var loaded = false
    func row(_ icon: String, _ t: String, _ s: String, _ b: WritableKeyPath<V3.Rem, Bool>) -> some View {
        Toggle(isOn: Binding(get: { r[keyPath: b] }, set: { r[keyPath: b] = $0; save() })) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                VStack(alignment: .leading, spacing: 1) { Text(t).font(.callout); Text(s).font(.caption).foregroundStyle(.secondary) }
            }
        }.tint(V3C.accent).padding(.horizontal, 16).frame(minHeight: 58)
    }
    func save() {
        let d = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(r))) ?? [:]
        ui.command("setpref", "", extra: ["key": "rem", "rem": d])
    }
    /// Braize et Braize Solo partagent ces réglages : une seule des deux envoie les rappels.
    var source: some View {
        let here = AppMode.solo ? "solo" : "main"
        return Toggle(isOn: Binding(get: { (r.app ?? "main") == here }, set: { r.app = $0 ? here : (AppMode.solo ? "main" : "solo"); save() })) {
            HStack(spacing: 14) {
                Image(systemName: "iphone").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                VStack(alignment: .leading, spacing: 1) { Text("Envoyer depuis cette app").font(.callout); Text(AppMode.solo ? "Sinon, c'est Braize qui les envoie" : "Sinon, c'est Braize Solo qui les envoie").font(.caption).foregroundStyle(.secondary) }
            }
        }.tint(V3C.accent).padding(.horizontal, 16).frame(minHeight: 58)
    }
    var body: some View {
        V3Group {
            row("bell.badge", "1 h avant une séance prévue", "Le jour J, selon le moment choisi", \.before); V3Divider(inset: 58)
            row("moon.stars", "La veille au soir", "À 20 h, pour préparer ton sac", \.eve); V3Divider(inset: 58)
            row("flame", "Flamme en danger", "Samedi 10 h et dimanche 17 h si la semaine n'est pas validée", \.flame); V3Divider(inset: 58)
            row("figure.walk", "Après 4 jours sans sport", "Une relance à 18 h, sauf si une séance est déjà prévue", \.idle); V3Divider(inset: 58)
            row("scalemass", "Pesée du lundi", "À 8 h, au réveil", \.weigh)
            if AppMode.solo || r.app == "solo" { V3Divider(inset: 58); source }
        }
        .onAppear { if !loaded { r = initial; loaded = true } }
    }
}
