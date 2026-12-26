import SwiftUI

// MARK: - S'entraîner avec ses amis : répondre sur place, refaire une séance, se comparer, partager sa carte.

// MARK: Les commentaires d'une séance, les mêmes partout (carte du fil et page de la séance)

extension Social {
    func loadTalk(_ owner: String, _ id: String) async -> Bool {
        guard let d = try? await get(SActDetail.self, "/social/act/\(owner)/\(id)") else { return false }
        keep(owner, id, d.comments); return true
    }
    func keep(_ owner: String, _ id: String, _ l: [SComment]) {
        withAnimation(V3Motion.pass) { talks[owner + "/" + id] = l }
        if let i = feed.firstIndex(where: { $0.owner == owner && $0.id == id }), feed[i].comments != l.count { feed[i].comments = l.count }
    }
    func say(_ owner: String, _ id: String, _ txt: String, to c: SComment?) async throws {
        var b: [String: Any] = ["owner": owner, "id": id, "txt": txt]
        if let c { b["re"] = c.id }
        keep(owner, id, try await get(SReact.self, "/social/comment", "POST", b).comments)
        Haptic.hit(.light)
    }
    func rewrite(_ owner: String, _ id: String, _ c: SComment, _ txt: String) async throws {
        keep(owner, id, try await get(SReact.self, "/social/editcomment", "POST", ["owner": owner, "id": id, "cid": c.id, "txt": txt]).comments)
    }
    func unsay(_ owner: String, _ id: String, _ c: SComment) async throws {
        keep(owner, id, try await get(SReact.self, "/social/uncomment", "POST", ["owner": owner, "id": id, "cid": c.id]).comments)
    }
}

/// Chaque commentaire, suivi de ses réponses. Une réponse dont le commentaire a été effacé reste lisible, au premier niveau.
struct STalkList: View {
    let owner: String, id: String
    let me: String
    let comments: [SComment]
    let answer: (SComment) -> Void
    @ObservedObject private var s = Social.shared
    @State private var editing: SComment?
    @State private var editTxt = ""
    @State private var report: SReportTarget?
    @State private var error = ""
    private struct Row: Identifiable { let c: SComment, reply: Bool; var id: String { c.id } }
    private var rows: [Row] {
        let ids = Set(comments.map(\.id))
        func top(_ c: SComment) -> Bool { c.re.map { !ids.contains($0) } ?? true }
        var out: [Row] = []
        for c in comments where top(c) {
            out.append(Row(c: c, reply: false))
            for r in comments where r.re == c.id { out.append(Row(c: r, reply: true)) }
        }
        return out
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(rows) { r in row(r.c).padding(.leading, r.reply ? 42 : 0).transition(.opacity.combined(with: .offset(y: 12))) }
        }
        .sheet(item: $report) { SReportSheet(t: $0) }
        .alert("Commentaire refusé", isPresented: Binding(get: { !error.isEmpty }, set: { if !$0 { error = "" } })) { Button("OK", role: .cancel) {} } message: { Text(error) }
        .alert("Modifier le commentaire", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("Commentaire", text: $editTxt)
            Button("Annuler", role: .cancel) { editing = nil }
            Button("Enregistrer") {
                let t = editTxt.trimmingCharacters(in: .whitespacesAndNewlines)
                if let c = editing, !t.isEmpty, t != c.txt { run { try await s.rewrite(owner, id, c, t) } }
                editing = nil
            }
        }
    }
    private func run(_ f: @escaping @MainActor () async throws -> Void) {
        Task { @MainActor in do { try await f() } catch { self.error = error.localizedDescription } }
    }
    private func row(_ c: SComment) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if c.u == me { V3Avatar(name: c.name, size: 32) } else { SAvatar(name: c.name, size: 32, u: c.u) }
            VStack(alignment: .leading, spacing: 1) {
                Text(c.u == me ? "Toi" : c.name).font(.footnote.weight(.semibold))
                Text(c.txt).font(.subheadline).foregroundStyle(V3C.ink.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    Text(SFmt.ago(c.t) + (c.edited != nil ? " · modifié" : "")).foregroundStyle(.tertiary)
                    Button("Répondre") { Haptic.select(); answer(c) }.buttonStyle(.plain).fontWeight(.semibold).foregroundStyle(.secondary).frame(minHeight: 32).contentShape(Rectangle())
                }.font(.caption)
            }
            Spacer(minLength: 0)
            Menu {
                if c.u == me { Button { editTxt = c.txt; editing = c } label: { Label("Modifier", systemImage: "pencil") } }
                else { Button { report = SReportTarget(u: c.u, name: c.name, type: "comment", owner: owner, id: id, cid: c.id) } label: { Label("Signaler", systemImage: "flag") } }
                if c.u == me || owner == me { Button(role: .destructive) { run { try await s.unsay(owner, id, c) } } label: { Label("Supprimer", systemImage: "trash") } }
            } label: { Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold)).foregroundStyle(.secondary).frame(width: 36, height: 36).contentShape(Rectangle()) }
                .accessibilityLabel("Options du commentaire")
        }
    }
}

