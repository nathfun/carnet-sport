import SwiftUI
import Charts

// MARK: - Petites briques communes

private struct V3StepRow: View {
    let icon: String, title: String, value: String
    let minus: () -> Void, plus: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
            VStack(alignment: .leading, spacing: 0) { Text(title).font(.system(size: 16)); Text(value).v3Rounded(15).foregroundStyle(.secondary) }
            Spacer()
            V3RoundButton(symbol: "minus", size: 34, action: { UISelectionFeedbackGenerator().selectionChanged(); minus() })
            V3RoundButton(symbol: "plus", size: 34, action: { UISelectionFeedbackGenerator().selectionChanged(); plus() })
        }.padding(.horizontal, 16).frame(minHeight: 58)
    }
}

struct V3Pills: View {
    let options: [(String, String)]
    let selected: String
    let pick: (String) -> Void
    var body: some View {
        V3Flow(spacing: 8) {
            ForEach(options, id: \.0) { o in
                Button { UISelectionFeedbackGenerator().selectionChanged(); pick(o.0) } label: {
                    Text(o.1).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36)
                        .foregroundStyle(o.0 == selected ? Color.white : V3C.ink)
                        .background(Capsule().fill(o.0 == selected ? V3C.accent : V3C.fill))
                }.buttonStyle(.plain)
            }
        }
    }
}

private struct V3ActionRow: View {
    let icon: String, title: String
    var tint: Color = V3C.accentSoft
    var busy = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(tint).frame(width: 28)
                Text(title).font(.system(size: 17)).foregroundStyle(tint == .red ? .red : V3C.ink)
                Spacer()
                if busy { ProgressView() } else { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
            }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle())
    }
}

// MARK: - Compte

/// Tout ce qui n'est pas déjà dans Réglages : compte et synchro, Strava, salle, objectifs, décharge, aide.
struct V3AccountPage: View {
    let open: (String) -> Void
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var obj = ""
    @State private var gym = ""
    @State private var spotify = ""
    @State private var loaded = false
    @State private var busy = ""
    @State private var confirmLogout = false
    @State private var confirmStrava = false
    @State private var inviteText: String?
    @State private var inviteError = ""
    var a: V3Store.Acct? { store.acct }