/// Écrire un commentaire, ou une réponse à quelqu'un.
struct STalkField: View {
    let owner: String, id: String
    @Binding var to: SComment?
    /// Sur la page d'une séance, le champ est en verre ; dans une carte du fil, il se fond dedans.
    var glass = false
    var focus: FocusState<Bool>.Binding
    /// Le clavier est parti sans rien laisser d'écrit.
    var idle: () -> Void = {}
    @State private var txt = ""
    @State private var sending = false
    @State private var error = ""
    private var ready: Bool { !txt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let to {
                HStack(spacing: 6) {
                    Text("Réponse à \(to.name)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Button { withAnimation(V3Motion.touch) { self.to = nil } } label: { Image(systemName: "xmark.circle.fill").font(.footnote).foregroundStyle(.tertiary).frame(width: 32, height: 28).contentShape(Rectangle()) }
                        .buttonStyle(.plain).accessibilityLabel("Ne plus répondre à \(to.name)")
                }.padding(.leading, 16).transition(.opacity)
            }
            HStack(alignment: .bottom, spacing: 8) {
                field
                if ready {
                    Button(action: send) {
                        Image(systemName: "arrow.up").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).frame(width: 46, height: 46).background(V3C.accent, in: Circle()).opacity(sending ? 0.5 : 1)
                    }.buttonStyle(V3PressStyle()).disabled(sending).accessibilityLabel("Envoyer").transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
        }
        .animation(V3Motion.touch, value: ready)
        .onChange(of: focus.wrappedValue) { _, on in if !on, !ready, !sending { idle() } }
        .alert("Commentaire refusé", isPresented: Binding(get: { !error.isEmpty }, set: { if !$0 { error = "" } })) { Button("OK", role: .cancel) {} } message: { Text(error) }
    }
    @ViewBuilder private var field: some View {
        let f = TextField(to == nil ? "Ajouter un commentaire" : "Ta réponse", text: $txt, axis: .vertical).lineLimit(1...4).focused(focus)
            .submitLabel(.send).onSubmit(send).padding(.horizontal, 16).padding(.vertical, 12)
        if glass { f.v3Glass(RoundedRectangle(cornerRadius: 24, style: .continuous), interactive: true) }
        else { f.background(V3C.fill, in: RoundedRectangle(cornerRadius: 24, style: .continuous)) }
    }
    private func send() {
        let t = txt.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty, !sending else { return }
        sending = true
        Task { @MainActor in
            do { try await Social.shared.say(owner, id, t, to: to); txt = ""; sending = false; withAnimation(V3Motion.touch) { to = nil }; if focus.wrappedValue { focus.wrappedValue = false } else { idle() } }
            catch { sending = false; self.error = error.localizedDescription }
        }
    }
}

/// Dépliés dans la carte du fil, sans changer de page.
struct SInlineTalk: View {
    let a: SAct
    let me: String
    @ObservedObject private var s = Social.shared
    @State private var to: SComment?
    @FocusState private var focus: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let l = s.talks[a.key], !l.isEmpty { STalkList(owner: a.owner, id: a.id, me: me, comments: l) { c in withAnimation(V3Motion.touch) { to = c }; focus = true } }
            STalkField(owner: a.owner, id: a.id, to: $to, focus: $focus)
        }
    }
}

/// Le bravo : le nombre roule, quelques étincelles partent. Le même sur la carte et sur la page.
struct SClap: View {
    let on: Bool, count: Int
    @State private var burst = 0
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: on ? "hands.clap.fill" : "hands.clap").contentTransition(.symbolEffect(.replace)).symbolEffect(.bounce, value: burst)
                .overlay { if burst > 0 { SSparks().id(burst) } }
            Text("\(count)").monospacedDigit().contentTransition(.numericText(value: Double(count)))
        }
        .font(.subheadline.weight(.semibold)).foregroundStyle(on ? V3C.accentSoft : V3C.ink)
        .animation(V3Motion.touch, value: count)
        .onChange(of: on) { _, o in if o { burst += 1 } }
    }
}
private struct SSparks: View {
    @State private var out = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack {
            if !reduce {
                ForEach(0..<9, id: \.self) { i in
                    let a = -Double.pi * (0.12 + Double(i) * 0.095), far = Double(30 + i * 17 % 22)
                    Circle().fill(Color(red: 1, green: 0.76, blue: 0.27)).frame(width: 5, height: 5).scaleEffect(out ? 0.5 : 1)
                        .offset(x: out ? cos(a) * far : 0, y: out ? sin(a) * far : 0).opacity(out ? 0 : 1)
                        .animation(.timingCurve(0.12, 0.7, 0.3, 1, duration: 0.8 + Double(i % 3) * 0.1), value: out)
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true).onAppear { out = true }
    }
}

// MARK: La carte du fil qui s'ouvre en grand

private struct V3CoverKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
extension EnvironmentValues {
    /// Referme la séance ouverte depuis le fil. Absent quand la page est poussée dans un onglet.
    var v3Cover: (() -> Void)? { get { self[V3CoverKey.self] } set { self[V3CoverKey.self] = newValue } }
}
struct SOpened: Identifiable { let owner, id: String; var key: String { owner + "/" + id } }

extension View {
    /// La carte d'où la séance s'ouvre.
    @ViewBuilder func sZoomFrom(_ key: String, _ ns: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) { matchedTransitionSource(id: key, in: ns) } else { self }
    }
    @ViewBuilder fileprivate func sZoomTo(_ key: String, _ ns: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) { navigationTransition(.zoom(sourceID: key, in: ns)) } else { self }
    }
}
/// iOS 26.0 et 26.1 gèrent mal cette ouverture, et iOS 17 ne la connaît pas : la page glisse alors comme les autres.
var sZooms: Bool {
    if #available(iOS 26.2, *) { return true }
    if #available(iOS 26.0, *) { return false }
    if #available(iOS 18.0, *) { return true }
    return false
}

struct SActCover: View {
    let a: SOpened
    let ns: Namespace.ID
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            V3RouteView(route: .socAct(a.owner, a.id), open: { _ in })
                .toolbar { ToolbarItem(placement: .topBarLeading) { Button { dismiss() } label: { Image(systemName: "chevron.down") }.accessibilityLabel("Fermer la séance") } }
                .navigationDestination(for: V3Route.self) { V3RouteView(route: $0, open: { _ in }) }
        }
        .environment(\.v3Zoom, nil).environment(\.v3Cover, { dismiss() })
        .foregroundStyle(V3C.ink).tint(V3C.accentSoft).preferredColorScheme(V3C.scheme)
        .sZoomTo(a.key, ns)
    }
}

// MARK: Refaire la séance d'un ami

struct AmiRow: Decodable { let id, n: String; let sets: Int; let reps: String; let his, mine: Double; let done: Bool }
struct AmiPrep: Decodable { let rows: [AmiRow] }
struct AmiAdded: Decodable { let id: String; let n, sets: Int }

struct SRedoSheet: View {
    let a: SAct
    /// Démarre la séance, une fois la feuille refermée.
    let start: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var ui = PhoneUI.shared
    @State private var rows: [AmiRow] = []
    @State private var mine = false
    @State private var added: AmiAdded?
    @State private var mood = V3Mood.present
    @State private var busy = false
    @State private var error = ""
    private var who: String { let n = a.ownerName ?? a.owner; return n.split(separator: " ").first.map(String.init) ?? n }
    private var exos: [[String: Any]] {
        (a.exos ?? []).map { e in
            var d: [String: Any] = ["i": e.i ?? "", "n": e.n, "sets": e.sets ?? 0]
            if let s = e.s { d["s"] = s.map { ["kg": $0.kg ?? 0, "r": $0.r ?? 0] } }
            return d
        }
    }
    var body: some View {
        ZStack {
            if let added { ready(added).transition(.opacity.combined(with: .offset(y: 30))) } else { list.transition(.opacity.combined(with: .offset(y: -20))) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(V3C.sheet.ignoresSafeArea()).foregroundStyle(V3C.ink)
        .presentationDetents([.fraction(0.78), .large]).presentationDragIndicator(.visible).preferredColorScheme(V3C.scheme)
        .task {
            guard rows.isEmpty else { return }
            do { rows = try await Nut.shared.call(AmiPrep.self, "amiprep", ["exos": exos]).rows } catch { self.error = "Cette séance n'a pas pu être lue. Réessaie."; return }
            try? await Task.sleep(nanoseconds: 900_000_000)
            mine = true
        }
    }
    private var list: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Avec tes charges").font(.title.weight(.bold)).padding(.top, 30).accessibilityAddTraits(.isHeader)
                    Text("Les exercices de \(who), et les charges de tes dernières séances.").font(.subheadline).foregroundStyle(.secondary).padding(.top, 6).padding(.bottom, 14)
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                        if i > 0 { V3Divider(inset: 0) }
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) { Text(r.n).font(.callout.weight(.semibold)).fixedSize(horizontal: false, vertical: true); Text("\(r.sets) × \(r.reps)").font(.footnote).foregroundStyle(.secondary) }
                            Spacer(minLength: 8)
                            roll(r, i)
                        }.padding(.vertical, 8).frame(minHeight: 62).accessibilityElement(children: .combine)
                    }
                    if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red).padding(.top, 10) }
                }.padding(.horizontal, 20).padding(.bottom, 16)
            }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 4) {
                Button("Ajouter à mes séances", action: add).buttonStyle(V3PrimaryStyle(height: 54)).disabled(rows.isEmpty || busy)
                Button { dismiss() } label: { Text("Annuler").font(.body.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity).frame(height: 46).contentShape(Rectangle()) }.buttonStyle(.plain)
            }.padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 8)
        }
    }
    /// Sa charge laisse la place à la mienne, exercice après exercice.
    private func roll(_ r: AmiRow, _ i: Int) -> some View {
        let h: CGFloat = 46, his = r.his > 0
        return VStack(alignment: .trailing, spacing: 0) {
            if his { load(Fmt.num(r.his) + " kg", who).frame(height: h) }
            load(r.mine > 0 ? Fmt.num(r.mine) + " kg" : r.done ? "Sans charge" : "À choisir", r.done ? "toi" : "première fois").frame(height: h)
        }
        .offset(y: his && mine ? -h : 0).frame(height: h, alignment: .top).clipped()
        .animation(V3Motion.pass.delay(V3Motion.calm ? 0 : Double(i) * 0.09), value: mine)
    }
    private func load(_ v: String, _ l: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) { Text(v).v3Rounded(20, .bold); Text(l).font(.footnote).foregroundStyle(.secondary) }.lineLimit(1).minimumScaleFactor(0.7)
    }
    private func ready(_ d: AmiAdded) -> some View {
        VStack(spacing: 10) {
            Spacer()
            V3Mascot(mood: mood, height: 150, arms: true, plates: min(max(d.n, 1), 5)).padding(.bottom, 10)
            Text("C'est dans tes séances").font(.title.weight(.bold)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text("\(a.name.isEmpty ? "La séance" : a.name) de \(who) : \(d.n) exercice\(d.n > 1 ? "s" : ""), \(d.sets) séries.").foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer()
            if !ui.session.active { Button("Commencer maintenant") { Haptic.hit(.medium); dismiss(); start(d.id) }.buttonStyle(V3PrimaryStyle(height: 54)) }
            Button { dismiss() } label: { Text(ui.session.active ? "Fermer" : "Plus tard").font(.body.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity).frame(height: 46).contentShape(Rectangle()) }.buttonStyle(.plain)
        }.padding(.horizontal, 20).padding(.bottom, 8)
            .task { try? await Task.sleep(nanoseconds: 350_000_000); mood = .fiere }
    }
    private func add() {
        busy = true; error = ""
        Task { @MainActor in
            do {
                let r = try await Nut.shared.call(AmiAdded.self, "amiadd", ["exos": exos, "name": a.name, "who": who])
                Haptic.note(.success); withAnimation(V3Motion.pass) { added = r }
            } catch { self.error = "La séance n'a pas été ajoutée. Réessaie." }
            busy = false
        }
    }
}