    var body: some View {
        V3Page(title: "Compte") {
            if let a { content(a) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
        }
        .onAppear { ui.command("acct") }
        .onDisappear {
            guard let a = store.acct, loaded else { return }
            for (k, v, old) in [("obj", obj, a.obj), ("gym", gym, a.gym)] where v != old { ui.command("setpref", v, extra: ["key": k]) }
        }
        .onReceive(store.$acct) { a in
            guard let a else { return }
            busy = ""
            if !loaded { obj = a.obj; gym = a.gym; spotify = a.spotify; loaded = true }
        }
        .onChange(of: store.acctRes) { _, r in
            guard let r, r.a == "invite" else { return }
            busy = ""
            if r.ok, let tx = r.text { inviteText = tx } else { inviteError = r.msg }
        }
        .sheet(item: Binding(get: { inviteText.map { IDBox(id: $0) } }, set: { if $0 == nil { inviteText = nil } })) { b in
            ActivitySheet(text: b.id).presentationDetents([.medium, .large])
        }
        .alert("Invitation impossible", isPresented: Binding(get: { !inviteError.isEmpty }, set: { if !$0 { inviteError = "" } })) { Button("OK") {} } message: { Text(inviteError) }
        .confirmationDialog("Te déconnecter de cet appareil ?", isPresented: $confirmLogout, titleVisibility: .visible) {
            Button("Me déconnecter", role: .destructive) { ui.command("acctdo", "logout") }
        } message: { Text("Tes données sont retirées de cet iPhone. Elles restent sur ton compte.") }
        .confirmationDialog("Déconnecter Strava ?", isPresented: $confirmStrava, titleVisibility: .visible) {
            Button("Déconnecter", role: .destructive) { busy = "strava"; ui.command("acctdo", "sunlink") }
        } message: { Text("Tes nouvelles sorties n'arriveront plus toutes seules.") }
    }

    func act(_ k: String) { busy = k; UIImpactFeedbackGenerator(style: .light).impactOccurred(); ui.command("acctdo", k) }

    @ViewBuilder func content(_ a: V3Store.Acct) -> some View {
        // compte
        VStack(alignment: .leading, spacing: 12) {
            if a.on {
                HStack(spacing: 14) {
                    V3AvatarEditor(name: a.name.isEmpty ? a.u : a.name, size: 72)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(a.name.isEmpty ? a.u : a.name).font(.title3.weight(.semibold))
                        Text("@\(a.u)\(a.admin ? " · administrateur" : "")").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Text(a.last > 0 ? "Dernière synchro : " + Date(timeIntervalSince1970: a.last / 1000).formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(Locale(identifier: "fr_FR"))) : "Jamais synchronisé")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("Tu utilises l'app sans compte").font(.headline)
                Text("Tout reste sur cet iPhone, sans synchro avec tes autres appareils ni amis.").font(.subheadline).foregroundStyle(.secondary)
                Button { ui.command("acctdo", "login") } label: { Text("Me connecter ou créer un compte") }.buttonStyle(V3PrimaryStyle(height: 48))
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        if a.on {
            V3Group {
                V3ActionRow(icon: "arrow.triangle.2.circlepath", title: "Synchroniser maintenant", busy: busy == "save") { act("save") }; V3Divider(inset: 58)
                V3ActionRow(icon: "person.badge.plus", title: "Inviter un ami", busy: busy == "invite") { busy = "invite"; ui.command("acctx", "invite") }; V3Divider(inset: 58)
                NavigationLink(value: V3Route.security) {
                    HStack(spacing: 14) {
                        Image(systemName: "key").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                        Text(a.admin ? "Mot de passe et administration" : "Mot de passe").font(.system(size: 17)).foregroundStyle(V3C.ink)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle())
            }
            V3DataSection(admin: a.admin)
        }
        // Strava : réservé à l'administrateur (l'API Strava n'accepte que quelques comptes). Les autres passent par Apple Santé.
        if a.cardio && a.admin {
            V3Header("Strava")
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text("S").font(.system(size: 20, weight: .black)).foregroundStyle(.white).frame(width: 40, height: 40).background(Color(red: 0.99, green: 0.3, blue: 0.01), in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stravaTitle(a)).font(.headline)
                        Text(stravaText(a)).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let s = a.strava, s.configured {
                    if s.connected {
                        HStack(spacing: 10) {
                            Button { act("spull") } label: { Label(busy == "spull" ? "Récupération…" : "Récupérer maintenant", systemImage: "arrow.down.circle").frame(maxWidth: .infinity).frame(height: 42) }
                                .buttonStyle(.plain).font(.subheadline.weight(.semibold)).v3Glass(Capsule(), interactive: true)
                            Button { confirmStrava = true } label: { Text("Déconnecter").frame(height: 42).padding(.horizontal, 16) }
                                .buttonStyle(.plain).font(.subheadline.weight(.semibold)).foregroundStyle(.red).v3Glass(Capsule(), interactive: true)
                        }
                    } else {
                        Button { open("acct:slink") } label: { Text("Connecter Strava").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 48) }
                            .buttonStyle(.plain).background(Color(red: 0.99, green: 0.3, blue: 0.01), in: Capsule())
                    }
                }
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        }
        // décharge
        V3Header("Semaine de décharge")
        VStack(alignment: .leading, spacing: 10) {
            Text("Une semaine plus légère (charges à 60 %, une série en moins) est conseillée toutes les :").font(.subheadline).foregroundStyle(.secondary)
            V3Pills(options: [("6", "6 semaines"), ("7", "7 semaines"), ("8", "8 semaines")], selected: "\(a.deload)") { act("deload" + $0) }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        // reste
        V3Header("Sauvegarde et import")
        V3BackupSection()
        V3Header("Calendrier et aide")
        V3Group {
            V3ActionRow(icon: "calendar.badge.plus", title: "Exporter mes séances (.ics)") { act("ics") }; V3Divider(inset: 58)
            V3ActionRow(icon: "book", title: "Revoir la visite guidée") { V3Tour.shared.start() }
        }
        if a.on {
            V3Group { V3ActionRow(icon: "rectangle.portrait.and.arrow.right", title: "Me déconnecter de cet appareil", tint: .red) { confirmLogout = true } }
        }
        Text("Antares · version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))\(a.embedded ? " · mise à jour depuis Xcode" : "")")
            .font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity)
    }

    func stravaTitle(_ a: V3Store.Acct) -> String {
        guard a.on else { return "Strava" }
        guard let s = a.strava else { return "Vérification…" }
        if s.err { return "Serveur injoignable" }
        if !s.configured { return "Pas encore branché" }
        return s.connected ? "Connecté" + (s.name.isEmpty ? "" : " · \(s.name)") : "Non connecté"
    }
    func stravaText(_ a: V3Store.Acct) -> String {
        guard a.on else { return "Connecte-toi à ton compte Carnet pour relier Strava." }
        guard let s = a.strava else { return "" }
        if s.err { return "Réessaie dans un moment." }
        if !s.configured { return "Les clés Strava ne sont pas encore ajoutées sur ton serveur (secrets GitHub)." }
        return s.connected ? "Tes courses et sorties vélo arrivent toutes seules, même app fermée." : "Connecte ton compte : tes courses et sorties vélo arriveront toutes seules dans l'app."
    }
    func field(_ title: String, _ ph: String, _ b: Binding<String>, key: String, url: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            TextField(ph, text: b).font(.body).submitLabel(.done)
                .keyboardType(url ? .URL : .default).textInputAutocapitalization(url ? .never : .sentences).autocorrectionDisabled(url)
                .onSubmit { ui.command("setpref", b.wrappedValue, extra: ["key": key]); UINotificationFeedbackGenerator().notificationOccurred(.success) }
        }
    }
}

// MARK: - Calories

struct V3CaloriesPage: View {
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var c: V3Store.CalIn?
    @State private var age = 20
    @State private var h = 176.0
    @State private var bf = ""
    @ObservedObject private var nut = Nut.shared
    @State private var d: NutGoal?
    static let neat: [(String, String, Double)] = [("assis", "Assis", 0.15), ("moments", "Debout par moments", 0.3), ("souvent", "Debout souvent", 0.45), ("actif", "Très actif", 0.6)]
    static let met: [(String, String, Double)] = [("leg", "Légère", 4), ("moy", "Moyenne", 6), ("int", "Intense", 8)]
    static let goals: [(String, String, String)] = [("prise", "Prendre du muscle", "Un peu plus que ta dépense"), ("stable", "Rester stable", "Progresser à poids constant"), ("seche", "Sécher", "Perdre du gras, garder le muscle")]
    static let meals: [Int: [(String, String, Double, Bool)]] = [
        1: [("Repas", "12 h – 14 h", 100, false)],
        2: [("Déjeuner", "12 h – 14 h", 45, false), ("Dîner", "19 h 30 – 21 h", 55, false)],
        3: [("Petit-déjeuner", "7 h – 9 h", 25, false), ("Déjeuner", "12 h – 14 h", 40, false), ("Dîner", "19 h 30 – 21 h", 35, false)],
        4: [("Petit-déjeuner", "7 h – 9 h", 25, false), ("Déjeuner", "12 h – 14 h", 35, false), ("Goûter", "16 h – 17 h", 10, true), ("Dîner", "19 h 30 – 21 h", 30, false)],
        5: [("Petit-déjeuner", "7 h – 9 h", 20, false), ("Collation", "10 h – 11 h", 10, true), ("Déjeuner", "12 h – 14 h", 30, false), ("Goûter", "16 h – 17 h", 10, true), ("Dîner", "19 h 30 – 21 h", 30, false)],
        6: [("Petit-déjeuner", "7 h – 9 h", 20, false), ("Collation", "10 h – 11 h", 8, true), ("Déjeuner", "12 h – 14 h", 28, false), ("Goûter", "16 h – 17 h", 8, true), ("Dîner", "19 h 30 – 21 h", 28, false), ("Collation du soir", "22 h", 8, true)],
        7: [("Petit-déjeuner", "7 h – 9 h", 18, false), ("Collation", "10 h – 11 h", 8, true), ("Déjeuner", "12 h – 14 h", 26, false), ("Goûter", "16 h – 17 h", 8, true), ("Après la séance", "18 h – 19 h", 8, true), ("Dîner", "19 h 30 – 21 h", 24, false), ("Collation du soir", "22 h", 8, true)]]
    static let mcol: [Color] = [Color(red: 1, green: 0.54, blue: 0.24), Color(red: 0.18, green: 0.42, blue: 1), Color(red: 0.55, green: 0.36, blue: 0.96), Color(red: 0.06, green: 0.73, blue: 0.51), Color(red: 0.96, green: 0.25, blue: 0.37), Color(red: 0.96, green: 0.71, blue: 0), Color(red: 0.02, green: 0.71, blue: 0.83)]
    static let cP = Color(red: 0.18, green: 0.42, blue: 1), cF = Color(red: 0.96, green: 0.71, blue: 0), cC = Color(red: 0.06, green: 0.73, blue: 0.51)

    struct R { let bmr, neat, sport, tdee, kcal, p, f, carb: Double }
    func calc(_ c: V3Store.CalIn, w: Double) -> R {
        let lbm = c.bf > 0 ? w * (1 - c.bf / 100) : 0
        let bmr = lbm > 0 ? 370 + 21.6 * lbm : 10 * w + 6.25 * h - 5 * Double(age) + (c.sex == "h" ? 5 : -161)
        let neat = bmr * (Self.neat.first { $0.0 == c.neat }?.2 ?? 0.3)
        let sport = Double(c.sess) * Double(c.min) / 60 * (Self.met.first { $0.0 == c.int }?.2 ?? 6) * w / 7
        let tdee = bmr + neat + sport
        // l'objectif, le rythme et la dépense mesurée viennent du moteur nutrition
        if let d { return R(bmr: bmr, neat: neat, sport: sport, tdee: d.tdee, kcal: d.kcal, p: d.p, f: d.l, carb: d.g) }
        let p = (1.8 * w).rounded(), f = (0.9 * w).rounded()
        return R(bmr: bmr, neat: neat, sport: sport, tdee: tdee, kcal: tdee.rounded(), p: p, f: f, carb: max(0, ((tdee - p * 4 - f * 9) / 4).rounded()))
    }
    func set(_ change: (inout V3Store.CalIn) -> Void) {
        guard var x = c else { return }
        change(&x); c = x
        let enc = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(x))) as? [String: Any] ?? [:]
        var o = enc; o["age"] = age; o["h"] = h
        ui.command("calset", "", extra: ["c": o])
        nut.rev += 1
    }
    func n(_ v: Double) -> String { Fmt.num(v, 0) }
    func goal(_ a: [String: Any]) {
        UISelectionFeedbackGenerator().selectionChanged()
        Task { if let v = await nut.get(NutGoal.self, "setgoal", a) { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { d = v }; nut.hide = v.hide; nut.rev += 1 } }
    }