// MARK: Se comparer

struct SVersus: Decodable {
    struct Row: Decodable, Identifiable { let u, name: String; let me: Bool; let kg, r: Double; let w: [Double]; var id: String { u } }
    struct Exo: Decodable, Identifiable { let i, n: String; let rows: [Row]; var id: String { i } }
    let exs: [Exo]; let friends: Int
}
extension SVersus.Row {
    /// La première semaine où l'exercice a été fait.
    var from: Int { w.firstIndex { $0 > 0 } ?? 0 }
    /// Le record au fil des semaines : la courbe ne redescend pas après une séance légère.
    var best: [Double] { var m = w.first { $0 > 0 } ?? 0; return w.map { m = max(m, $0); return m } }
    func series(_ progress: Bool) -> [Double] { let b = best, a = b.first ?? 0; return progress ? b.map { a > 0 ? ($0 / a - 1) * 100 : 0 } : b }
    func value(_ progress: Bool) -> Double { series(progress).last ?? 0 }
}

/// Des valeurs qui s'animent ensemble : la courbe passe d'un exercice à l'autre sans se redessiner.
struct SVec: VectorArithmetic {
    var a: [Double]
    static var zero: SVec { SVec(a: []) }
    private static func zip(_ l: SVec, _ r: SVec, _ f: (Double, Double) -> Double) -> SVec {
        SVec(a: (0..<max(l.a.count, r.a.count)).map { f($0 < l.a.count ? l.a[$0] : 0, $0 < r.a.count ? r.a[$0] : 0) })
    }
    static func + (l: SVec, r: SVec) -> SVec { zip(l, r, +) }
    static func - (l: SVec, r: SVec) -> SVec { zip(l, r, -) }
    mutating func scale(by k: Double) { for i in a.indices { a[i] *= k } }
    var magnitudeSquared: Double { a.reduce(0) { $0 + $1 * $1 } }
}
/// Hauteurs de 0 (en bas) à 1 (en haut), régulièrement espacées.
private struct SCurve: Shape {
    var y: SVec
    var animatableData: SVec { get { y } set { y = newValue } }
    func path(in r: CGRect) -> Path {
        var p = Path(); let n = y.a.count; guard n > 1 else { return p }
        func at(_ i: Int) -> CGPoint { CGPoint(x: r.minX + r.width * CGFloat(i) / CGFloat(n - 1), y: r.maxY - r.height * y.a[i]) }
        p.move(to: at(0))
        for i in 1..<n { let a = at(i - 1), b = at(i), m = (a.x + b.x) / 2; p.addCurve(to: b, control1: CGPoint(x: m, y: a.y), control2: CGPoint(x: m, y: b.y)) }
        return p
    }
}
/// Ne montre que la partie de la courbe où il y a des séances, et la découvre de gauche à droite à l'arrivée.
private struct SWindow: Shape {
    var a: Double, b: Double
    var animatableData: AnimatablePair<Double, Double> { get { AnimatablePair(a, b) } set { a = newValue.first; b = newValue.second } }
    func path(in r: CGRect) -> Path { Path(CGRect(x: r.minX + r.width * a - (a > 0 ? 0 : 12), y: r.minY - 20, width: max(0, r.width * (b - a) + 24), height: r.height + 40)) }
}

struct SVersusPage: View {
    let u: String, ex: String
    @ObservedObject private var store = V3Store.shared
    @State private var d: SVersus?
    @State private var error = ""
    @State private var pick = ""
    @State private var foe = ""
    @State private var mode = 0
    @State private var drawn = 0.0
    private var exo: SVersus.Exo? { d?.exs.first { $0.i == pick } ?? d?.exs.first }
    private var me: SVersus.Row? { exo?.rows.first { $0.me } }
    private var other: SVersus.Row? { exo?.rows.first { $0.u == foe && !$0.me } ?? exo?.rows.first { !$0.me } }
    private var progress: Bool { mode == 1 }
    private var ranked: [SVersus.Row] { (exo?.rows ?? []).sorted { ($0.value(progress), $1.name) > ($1.value(progress), $0.name) } }
    private func text(_ v: Double) -> String { progress ? "+\(Fmt.num(v, 0)) %" : "\(Fmt.num(v)) kg" }
    var body: some View {
        V3Page(title: "Entre amis") {
            if let d, exo != nil {
                chips(d)
                duel
                if me != nil || other != nil { chart }
                V3Segment(options: ["Charge", "Progrès"], selected: $mode).padding(.top, 4)
                ranking
                Text(progress ? "Chacun est comparé à son propre départ, sur 12 semaines." : "Meilleure charge sur 12 semaines. Seulement ceux qui montrent leurs charges.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 6)
            } else if let d { empty(d) }
            else if !error.isEmpty {
                VStack(spacing: 14) { Text(error).foregroundStyle(.secondary).multilineTextAlignment(.center); Button("Réessayer") { Task { await load() } }.buttonStyle(CoachSoftButton()) }.padding(.top, 40)
            } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
        }
        .task { if d == nil { await load() } }
    }
    private func load() async {
        error = ""
        do {
            let q = ex.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
            let r = try await Social.shared.get(SVersus.self, "/social/versus" + (q.isEmpty ? "" : "?ex=\(q)"))
            pick = r.exs.contains { $0.i == ex } ? ex : r.exs.first { x in x.rows.contains { $0.u == u } }?.i ?? r.exs.first?.i ?? ""; foe = u
            withAnimation(V3Motion.pass) { d = r }
            withAnimation(V3Motion.calm ? V3Motion.pass : Animation.easeInOut(duration: 1.1).delay(0.15)) { drawn = 1 }
        } catch { self.error = "La comparaison n'a pas pu s'ouvrir. Vérifie ta connexion." }
    }
    private func empty(_ d: SVersus) -> some View {
        VStack(spacing: 12) {
            V3Mascot(mood: .present, height: 110)
            Text(d.friends == 0 ? "Ajoute un ami pour vous comparer." : "Pas encore d'exercice en commun avec une charge.").font(.headline).multilineTextAlignment(.center)
            Text(d.friends == 0 ? "Vos meilleures charges et vos progrès se retrouveront ici." : "Dès que toi et un ami faites le même exercice, vos courbes apparaissent ici.").foregroundStyle(.secondary).multilineTextAlignment(.center)
            NavigationLink(value: V3Route.socFriends(0)) { Label("Trouver des amis", systemImage: "person.badge.plus") }.buttonStyle(V3PrimaryStyle(height: 48)).padding(.top, 6)
        }.padding(22).frame(maxWidth: .infinity).v3Card()
    }
    private func chips(_ d: SVersus) -> some View {
        ScrollViewReader { sc in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(d.exs) { e in
                        let on = e.i == exo?.i
                        Button { Haptic.select(); withAnimation(V3Motion.pass) { pick = e.i; sc.scrollTo(e.i, anchor: .center) } } label: {
                            Text(e.n).font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 16).frame(height: 44)
                                .foregroundStyle(on ? (V3C.light ? Color.white : Color.black.opacity(0.88)) : V3C.ink).background(on ? V3C.ink : V3C.fill, in: Capsule())
                        }.buttonStyle(V3PressStyle()).id(e.i).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }.padding(.horizontal, 16)
            }.scrollIndicators(.hidden).padding(.horizontal, -16)
        }
    }
    private var duel: some View {
        HStack(alignment: .top, spacing: 10) {
            side(me, "Toi", V3C.accent)
            side(other, other?.name ?? "", V3C.ink.opacity(0.7))
        }
    }
    private func side(_ r: SVersus.Row?, _ name: String, _ c: Color) -> some View {
        let v = r?.value(progress) ?? 0
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                if let r { if r.me { V3Avatar(name: r.name, size: 28) } else { SAvatar(name: r.name, size: 28, u: r.u) } }
                Text(name).font(.callout.weight(.semibold)).lineLimit(1)
                Capsule().fill(c).frame(width: 14, height: 5)
            }
            Text(r == nil ? "Pas encore" : text(v)).font(.system(size: r == nil ? 22 : 38, weight: .heavy, design: .rounded)).monospacedDigit().tracking(-0.8).contentTransition(.numericText(value: v)).lineLimit(1).minimumScaleFactor(0.5).frame(height: 46, alignment: .leading)
            if let r { Text(progress ? "depuis \(Fmt.num(r.best.first ?? 0)) kg" : r.r > 0 ? "× \(Int(r.r))" : " ").font(.footnote).foregroundStyle(.secondary).contentTransition(.numericText()) }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
    private var chart: some View {
        let a = me?.series(progress), b = other?.series(progress), all = (a ?? []) + (b ?? []), lo = all.min() ?? 0, hi = all.max() ?? 1, pad = max((hi - lo) * 0.08, 1)
        func norm(_ l: [Double]) -> SVec { SVec(a: l.map { ($0 - lo + pad) / (hi - lo + 2 * pad) }) }
        return VStack(spacing: 6) {
            ZStack {
                if let b { line(norm(b), other?.from ?? 0, V3C.ink.opacity(0.7), 4) }
                if let a { line(norm(a), me?.from ?? 0, V3C.accent, 5) }
            }.frame(height: 150).padding(.horizontal, 8)
            HStack { Text("Il y a 12 semaines"); Spacer(); Text("Aujourd'hui") }.font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(exo?.n ?? "") sur 12 semaines. Toi : \(me.map { text($0.value(progress)) } ?? "pas encore"). \(other?.name ?? "Ami") : \(other.map { text($0.value(progress)) } ?? "pas encore").")
    }
    private func line(_ y: SVec, _ from: Int, _ c: Color, _ w: CGFloat) -> some View {
        let a = Double(from) / 11
        return GeometryReader { g in
            SCurve(y: y).stroke(c, style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)).mask { SWindow(a: a, b: a + (1 - a) * drawn) }
            Circle().fill(c).frame(width: w * 3, height: w * 3).position(x: g.size.width, y: g.size.height * (1 - (y.a.last ?? 0))).opacity(drawn)
        }
    }
    private var ranking: some View {
        VStack(spacing: 4) {
            ForEach(Array(ranked.enumerated()), id: \.element.u) { i, r in
                let on = r.u == other?.u, v = r.value(progress)
                Button { Haptic.select(); withAnimation(V3Motion.pass) { foe = r.u } } label: {
                    HStack(spacing: 12) {
                        Text("\(i + 1)").v3Rounded(16, .bold).foregroundStyle(i == 0 ? V3C.accentSoft : .secondary).contentTransition(.numericText()).frame(width: 22)
                        if r.me { V3Avatar(name: r.name, size: 36) } else { SAvatar(name: r.name, size: 36, u: r.u) }
                        Text(r.me ? "Toi" : r.name).font(.callout.weight(.semibold)).lineLimit(1)
                        Spacer(minLength: 6)
                        Text(text(v)).v3Rounded(17, .bold).contentTransition(.numericText(value: v)).lineLimit(1).fixedSize()
                    }.padding(.horizontal, 12).frame(minHeight: 54).foregroundStyle(V3C.ink)
                        .background(r.me ? V3C.accent.opacity(0.18) : on ? V3C.fill : .clear, in: RoundedRectangle(cornerRadius: 20, style: .continuous)).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle()).disabled(r.me).accessibilityHint(r.me ? "" : "Se comparer à \(r.name)").accessibilityAddTraits(on ? .isSelected : [])
            }
        }.padding(6).v3Card()
    }
}