    var body: some View {
        V3Page(title: "Calories") {
            if let c, let b = store.calc?.b { content(c, w: b.w) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
        }
        .onAppear { ui.command("calget") }
        .task(id: nut.rev) { if let v = await nut.get(NutGoal.self, "goal") { withAnimation { d = v }; nut.hide = v.hide } }
        .onReceive(store.$calc) { v in
            guard let v, c == nil else { return }
            c = v.c; age = v.b.age; h = v.b.h; bf = v.c.bf > 0 ? Fmt.num(v.c.bf) : ""
        }
    }

    @ViewBuilder func content(_ c: V3Store.CalIn, w: Double) -> some View {
        let r = calc(c, w: w)
        // résultat
        VStack(alignment: .leading, spacing: 8) {
            Text((Self.goals.first { $0.0 == d?.asked }?.1 ?? "Tes repères").uppercased()).font(.footnote.weight(.bold)).foregroundStyle(V3C.accentSoft)
            if !nut.hide {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(n(r.kcal)).font(.system(size: 52, weight: .heavy, design: .rounded)).contentTransition(.numericText())
                    Text("kcal / jour").font(.headline).foregroundStyle(.secondary)
                }
                Text(sentence(r)).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            gauge(r)
            HStack(spacing: 16) {
                Chart {
                    SectorMark(angle: .value("p", r.p * 4), innerRadius: .ratio(0.68), angularInset: 1.5).foregroundStyle(Self.cP)
                    SectorMark(angle: .value("l", r.f * 9), innerRadius: .ratio(0.68), angularInset: 1.5).foregroundStyle(Self.cF)
                    SectorMark(angle: .value("g", r.carb * 4), innerRadius: .ratio(0.68), angularInset: 1.5).foregroundStyle(Self.cC)
                }.frame(width: 112, height: 112)
                .overlay { VStack(spacing: 0) { Text(nut.hide ? n(r.p) : n(r.kcal)).v3Rounded(17, .bold); Text(nut.hide ? "g de prot." : "kcal").font(.caption2).foregroundStyle(.secondary) } }
                VStack(alignment: .leading, spacing: 6) {
                    macro(Self.cP, "\(n(r.p)) g", "protéines")
                    macro(Self.cF, "\(n(r.f)) g", "lipides")
                    macro(Self.cC, "\(n(r.carb)) g", "glucides")
                    macro(.purple.opacity(0.7), "30 g et plus", "fibres")
                }
            }.padding(.top, 6)
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: c)

        // objectif
        V3Header("Choisis ton objectif")
        HStack(spacing: 8) { ForEach(Self.goals, id: \.0) { goalCard($0) } }
        if let d {
            if d.block == "mineur" { note("Avant 18 ans, l'app ne propose pas de sèche : ton corps se construit encore. Tes repères restent sur « stable ».") }
            if d.block == "poids" { note("Ton poids est déjà bas pour ta taille : l'app garde des repères stables. Pour sécher quand même, vois un professionnel.") }
            if d.goal != "stable" { rate(d) }
            if d.plan.count > 1 && !nut.hide { projection(d) }
            V3Group {
                toggle("Suivre mes séances", "Plus de glucides les jours de séance", d.follow) { goal(["follow": $0]) }
                V3Divider()
                toggle("Sans afficher les calories", "Seulement les protéines et les repas", d.hide) { goal(["hide": $0]) }
            }
        }
        // repas
        if !nut.hide { meals(c, r) }
        // toi
        V3Header("Toi")
        V3Group {
            HStack { Text("Tu es").font(.system(size: 16)); Spacer()
                Picker("", selection: Binding(get: { c.sex }, set: { v in set { $0.sex = v } })) { Text("Un homme").tag("h"); Text("Une femme").tag("f") }.pickerStyle(.segmented).frame(width: 200)
            }.padding(.horizontal, 16).frame(minHeight: 54)
            V3Divider(inset: 16)
            V3StepRow(icon: "birthday.cake", title: "Âge", value: "\(age) ans", minus: { age = max(10, age - 1); set { _ in } }, plus: { age = min(90, age + 1); set { _ in } })
            V3Divider(inset: 58)
            V3StepRow(icon: "ruler", title: "Taille", value: "\(Int(h)) cm", minus: { h = max(120, h - 1); set { _ in } }, plus: { h = min(230, h + 1); set { _ in } })
            V3Divider(inset: 58)
            HStack(spacing: 12) {
                Image(systemName: "scalemass").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                VStack(alignment: .leading, spacing: 0) { Text("Poids").font(.system(size: 16)); Text("\(Fmt.num(w)) kg · ta dernière pesée dans Moi").v3Rounded(15).foregroundStyle(.secondary) }
                Spacer()
            }.padding(.horizontal, 16).frame(minHeight: 58)
            V3Divider(inset: 58)
            HStack(spacing: 12) {
                Image(systemName: "percent").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                Text("Masse grasse").font(.system(size: 16)); Spacer()
                TextField("facultatif", text: $bf).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
                    .onChange(of: bf) { _, v in let x = Double(v.replacingOccurrences(of: ",", with: ".")) ?? 0; set { $0.bf = min(60, max(0, x)) } }
                Text("%").foregroundStyle(.secondary)
            }.padding(.horizontal, 16).frame(minHeight: 54)
        }
        Text(c.bf > 0 ? "Calcul avec ta masse grasse (formule de Katch-McArdle)." : "Calcul avec la formule de Mifflin-St Jeor. Ajoute ta masse grasse pour plus de précision.").font(.caption2).foregroundStyle(.secondary).padding(.horizontal, 4)
        // activité
        V3Header("Au quotidien")
        V3Pills(options: Self.neat.map { ($0.0, $0.1) }, selected: c.neat) { v in set { $0.neat = v } }
        V3Header("Sport")
        V3Group {
            V3StepRow(icon: "calendar", title: "Séances par semaine", value: "\(c.sess)", minus: { set { $0.sess = max(0, $0.sess - 1) } }, plus: { set { $0.sess = min(14, $0.sess + 1) } })
            V3Divider(inset: 58)
            V3StepRow(icon: "timer", title: "Minutes par séance", value: "\(c.min) min", minus: { set { $0.min = max(10, $0.min - 5) } }, plus: { set { $0.min = min(240, $0.min + 5) } })
        }
        V3Pills(options: Self.met.map { ($0.0, "Intensité " + $0.1.lowercased()) }, selected: c.int) { v in set { $0.int = v } }
        // postes
        V3Header("Où part ton énergie")
        HStack(spacing: 18) {
            Chart {
                SectorMark(angle: .value("repos", r.bmr), innerRadius: .ratio(0.66), angularInset: 1.5).foregroundStyle(V3C.accent)
                SectorMark(angle: .value("journée", r.neat), innerRadius: .ratio(0.66), angularInset: 1.5).foregroundStyle(Color.blue)
                SectorMark(angle: .value("sport", max(r.sport, 1)), innerRadius: .ratio(0.66), angularInset: 1.5).foregroundStyle(V3C.green)
            }.frame(width: 130, height: 130)
            .overlay { VStack(spacing: 0) { Text(n(r.bmr + r.neat + r.sport)).v3Rounded(19, .bold); Text("kcal").font(.caption2).foregroundStyle(.secondary) } }
            VStack(alignment: .leading, spacing: 9) {
                macro(V3C.accent, n(r.bmr), "au repos"); macro(.blue, n(r.neat), "ta journée"); macro(V3C.green, n(r.sport), "tes séances")
            }
            Spacer(minLength: 0)
        }.padding(16).v3Card()
        VStack(spacing: 10) {
            poste(V3C.accent, "Au repos", "Métabolisme de base", r.bmr, r.bmr + r.neat + r.sport, "Respirer, garder 37 °C, faire battre le cœur.")
            poste(.blue, "Journée", "Activité hors sport", r.neat, r.bmr + r.neat + r.sport, "Marcher, les escaliers, aller en cours.")
            poste(V3C.green, "Sport", "Tes séances", r.sport, r.bmr + r.neat + r.sport, "\(c.sess) séances de \(c.min) min par semaine, ramenées à un jour.")
        }
        if let d, d.measured {
            HStack { Text("Ta dépense vient de ton bilan : \(n(d.tdee)) kcal.").font(.footnote).foregroundStyle(.secondary); Spacer(); Button("Revenir à l'estimation") { goal(["reset": true]) }.font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft) }.padding(.horizontal, 4)
        }
        NSourceButton(topic: .goal)
        Text("Estimation à ±10 %. Le bilan de la semaine la corrige avec ton vrai poids. Des repères pour un adulte en bonne santé, pas un avis médical.").font(.caption2).foregroundStyle(.secondary).padding(.horizontal, 4)
    }