// MARK: La carte de fin de séance à partager

struct AmiCard: Decodable {
    struct Best: Decodable { let n: String; let kg: Double; let r: Int; var old: Double? }
    let id, name: String; let at: Double; let min, sets, nex, vol: Int; var best: Best?; var rec: Best?; let streak: Int; let weeks: [Int]
}
enum SCardKind: Int, CaseIterable { case seance, record, semaines }
enum SCardBack: Int, CaseIterable {
    case magma, nuit, clair
    var name: String { ["Magma", "Nuit", "Transparent"][rawValue] }
    @ViewBuilder var view: some View {
        switch self {
        case .magma:
            LinearGradient(stops: [.init(color: Color(red: 0.29, green: 0.024, blue: 0.016), location: 0), .init(color: Color(red: 0.56, green: 0.08, blue: 0.035), location: 0.62), .init(color: Color(red: 0.76, green: 0.165, blue: 0.047), location: 1)], startPoint: .top, endPoint: .bottom)
                .overlay { RadialGradient(colors: [Color(red: 0.91, green: 0.28, blue: 0.06), .clear], center: UnitPoint(x: 0.5, y: 1.08), startRadius: 0, endRadius: 300) }
        case .nuit:
            Color(red: 0.07, green: 0.043, blue: 0.04).overlay { RadialGradient(colors: [Color(red: 0.37, green: 0.1, blue: 0.047), .clear], center: .top, startRadius: 0, endRadius: 270) }
        case .clair: Color.clear
        }
    }
}

/// Le dessin partagé, à l'identique de l'aperçu.
struct SCardFace: View {
    static let size = CGSize(width: 290, height: 462)
    let d: AmiCard, kind: SCardKind, back: SCardBack
    /// L'image exportée a des coins droits si le fond est plein : chaque app l'arrondit à sa façon.
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack { Text(AppMode.name).font(.system(size: 18, weight: .heavy)).tracking(-0.4); Spacer(); Text(Fmt.shortDate(d.at)).font(.system(size: 14, weight: .semibold)).opacity(0.85) }
            switch kind {
            case .seance: flame(false); seance
            case .record: flame(true); record
            case .semaines: bars; semaines
            }
        }
        .foregroundStyle(.white).shadow(color: .black.opacity(back == .clair ? 0.45 : 0), radius: 6, y: 1)
        .padding(22).frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading).background { back.view }
        .environment(\.colorScheme, .dark).dynamicTypeSize(.large)
    }
    private func flame(_ strong: Bool) -> some View {
        V3Mascot(mood: strong ? .fiere : .present, height: strong ? 118 : 128, arms: true, plates: min(max(d.nex, 1), 5), frozen: true, rod: .white.opacity(0.9))
            .frame(maxWidth: .infinity).padding(.top, 34).frame(maxHeight: .infinity, alignment: .top)
    }
    private func big(_ v: String, _ unit: String) -> some View {
        (Text(v).font(.system(size: 58, weight: .black)).tracking(-2.6) + Text(" " + unit).font(.system(size: 24, weight: .heavy))).lineLimit(1).minimumScaleFactor(0.5)
    }
    private func small(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(v).font(.system(size: 19, weight: .bold)); Text(l).font(.system(size: 14)).opacity(0.85) }.lineLimit(1).minimumScaleFactor(0.7)
    }
    @ViewBuilder private var seance: some View {
        Text(d.name).font(.system(size: 22, weight: .bold)).lineLimit(2).minimumScaleFactor(0.8)
        if d.vol > 0 { big(Fmt.num(Double(d.vol), 0), "kg") } else { big("\(d.sets)", d.sets > 1 ? "séries" : "série") }
        HStack(spacing: 20) { if d.vol > 0 { small("\(d.sets)", d.sets > 1 ? "séries" : "série") }; small(Fmt.minutes(d.min), "durée"); small("\(d.nex)", d.nex > 1 ? "exercices" : "exercice") }.padding(.top, 14)
    }
    @ViewBuilder private var record: some View {
        if let r = d.rec {
            Text("Nouveau record").font(.system(size: 16, weight: .semibold)).opacity(0.9)
            Text(r.n).font(.system(size: 22, weight: .bold)).lineLimit(2).minimumScaleFactor(0.8)
            big(Fmt.num(r.kg), "kg")
            HStack(spacing: 20) { small("\(r.r)", r.r > 1 ? "répétitions" : "répétition"); if let o = r.old, o > 0, r.kg > o { small("+\(Fmt.num(r.kg - o)) kg", "sur l'ancien") } }.padding(.top, 14)
        }
    }
    private var bars: some View {
        let top = max(d.weeks.max() ?? 1, 1)
        return HStack(alignment: .bottom, spacing: 7) {
            ForEach(Array(d.weeks.enumerated()), id: \.offset) { _, n in RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.white.opacity(n > 0 ? 0.95 : 0.3)).frame(height: n > 0 ? 24 + 116 * CGFloat(n) / CGFloat(top) : 12) }
        }.frame(height: 140, alignment: .bottom).padding(.top, 40).frame(maxHeight: .infinity, alignment: .top)
    }
    @ViewBuilder private var semaines: some View {
        Text("D'affilée").font(.system(size: 22, weight: .bold))
        big("\(d.streak)", d.streak > 1 ? "semaines" : "semaine")
        HStack(spacing: 20) { let n = d.weeks.reduce(0, +); small("\(n)", n > 1 ? "séances" : "séance"); small("8", "dernières semaines") }.padding(.top, 14)
    }
}

/// Des carreaux, pour montrer que le fond est transparent. Jamais dans l'image partagée.
private struct SChecks: View {
    var side: CGFloat = 14
    var body: some View {
        Canvas { c, s in
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Color(red: 0.17, green: 0.14, blue: 0.13)))
            for y in 0...Int(s.height / side) { for x in 0...Int(s.width / side) where (x + y) % 2 == 0 { c.fill(Path(CGRect(x: CGFloat(x) * side, y: CGFloat(y) * side, width: side, height: side)), with: .color(Color(red: 0.23, green: 0.19, blue: 0.18))) } }
        }.accessibilityHidden(true)
    }
}

struct SShareCards: View {
    let id: String
    @Environment(\.dismiss) private var dismiss
    @State private var d: AmiCard?
    @State private var at: Int? = 0
    @State private var back = SCardBack.magma
    @State private var file: URL?
    @State private var error = ""
    private var kinds: [SCardKind] { guard let d else { return [] }; return SCardKind.allCases.filter { $0 == .seance || ($0 == .record && d.rec != nil) || ($0 == .semaines && d.streak > 0) } }
    private var kind: SCardKind { SCardKind(rawValue: at ?? 0) ?? .seance }
    var body: some View {
        VStack(spacing: 0) {
            ScrollView { VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Belle séance").font(.largeTitle.weight(.heavy)).tracking(-0.6).accessibilityAddTraits(.isHeader)
                Text(kinds.count > 1 ? "Choisis ta carte et envoie-la où tu veux." : "Envoie ta carte où tu veux.").foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 22).padding(.top, 30)
            if let d { cards(d).padding(.top, 24); backs.padding(.vertical, 14) } else if !error.isEmpty { Text(error).foregroundStyle(.secondary).padding(.top, 60) } else { ProgressView().padding(.top, 60) }
            } }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
            VStack(spacing: 4) {
                if let file { ShareLink(item: file) { Label("Partager", systemImage: "square.and.arrow.up") }.buttonStyle(V3PrimaryStyle(height: 54)) }
                else { Button {} label: { Label("Partager", systemImage: "square.and.arrow.up") }.buttonStyle(V3PrimaryStyle(height: 54)).disabled(true) }
                Button { dismiss() } label: { Text("Terminer").font(.body.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity).frame(height: 46).contentShape(Rectangle()) }.buttonStyle(.plain)
            }.padding(.horizontal, 20).padding(.bottom, 8)
        }
        .background(V3Background()).foregroundStyle(V3C.ink).preferredColorScheme(V3C.scheme).presentationDragIndicator(.visible)
        .task { do { d = try await Nut.shared.call(AmiCard.self, "amicard", ["id": id]) } catch { self.error = "La carte n'a pas pu se préparer." } }
        .task(id: "\(d?.id ?? "")-\(kind.rawValue)-\(back.rawValue)") { await render() }
    }
    private func cards(_ d: AmiCard) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 14) {
                ForEach(kinds, id: \.rawValue) { k in
                    ZStack {
                        if back == .clair { SChecks().transition(.opacity) }
                        SCardFace(d: d, kind: k, back: back)
                    }
                    .frame(width: SCardFace.size.width, height: SCardFace.size.height).clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .scrollTransition(.interactive) { v, p in v.scaleEffect(p.isIdentity ? 1 : 0.92).opacity(p.isIdentity ? 1 : 0.7) }
                    .accessibilityElement(children: .ignore).accessibilityLabel(k == .seance ? "Carte de la séance" : k == .record ? "Carte du record" : "Carte des semaines d'affilée").accessibilityAddTraits(.isImage)
                }
            }.scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned).scrollPosition(id: $at, anchor: .center).scrollIndicators(.hidden).scrollClipDisabled()
        .safeAreaPadding(.horizontal, max(16, (UIScreen.main.bounds.width - SCardFace.size.width) / 2)).frame(height: SCardFace.size.height)
        .onChange(of: at) { _, _ in Haptic.select() }
    }
    private var backs: some View {
        HStack(spacing: 8) {
            ForEach(SCardBack.allCases, id: \.rawValue) { b in
                Button { Haptic.select(); withAnimation(V3Motion.pass) { back = b } } label: {
                    HStack(spacing: 8) {
                        ZStack { if b == .clair { SChecks(side: 5) } else { b.view } }.frame(width: 26, height: 26).clipShape(Circle()).overlay { Circle().strokeBorder(V3C.ink.opacity(0.3), lineWidth: 1.2) }
                        Text(b.name).font(.subheadline.weight(.semibold))
                    }.padding(.leading, 8).padding(.trailing, 14).frame(height: 44).background(back == b ? V3C.fill : .clear, in: Capsule()).contentShape(Capsule())
                }.buttonStyle(V3PressStyle()).accessibilityLabel("Fond \(b.name)").accessibilityAddTraits(back == b ? .isSelected : [])
            }
        }
    }
    /// L'image est prête avant qu'on touche « Partager ». 1080 points de large, fond transparent conservé.
    private func render() async {
        guard let d else { return }
        file = nil
        try? await Task.sleep(nanoseconds: 350_000_000) // le glissement se termine d'abord
        guard !Task.isCancelled else { return }
        let r = ImageRenderer(content: SCardFace(d: d, kind: kind, back: back)); r.scale = 1080 / SCardFace.size.width; r.isOpaque = false
        guard let png = r.uiImage?.pngData() else { error = "La carte n'a pas pu se préparer."; return }
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("Braize-\(kind.rawValue)-\(back.rawValue).png")
        if (try? png.write(to: u, options: .atomic)) != nil, !Task.isCancelled { file = u }
    }
}