    func sentence(_ r: R) -> String {
        guard let d, d.goal != "stable" else { return "Tu dépenses environ \(n(r.tdee)) kcal par jour : manger autant garde ton poids stable. Avec assez de protéines et la muscu, tu progresses quand même." }
        return "Tu dépenses environ \(n(r.tdee)) kcal par jour ; \(n(abs(r.kcal - r.tdee))) de \(r.kcal < r.tdee ? "moins" : "plus"), soit environ \(Fmt.num(d.rate, 2)) kg \(r.kcal < r.tdee ? "perdu" : "pris") par semaine."
    }
    func note(_ s: String) -> some View { Text(s).font(.subheadline).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(20) }
    func goalCard(_ o: (String, String, String)) -> some View {
        let on = d?.asked == o.0, a = d?.alts[o.0]
        let sub = o.0 == "stable" || (a?.rate ?? 0) == 0 ? "poids stable" : "\(o.0 == "seche" ? "−" : "+")\(Fmt.num(a?.rate ?? 0, 2)) kg/sem."
        return Button { goal(["goal": o.0]) } label: {
            VStack(spacing: 3) {
                Text(o.1).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(V3C.ink)
                Text(nut.hide ? (o.0 == "prise" ? "💪" : o.0 == "stable" ? "⚖️" : "🔥") : n(a?.kcal ?? 0)).v3Rounded(20, .bold).foregroundStyle(V3C.ink)
                Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }.frame(maxWidth: .infinity).padding(.vertical, 12).v3Card(18)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(on ? V3C.accent : .clear, lineWidth: 2))
        }.buttonStyle(V3PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
    }
    func rate(_ d: NutGoal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text("Rythme").font(.headline); Spacer(); Text("\(d.goal == "seche" ? "−" : "+") \(Fmt.num(d.rate, 2)) kg par semaine").v3Rounded(17, .bold).foregroundStyle(V3C.accentSoft) }
            NRate(value: d.rate, max: max(0.15, d.max)) { goal(["rate": $0]) }
            HStack { Text("Doucement"); Spacer(); Text(d.goal == "seche" ? "Plus vite, plus dur à tenir" : "Plus vite, avec plus de gras") }.font(.footnote).foregroundStyle(.secondary)
            if d.floored { Text("On ne descend pas sous ce minimum de calories, même si le rythme le demanderait.").font(.footnote).foregroundStyle(.secondary) }
        }.padding(18).v3Card()
    }
    /// Tes pesées, puis là où ce rythme t'emmène en 12 semaines.
    func projection(_ d: NutGoal) -> some View {
        let all = (d.past + d.plan).map(\.kg), lo = (all.min() ?? 0) - 1, hi = (all.max() ?? 1) + 1
        let day = { (t: Double) in Date(timeIntervalSince1970: t / 1000) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack { Text("Dans 12 semaines").font(.headline); Spacer(); Text("≈ \(Fmt.num(d.plan.last?.kg ?? 0)) kg").v3Rounded(17, .bold).foregroundStyle(V3C.accentSoft) }
            Chart {
                ForEach(Array(d.past.enumerated()), id: \.offset) { _, p in
                    LineMark(x: .value("Date", day(p.t)), y: .value("Poids", p.kg), series: .value("s", "passé")).foregroundStyle(V3C.ink.opacity(0.7)).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    PointMark(x: .value("Date", day(p.t)), y: .value("Poids", p.kg)).foregroundStyle(V3C.ink.opacity(0.7)).symbolSize(24)
                }
                ForEach(Array(d.plan.enumerated()), id: \.offset) { _, p in
                    LineMark(x: .value("Date", day(p.t)), y: .value("Poids", p.kg), series: .value("s", "prévu")).foregroundStyle(V3C.accent).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 6]))
                }
            }.chartYScale(domain: lo...hi).frame(height: 150)
            Text("En trait plein, tes pesées. En pointillé, ce rythme s'il est tenu : la vraie courbe zigzague toujours.").font(.footnote).foregroundStyle(.secondary)
        }.padding(18).v3Card()
    }
    func toggle(_ t: String, _ s: String, _ v: Bool, _ f: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { v }, set: { f($0) })) { VStack(alignment: .leading, spacing: 1) { Text(t).font(.system(size: 16, weight: .semibold)); Text(s).font(.footnote).foregroundStyle(.secondary) } }.tint(V3C.accent).padding(.horizontal, 16).padding(.vertical, 10)
    }

    func gauge(_ r: R) -> some View {
        let scale = max(r.tdee, r.kcal, 1) * 1.08
        return VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                let W = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(V3C.fill)
                    HStack(spacing: 2) {
                        Rectangle().fill(V3C.accent).frame(width: max(0, W * r.bmr / scale))
                        Rectangle().fill(Color.blue).frame(width: max(0, W * r.neat / scale))
                        Rectangle().fill(V3C.green).frame(width: max(0, W * r.sport / scale))
                    }.clipShape(Capsule())
                    Rectangle().fill(V3C.ink).frame(width: 3, height: 22).offset(x: min(W - 3, W * r.kcal / scale))
                }
            }.frame(height: 14)
            HStack(spacing: 12) {
                legend(V3C.accent, "Repos \(n(r.bmr))"); legend(.blue, "Journée \(n(r.neat))"); legend(V3C.green, "Sport \(n(r.sport))")
            }.font(.caption2).foregroundStyle(.secondary)
        }.padding(.top, 6)
    }
    func legend(_ c: Color, _ t: String) -> some View { HStack(spacing: 4) { Circle().fill(c).frame(width: 7, height: 7); Text(t) } }
    func macro(_ c: Color, _ v: String, _ l: String) -> some View {
        HStack(spacing: 8) { Circle().fill(c).frame(width: 9, height: 9); Text(v).v3Rounded(15, .bold); Text(l).font(.footnote).foregroundStyle(.secondary) }
    }
    func poste(_ c: Color, _ tag: String, _ t: String, _ v: Double, _ tdee: Double, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 6)
            VStack(alignment: .leading, spacing: 3) {
                HStack { Text(tag.uppercased()).font(.caption2.weight(.bold)).foregroundStyle(c); Spacer(); Text("\(Int((v / max(tdee, 1) * 100).rounded())) %").font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                HStack(alignment: .firstTextBaseline) { Text(t).font(.subheadline.weight(.semibold)); Spacer(); Text("\(n(v)) kcal").v3Rounded(17, .bold) }
                Text(d).font(.caption).foregroundStyle(.secondary)
            }
        }.padding(14).v3Card(20)
    }
    @ViewBuilder func meals(_ c: V3Store.CalIn, _ r: R) -> some View {
        let ms = Self.meals[c.meals] ?? Self.meals[3]!
        let tw = ms.reduce(0) { $0 + $1.2 }
        let snacks = ms.filter { $0.3 }.count, mains = max(1, ms.filter { !$0.3 }.count)
        let pSnack = (r.p * 0.1).rounded(), pMain = ((r.p - pSnack * Double(snacks)) / Double(mains)).rounded()
        let rows: [(String, String, Double, Int, Double, Double, Double)] = ms.map { m in
            let k = (r.kcal * m.2 / tw).rounded(), pp = m.3 ? pSnack : pMain
            let rest = max(0, k - pp * 4), share = rest / max(1, r.f * 9 + r.carb * 4)
            return (m.0, m.1, k, Int((m.2 / tw * 100).rounded()), pp, (r.f * share).rounded(), (r.carb * share).rounded())
        }
        V3Header("Tes repas")
        V3Group {
            V3StepRow(icon: "fork.knife", title: "Répartis en", value: "\(c.meals) repas", minus: { set { $0.meals = max(1, $0.meals - 1) } }, plus: { set { $0.meals = min(7, $0.meals + 1) } })
        }
        VStack(spacing: 0) {
            Chart(Array(rows.enumerated()), id: \.offset) { i, m in
                SectorMark(angle: .value("k", m.2), innerRadius: .ratio(0.7), angularInset: 1.5).foregroundStyle(Self.mcol[i % Self.mcol.count])
            }.frame(height: 170)
            .overlay { VStack(spacing: 0) { Text(n(r.kcal)).v3Rounded(22, .bold); Text("kcal en \(c.meals) repas").font(.caption2).foregroundStyle(.secondary) } }
            .padding(.vertical, 12)
            ForEach(Array(rows.enumerated()), id: \.offset) { i, m in
                Divider()
                HStack(spacing: 12) {
                    Circle().fill(Self.mcol[i % Self.mcol.count]).frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.1).font(.caption2).foregroundStyle(.secondary)
                        Text(m.0).font(.subheadline.weight(.semibold))
                        HStack(spacing: 8) {
                            Text("\(n(m.4)) g prot.").foregroundStyle(Self.cP); Text("\(n(m.5)) g lip.").foregroundStyle(Self.cF); Text("\(n(m.6)) g gluc.").foregroundStyle(Self.cC)
                        }.font(.caption2.weight(.semibold))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) { Text(n(m.2)).v3Rounded(17, .bold); Text("\(m.3) %").font(.caption2).foregroundStyle(.secondary) }
                }.padding(.vertical, 10)
            }
        }.padding(.horizontal, 16).padding(.bottom, 4).v3Card()
    }
}

// MARK: - Coach

/// Une question pour Claude, avec tes séances et ton programme déjà résumés.
struct V3CoachPage: View {
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var q = ""
    @State private var loaded = false
    @State private var copied = false
    @FocusState private var focus: Bool
    var body: some View {
        V3Page(title: "Coach") {
            Text("Ta question part chez Claude avec tes dernières séances, tes records et ton programme. Tu n'as rien à réexpliquer.")
                .font(.subheadline).foregroundStyle(.secondary)
            V3Header("Idées de questions")
            VStack(spacing: 8) {
                ForEach(store.coach?.quick ?? [], id: \.self) { s in
                    Button { UISelectionFeedbackGenerator().selectionChanged(); withAnimation(.spring(response: 0.3)) { q = s } } label: {
                        HStack { Text(s).font(.subheadline).multilineTextAlignment(.leading).foregroundStyle(V3C.ink); Spacer(); Image(systemName: "arrow.up.left").font(.caption.weight(.bold)).foregroundStyle(V3C.accentSoft) }
                            .padding(14).v3Card(18)
                    }.buttonStyle(V3PressStyle())
                }
            }
            V3Header("Ta question")
            TextField("Écris ta question…", text: $q, axis: .vertical).lineLimit(3...8).focused($focus)
                .padding(16).v3Card()
            Button {
                focus = false; UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                ui.command("coachprompt", q, extra: ["open": true])
            } label: { Label("Demander à Claude", systemImage: "sparkles") }.buttonStyle(V3PrimaryStyle(height: 52))
            Button {
                focus = false; ui.command("coachprompt", q.isEmpty ? "(écris ta question ici)" : q, extra: ["open": false])
            } label: { Label(copied ? "Résumé copié ✓" : "Copier mon résumé", systemImage: copied ? "checkmark" : "doc.on.doc").font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 48) }
                .buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true)
            Text("Le bouton ouvre Claude avec ta question déjà écrite (et la copie, au cas où). Pour tes sorties course et vélo, Claude peut aussi lire ton Strava.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear { ui.command("coach") }
        .onReceive(store.$coach) { c in if let c, !loaded { q = c.q; loaded = true } }
        .onChange(of: store.coachPrompt) { _, cp in
            guard let cp, !cp.p.isEmpty else { return }
            UIPasteboard.general.string = cp.p
            if cp.open, let s = String(cp.p.prefix(6000)).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let u = URL(string: "https://claude.ai/new?q=" + s) {
                UIApplication.shared.open(u)
            } else {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                withAnimation { copied = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { copied = false } }
            }
        }
    }
}