// MARK: L'envoi vers Strava (administrateur seulement)

struct StravaSent: Decodable { let on: Bool; var auto, sent, auth, wait: Bool?; var act, err: String? }

/// Où en est l'envoi de cette séance. N'affiche rien pour les autres comptes.
struct V3StravaLine: View {
    let id: String
    /// Dans une carte existante : pas de fond, et l'état tel quel, sans attendre un envoi automatique.
    var inCard = false
    @State private var s: StravaSent?
    @State private var busy = false
    private static let orange = Color(red: 0.99, green: 0.3, blue: 0.01)
    var body: some View {
        Group {
            if let s, s.on {
                HStack(spacing: 14) {
                    Text("S").font(.headline.weight(.black)).foregroundStyle(.white).frame(width: 30, height: 30).background(Self.orange, in: RoundedRectangle(cornerRadius: 8, style: .continuous)).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title(s)).font(.body.weight(.semibold)).contentTransition(.opacity)
                        Text(sub(s)).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    if s.sent == true {
                        if let a = s.act, !a.isEmpty, let u = URL(string: "https://www.strava.com/activities/\(a)") { Link("Voir", destination: u).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(minWidth: 44, minHeight: 44) }
                        else { Image(systemName: "checkmark").foregroundStyle(V3C.green) }
                    } else if busy || waiting(s) { ProgressView() }
                    else { Button(failed(s) ? "Réessayer" : "Envoyer") { Task { await send() } }.buttonStyle(.plain).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(minHeight: 44).contentShape(Rectangle()) }
                }.padding(inCard ? 0 : 16).background { if !inCard { Color.clear.v3Card(22) } }.transition(.opacity)
            }
        }
        .task {
            await look()
            // L'envoi automatique part quelques secondes après la fin de la séance : on suit jusqu'à la réponse.
            for _ in 0..<14 { guard let s, waiting(s), !Task.isCancelled else { return }; try? await Task.sleep(nanoseconds: 3_000_000_000); await look() }
            if let s, waiting(s) { late = true }
        }
    }
    @State private var late = false
    private func failed(_ s: StravaSent) -> Bool { !(s.err ?? "").isEmpty }
    private func waiting(_ s: StravaSent) -> Bool { s.sent != true && s.auto == true && !failed(s) && !late && !inCard }
    private func title(_ s: StravaSent) -> String { s.sent == true ? "Sur Strava" : failed(s) ? "Pas encore sur Strava" : busy || waiting(s) ? "Envoi vers Strava" : "Envoyer à Strava" }
    private func sub(_ s: StravaSent) -> String { s.sent == true ? "Avec tous tes exercices et tes séries." : failed(s) ? s.err ?? "" : "Exercices, séries et charges compris." }
    private func look() async { if let r = await Nut.shared.get(StravaSent.self, "strava", ["id": id]) { withAnimation(V3Motion.pass) { s = r } } }
    private func send() async {
        Haptic.hit(.light); withAnimation(V3Motion.touch) { busy = true }
        if let r = try? await Nut.shared.call(StravaSent.self, "stravasend", ["id": id], wait: 40) { withAnimation(V3Motion.pass) { s = r }; if r.sent == true { Haptic.note(.success) } }
        withAnimation(V3Motion.touch) { busy = false; late = true }
    }
}