// MARK: - Mot de passe et administration

struct V3SecurityPage: View {
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var old = ""
    @State private var new1 = ""
    @State private var new2 = ""
    @State private var adName = ""
    @State private var adU = ""
    @State private var adPw = ""
    @State private var rsU = ""
    @State private var rsPw = ""
    @State private var busy = ""
    @State private var msg: (String, Bool)?
    @State private var users: [V3Store.AdUser]?
    var admin: Bool { store.acct?.admin ?? false }
    func run(_ a: String, _ extra: [String: Any] = [:]) { busy = a; msg = nil; UIImpactFeedbackGenerator(style: .light).impactOccurred(); ui.command("acctx", a, extra: extra) }
    var body: some View {
        V3Page(title: admin ? "Sécurité" : "Mot de passe") {
            if let m = msg {
                Label(m.0, systemImage: m.1 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").font(.subheadline.weight(.semibold))
                    .foregroundStyle(m.1 ? V3C.green : .red).padding(14).frame(maxWidth: .infinity, alignment: .leading).v3Card(18)
            }
            V3Header("Changer mon mot de passe")
            VStack(spacing: 0) {
                SecureField("Mot de passe actuel", text: $old).textContentType(.password).frame(minHeight: 50)
                Divider()
                SecureField("Nouveau (8 caractères min.)", text: $new1).textContentType(.newPassword).frame(minHeight: 50)
                Divider()
                SecureField("Confirme le nouveau", text: $new2).textContentType(.newPassword).frame(minHeight: 50)
            }.padding(.horizontal, 16).v3Card()
            if !new2.isEmpty && new1 != new2 { Text("Les deux mots de passe ne correspondent pas.").font(.footnote).foregroundStyle(.red) }
            Button { run("pw", ["old": old, "pass": new1]) } label: { HStack { if busy == "pw" { ProgressView().tint(.white) }; Text("Changer le mot de passe") } }
                .buttonStyle(V3PrimaryStyle(height: 50)).disabled(old.isEmpty || new1.count < 8 || new1 != new2 || !busy.isEmpty)
                .opacity(old.isEmpty || new1.count < 8 || new1 != new2 ? 0.55 : 1)
            if admin {
                V3Header("Profils sur ton serveur")
                VStack(alignment: .leading, spacing: 8) {
                    if let us = users {
                        ForEach(us, id: \.self) { u in
                            HStack { Text(u.name).font(.subheadline.weight(.semibold)); Text("@" + u.u).font(.footnote).foregroundStyle(.secondary); Spacer(); if u.admin { Text("admin").font(.caption2.weight(.bold)).foregroundStyle(V3C.accentSoft) } }
                        }
                    } else { ProgressView().frame(maxWidth: .infinity) }
                }.padding(16).v3Card()
                V3Header("Créer un profil")
                VStack(spacing: 0) {
                    TextField("Prénom", text: $adName).frame(minHeight: 50)
                    Divider()
                    TextField("Pseudo", text: $adU).textInputAutocapitalization(.never).autocorrectionDisabled().frame(minHeight: 50)
                    Divider()
                    SecureField("Mot de passe provisoire", text: $adPw).textContentType(.newPassword).frame(minHeight: 50)
                }.padding(.horizontal, 16).v3Card()
                Button { run("adcreate", ["name": adName, "u": adU, "pass": adPw]) } label: { Text("Créer le profil").font(.headline).frame(maxWidth: .infinity).frame(height: 48) }
                    .buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true).disabled(adName.isEmpty || adU.isEmpty || adPw.count < 6 || !busy.isEmpty)
                V3Header("Réinitialiser un mot de passe")
                VStack(spacing: 0) {
                    TextField("Pseudo", text: $rsU).textInputAutocapitalization(.never).autocorrectionDisabled().frame(minHeight: 50)
                    Divider()
                    SecureField("Nouveau mot de passe", text: $rsPw).textContentType(.newPassword).frame(minHeight: 50)
                }.padding(.horizontal, 16).v3Card()
                Button { run("adreset", ["u": rsU, "pass": rsPw]) } label: { Text("Changer son mot de passe").font(.headline).frame(maxWidth: .infinity).frame(height: 48) }
                    .buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true).disabled(rsU.isEmpty || rsPw.count < 6 || !busy.isEmpty)
            }
        }
        .onAppear { if admin { ui.command("acctx", "adlist") } }
        .onChange(of: store.acctRes) { _, r in
            guard let r, r.a != "invite" else { return }
            if r.a == "adlist" && r.ok { users = r.users ?? []; return }
            busy = ""
            msg = (r.msg.isEmpty ? (r.ok ? "C'est fait" : "Erreur") : r.msg, r.ok)
            UINotificationFeedbackGenerator().notificationOccurred(r.ok ? .success : .error)
            if r.ok {
                switch r.a {
                case "pw": old = ""; new1 = ""; new2 = ""
                case "adcreate": adName = ""; adU = ""; adPw = ""; ui.command("acctx", "adlist")
                case "adreset": rsU = ""; rsPw = ""
                default: break
                }
            }
        }
    }
}
