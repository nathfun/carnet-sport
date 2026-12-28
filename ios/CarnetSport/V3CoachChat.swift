import SwiftUI

// MARK: - Coach : discussion, accord et réglages de l'IA (moteur : coachia.js, serveur : worker/coach.js)

struct CoachSt: Decodable, Equatable {
    let ready, allowed, ok, health, food: Bool; let mail, profil: Bool?; let age: String?; let tier, left: Int; let resets: Double
    var usage: String {
        let d = CoachC.day(resets, "d MMMM")
        switch tier {
        case 0: return "Ton mois repart le \(d)"
        case 1: return "Tu l'utilises beaucoup. Il reprend en entier le \(d)."
        default: return "Il reprend en entier le \(d). D'ici là : \(left > 0 ? "encore \(left) message\(left > 1 ? "s" : "") aujourd'hui" : "de nouveaux messages demain")."
        }
    }
}
struct CoachDone: Decodable { let ia: Bool }
struct CoachLog: Decodable {
    struct Ex: Decodable, Hashable { let n: String; let sets: Int; let reps: String; let rest: Int }
    struct Sess: Decodable, Hashable { let name: String; let day, min: Int; let ex: [Ex] }
    /// `prog` : un programme à valider. `sess` reste vide tant qu'il n'est pas écrit.
    struct Act: Decodable, Hashable { let t, s, r: String; let prog: Bool?; let sess: [Sess]? }
    struct Msg: Decodable, Identifiable, Hashable { let i: Int; let me: Bool; let t: String; let at: Double; let done: Bool; let acts: [Act]; var id: String { "\(Int(at))-\(me)" }
        var program: Act? { acts.first { $0.prog == true } }
        var unwritten: Bool { !done && program.map { ($0.sess ?? []).isEmpty } == true }
    }
    let list: [Msg]; let st: CoachSt
}

@MainActor final class CoachAI: ObservableObject {
    static let shared = CoachAI()
    @Published var st: CoachSt?
    /// Pourquoi la discussion n'est pas là. Vide quand tout va bien, ou tant qu'on n'a pas encore demandé.
    @Published var problem = ""
    private var at = Date.distantPast
    func reset() { st = nil; problem = ""; at = .distantPast }
    /// L'IA est branchée et ouverte à ce compte. Sinon l'app n'en parle pas du tout.
    var open: Bool { st?.ready == true && st?.allowed == true && st?.mail != false }
    func load(_ force: Bool = false) async {
        guard force || st == nil || Date().timeIntervalSince(at) > 600 else { return }
        at = Date()
        do {
            let v = try await Nut.shared.call(CoachSt.self, "coachiastatus", wait: 20); st = v
            let who = V3Store.shared.data?.user.handle ?? ""
            problem = !v.ready ? "La discussion n'est pas encore branchée sur le serveur." : !v.allowed ? "La discussion n'est pas encore ouverte pour @\(who). Pendant les tests, l'administrateur autorise chaque compte dans Outils, Coach, Réglages." : v.mail == false ? "Confirme ton e-mail pour discuter avec Braizy : ouvre le lien reçu, ou redemande-le dans Réglages, Compte." : ""
        } catch { at = .distantPast; if st == nil { problem = error.localizedDescription } }
    }
    func consent(_ on: Bool, health: Bool, food: Bool, profil: Bool, age: String) async throws { st = try await Nut.shared.call(CoachSt.self, "coachiaok", ["on": on, "health": health, "food": food, "profil": profil, "age": age], wait: 25) }
}

private let coachDays = ["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"]

struct V3CoachChat: View {
    /// D'où vient la question : « day:id », « workout » ou rien.
    let on: String
    @ObservedObject private var ai = CoachAI.shared
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var list: [CoachLog.Msg] = []
    @State private var text = ""
    @State private var sending = ""
    @State private var error = ""
    @State private var applying: Int?
    @State private var clear = false
    /// Le programme en train d'être écrit (heure du message), et le choix « planifier » de l'aperçu.
    @State private var writing: Double?
    @State private var plan = true
    @State private var replacing: CoachLog.Msg?
    @State private var consent = false
    @State private var loaded = false
    @State private var report: CoachLog.Msg?
    @State private var reported: Set<String> = []
    @FocusState private var focus: Bool
    /// L'attitude de la flamme : elle écoute, réfléchit, puis parle.
    @State private var mood = V3Mood.salut
    @State private var calmer: Task<Void, Never>?
    private var ideas: [String] {
        if on == "workout" { return ["Je suis fatigué, j'adapte quoi ?", "Cet exercice me gêne", "Il me reste 20 minutes"] }
        if on.hasPrefix("day:") { return ["Pourquoi j'ai baissé à la fin ?", "Je change quoi la prochaine fois ?", "C'était une bonne séance ?"] }
        return ["Pourquoi je stagne ?", "Crée-moi un programme", "J'ai mal quelque part"]
    }
    var body: some View {
        NavigationStack {
            Group {
                if let s = ai.st, !s.ok { V3CoachConsentBody(manage: false) { } }
                else { chat }
            }
            .background(V3Background())
            .navigationTitle("Braizy").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                if !list.isEmpty { ToolbarItem(placement: .primaryAction) { Menu { Button(role: .destructive) { clear = true } label: { Label("Effacer la discussion et les textes", systemImage: "trash") } } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("Plus d'options") } }
            }
        }
        .preferredColorScheme(V3C.scheme).tint(V3C.accent).presentationDragIndicator(.visible)
        .task {
            if let v = await nut.get(CoachLog.self, "coachialog") { list = v.list; settle(v.list.isEmpty ? .salut : rested, after: 0) }
            loaded = true; await ai.load(true)
            if ai.st == nil { error = "Pas de connexion avec ton coach. Tes messages déjà reçus restent là." }
        }
        .confirmationDialog("Tout effacer ?", isPresented: $clear, titleVisibility: .visible) {
            Button("Effacer", role: .destructive) { Task { if let v = await nut.get(CoachLog.self, "coachiaclear") { withAnimation { list = v.list }; settle(.salut, after: 0); nut.rev += 1 } } }
            Button("Annuler", role: .cancel) {}
        } message: { Text("La discussion, les analyses et les bilans écrits par l'IA seront effacés de ton compte. Les analyses calculées restent.") }
        .confirmationDialog("Remplacer tes séances actuelles par ce programme ?", isPresented: Binding(get: { replacing != nil }, set: { if !$0 { replacing = nil } }), titleVisibility: .visible, presenting: replacing) { m in
            Button("Remplacer", role: .destructive) { apply(m.i, mode: "replace") }
            Button("Annuler", role: .cancel) {}
        } message: { _ in Text("Tes modèles de séance actuels et leur planning seront retirés. Ton historique ne bouge pas.") }
        .sheet(isPresented: $consent) { V3CoachConsent() }
        .alert("Signaler cette réponse ?", isPresented: Binding(get: { report != nil }, set: { if !$0 { report = nil } }), presenting: report) { m in
            Button("Signaler", role: .destructive) { flag(m) }
            Button("Annuler", role: .cancel) {}
        } message: { _ in Text("Le texte de cette réponse et ton pseudo seront envoyés à l'équipe de l'app. Tes propres messages ne partent pas.") }
    }
    /// Une réponse déplacée ou dangereuse arrive chez l'administrateur, dans « Messages reçus ».
    func reportButton(_ m: CoachLog.Msg) -> some View {
        let sent = reported.contains(m.id)
        return Button { report = m } label: {
            Label(sent ? "Réponse signalée, merci" : "Signaler cette réponse", systemImage: sent ? "checkmark" : "flag")
                .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4).frame(minHeight: 32)
        }.buttonStyle(.plain).disabled(sent)
    }
    func flag(_ m: CoachLog.Msg) {
        error = ""
        Task { @MainActor in
            do {
                _ = try await Social.shared.call("/social/feedback", "POST", ["txt": "Réponse du coach signalée : " + String(m.t.prefix(1600)), "info": "Coach IA"])
                reported.insert(m.id); Haptic.note(.success)
            } catch { self.error = error.localizedDescription; Haptic.note(.error) }
        }
    }

    var chat: some View { VStack(spacing: 0) { flame; thread } }
    private var thread: some View {
        ScrollViewReader { sc in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if list.isEmpty && sending.isEmpty && loaded { hello }
                    ForEach(Array(list.enumerated()), id: \.element.id) { k, m in
                        if k == 0 || m.at - list[k - 1].at > 6 * 3_600_000 { Text(CoachC.day(m.at, "EEEE d MMMM, HH:mm")).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 8) }
                        bubble(m.t, me: m.me)
                        if let p = m.program { program(m, p) } else if !m.acts.isEmpty { acts(m) }
                        if !m.me && k == list.count - 1 { reportButton(m) }
                    }
                    if !sending.isEmpty { bubble(sending, me: true); Text("Braizy réfléchit…").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4) }
                    if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(CoachC.watch).padding(.horizontal, 4).fixedSize(horizontal: false, vertical: true) }
                    Color.clear.frame(height: 1).id("fin")
                }.padding(.horizontal, 16).padding(.vertical, 14)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: list.count) { _, _ in withAnimation { sc.scrollTo("fin", anchor: .bottom) } }
            .onChange(of: sending) { _, _ in withAnimation { sc.scrollTo("fin", anchor: .bottom) } }
            .onChange(of: loaded) { _, _ in sc.scrollTo("fin", anchor: .bottom) }
        }
        .v3BottomBar(bar)
    }
    /// Une seule flamme, en haut. Plus petite quand le clavier est ouvert.
    private var flame: some View {
        V3Mascot(mood: mood, height: focus ? 64 : 112, arms: true).frame(maxWidth: .infinity).padding(.top, 10).padding(.bottom, 6)
            .animation(V3Motion.pass, value: focus)
    }
    /// Son attitude au calme, d'après le dernier message de la personne.
    private var rested: V3Mood { MascotEar.gentle(list.last { $0.me }?.t ?? "") ? .attentive : .present }
    /// Change d'attitude maintenant ou dans `after` secondes. Un nouveau changement annule celui qui attendait.
    private func settle(_ m: V3Mood, after: Double) {
        calmer?.cancel()
        guard after > 0 else { mood = m; return }
        calmer = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(after * 1_000_000_000))
            if !Task.isCancelled { mood = m }
        }
    }
    /// La réponse arrive d'un coup : elle parle à peu près le temps de la lire, huit secondes au plus.
    private func speak(_ answer: String) {
        guard rested != .attentive else { settle(.attentive, after: 0); return }
        settle(.parle, after: 0); settle(.present, after: min(8, max(2, Double(answer.count) / 40)))
    }
    var hello: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(on == "workout" ? "On adapte ta séance ?" : on.isEmpty ? "Je t'écoute" : "On parle de cette séance ?").font(.title2.weight(.bold))
            Text("Moi, c'est Braizy, ton coach IA. Je connais tes séances, tes charges et ton programme. Quand je propose un changement, c'est toi qui décides.").foregroundStyle(.secondary)
        }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 14)
    }
    func bubble(_ t: String, me: Bool) -> some View {
        HStack(spacing: 0) {
            if me { Spacer(minLength: 48) }
            Text(t).font(.callout).foregroundStyle(me ? .white : V3C.ink).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 15).padding(.vertical, 11)
                .background(me ? V3C.accent : V3C.fill, in: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: me ? 20 : 6, bottomTrailingRadius: me ? 6 : 20, topTrailingRadius: 20, style: .continuous))
                .accessibilityLabel((me ? "Toi : " : "Braizy : ") + t)
            if !me { Spacer(minLength: 34) }
        }
    }
    func acts(_ m: CoachLog.Msg) -> some View {
        V3Group {
            ForEach(Array(m.acts.enumerated()), id: \.offset) { i, a in
                if i > 0 { V3Divider(inset: 16) }
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) { Text(a.t).font(.subheadline.weight(.semibold)); Text(a.s).font(.footnote).foregroundStyle(.secondary) }
                    Spacer(minLength: 8)
                    Text(a.r).font(.subheadline.weight(.bold)).foregroundStyle(V3C.accentSoft).multilineTextAlignment(.trailing)
                }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.vertical, 10)
            }
            if m.done { Label("C'est fait", systemImage: "checkmark").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.green).padding(.bottom, 14).padding(.top, 4) }
            else { Button(m.acts.count > 1 ? "Appliquer \(m.acts.count) changements" : "Appliquer") { apply(m.i) }.buttonStyle(V3PrimaryStyle(height: 46)).disabled(applying != nil).padding(12) }
        }.padding(.trailing, 34)
    }
    /// L'aperçu d'un programme : tout se lit avant de décider, et rien n'est ajouté sans un appui.
    @ViewBuilder func program(_ m: CoachLog.Msg, _ a: CoachLog.Act) -> some View {
        let sess = a.sess ?? []
        if sess.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                if writing == m.at {
                    HStack(spacing: 12) {
                        ProgressView()
                        VStack(alignment: .leading, spacing: 1) { Text("Braizy écrit ton programme").font(.subheadline.weight(.semibold)); Text("Une trentaine de secondes. Reste sur cette page.").font(.footnote).foregroundStyle(.secondary) }
                    }
                } else {
                    Text(a.s).font(.footnote).foregroundStyle(.secondary)
                    Button("Écrire mon programme") { write(m.at) }.buttonStyle(V3PrimaryStyle(height: 46)).disabled(writing != nil || !sending.isEmpty)
                }
                if ai.st?.age == "18" && ai.st?.profil != true { profileHint }
            }.fixedSize(horizontal: false, vertical: true).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(sess.enumerated()), id: \.offset) { _, s in session(s) }
                Text(a.s).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
                if m.done { Label("C'est dans tes séances", systemImage: "checkmark").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.green).padding(.horizontal, 4) }
                else {
                    Toggle(isOn: $plan) { Text("Planifier chaque semaine").font(.subheadline.weight(.semibold)) }.tint(V3C.accent).padding(.horizontal, 16).padding(.vertical, 10).v3Card()
                    Button("Ajouter à mes séances") { apply(m.i, mode: "add") }.buttonStyle(V3PrimaryStyle(height: 50)).disabled(applying != nil)
                    Button { replacing = m } label: { Text("Remplacer mes séances").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 46) }
                        .buttonStyle(.plain).foregroundStyle(V3C.ink).background(V3C.fill, in: Capsule()).disabled(applying != nil)
                    Text("Quelque chose ne te va pas ? Dis-le à Braizy, il retouche le programme.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
                    if ai.st?.age == "18" && ai.st?.profil != true { profileHint }
                }
            }.fixedSize(horizontal: false, vertical: true)
        }
    }
    private var profileHint: some View {
        Button { consent = true } label: { Text("Adapter aussi à ton âge et à tes mensurations").font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft).multilineTextAlignment(.leading).frame(minHeight: 32) }.buttonStyle(.plain).padding(.horizontal, 4)
    }
    private func session(_ s: CoachLog.Sess) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(s.name).font(.headline)
                Spacer(minLength: 8)
                Text("\(coachDays[min(max(s.day, 0), 6)]) · \(s.min) min").font(.caption.weight(.bold)).foregroundStyle(V3C.accentSoft)
            }
            ForEach(Array(s.ex.enumerated()), id: \.offset) { i, e in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(i + 1)").v3Rounded(13).foregroundStyle(V3C.accentSoft).frame(width: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.n).font(.subheadline.weight(.semibold))
                        Text("\(e.sets) × \(e.reps) · repos \(e.rest) s").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    var bar: some View {
        VStack(spacing: 8) {
            if text.isEmpty && sending.isEmpty && list.count < 2 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(ideas, id: \.self) { q in Button { text = q; send() } label: { Text(q).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 38).background(V3C.fill, in: Capsule()) }.buttonStyle(V3PressStyle()) } }.padding(.horizontal, 14)
                }
            }
            if let s = ai.st, s.tier == 2 { Text(s.usage).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 20) }
            V3GlassGroup { HStack(alignment: .bottom, spacing: 10) {
                TextField("Écris à Braizy", text: $text, axis: .vertical).lineLimit(1...5).focused($focus).padding(.horizontal, 18).padding(.vertical, 13)
                    .onChange(of: text) { _, t in if t.count > 1000 { text = String(t.prefix(1000)) } }
                    .v3Glass(RoundedRectangle(cornerRadius: 24, style: .continuous), interactive: true)
                Button { send() } label: { Image(systemName: "arrow.up").font(.system(size: 18, weight: .bold)).foregroundStyle(.white).frame(width: 48, height: 48).v3Glass(Circle(), tint: V3C.accent, interactive: true) }
                    .buttonStyle(.plain).disabled(!can).opacity(can ? 1 : 0.4).accessibilityLabel("Envoyer")
            } }.padding(.horizontal, 14)
            Text("Réponses écrites par une IA. Elle peut se tromper et ne remplace pas un médecin.").font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 20)
        }.padding(.vertical, 10).foregroundStyle(V3C.ink)
    }
    private var can: Bool { sending.isEmpty && writing == nil && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (ai.st == nil || ai.open) }
    func send() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines); guard sending.isEmpty, writing == nil, !t.isEmpty else { return }
        Haptic.hit(.light); sending = t; text = ""; error = ""; settle(MascotEar.gentle(t) ? .attentive : .pense, after: 0)
        Task { @MainActor in
            do { let v = try await nut.call(CoachLog.self, "coachiachat", ["txt": t, "on": on], wait: 60); list = v.list; ai.st = v.st; Haptic.hit(.soft); speak(v.list.last { !$0.me }?.t ?? ""); if let m = v.list.last, m.unwritten { write(m.at) } }
            catch { self.error = error.localizedDescription; text = t; settle(rested, after: 0); Haptic.note(.error) } // le message revient dans le champ : rien n'est perdu
            sending = ""
        }
    }
    /// La demande est comprise : le programme s'écrit à part, plus longuement. En cas d'échec, le bouton reste pour réessayer.
    func write(_ at: Double) {
        guard writing == nil else { return }
        writing = at; error = ""; settle(.pense, after: 0)
        Task { @MainActor in
            do { let v = try await nut.call(CoachLog.self, "coachiaprog", ["at": at], wait: 170); withAnimation(V3Motion.pass) { list = v.list }; ai.st = v.st; Haptic.note(.success); speak(v.list.first { $0.at == at }?.t ?? "") }
            catch { self.error = error.localizedDescription; settle(rested, after: 0); Haptic.note(.error) }
            writing = nil
        }
    }
    func apply(_ i: Int, mode: String = "") {
        applying = i; error = ""
        Task { @MainActor in
            do { let v = try await nut.call(CoachLog.self, "coachiado", ["i": i, "mode": mode, "plan": plan]); withAnimation { list = v.list }; nut.rev += 1; Haptic.note(.success); if rested != .attentive { settle(.salut, after: 0); settle(.present, after: 1.8) } }
            catch { self.error = error.localizedDescription; Haptic.note(.error) }
            applying = nil
        }
    }
}

// MARK: Accord

struct V3CoachConsent: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var ai = CoachAI.shared
    var body: some View {
        NavigationStack {
            V3CoachConsentBody(manage: ai.st?.ok == true) { dismiss() }.background(V3Background())
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
        }.preferredColorScheme(V3C.scheme).presentationDragIndicator(.visible)
    }
}
struct V3CoachConsentBody: View {
    let manage: Bool
    let done: () -> Void
    @ObservedObject private var ai = CoachAI.shared
    @State private var health = false
    @State private var food = false
    @State private var profil = false
    /// « 15 » (15 à 17 ans) ou « 18 ». Vide : pas encore indiqué.
    @State private var age = ""
    @State private var busy = false
    @State private var error = ""
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CoachMark(size: 60)
                Text(manage ? "Ce que ton coach envoie à l'IA" : "Avant de commencer avec ton coach").font(.system(size: 30, weight: .bold)).tracking(-0.4)
                Text("Pour te répondre et écrire ses analyses, l'app envoie une partie de tes données à Claude, l'IA de la société Anthropic, aux États-Unis.").foregroundStyle(.secondary)
                box("Ce qui est envoyé", ["Tes séances, charges, records, ressentis et notes", "La distance et la durée de tes courses", "Ton objectif, ton programme, ton matériel et tes préférences", "Ton point sensible, si tu en as noté un", "Ce que tu écris au coach"], yes: true)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Ton âge").font(.headline)
                    Picker("Ton âge", selection: $age) { Text("15 à 17 ans").tag("15"); Text("18 ans ou plus").tag("18") }.pickerStyle(.segmented)
                    Text(age == "15" ? "Ton coach reste prudent : pas de calories, pas de compléments, pas de charge maximale. Ton profil, ton poids, ton cardio et tes repas ne partent pas. Parles-en avec un parent." : "Il sert à adapter les conseils. L'app est réservée aux 15 ans et plus.").font(.footnote).foregroundStyle(.secondary)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                if age != "15" { V3Group {
                    option("Âge, taille, sexe et mensurations", "Pour des programmes adaptés à toi. Facultatif.", $profil); V3Divider(inset: 18)
                    option("Poids et fréquence cardiaque", "Pour des conseils plus précis. Facultatif.", $health); V3Divider(inset: 18)
                    option("Protéines de tes repas", "Pour le bilan de la semaine. Facultatif.", $food)
                } }
                box("Ce qui ne part jamais", ["Ton nom, ton pseudo, ton e-mail et ton mot de passe", "Tes photos et tes tracés GPS"], yes: false)
                if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
                Button(manage ? "Enregistrer" : "Accepter et commencer") { go(true) }.buttonStyle(V3PrimaryStyle(height: 56)).disabled(busy || age.isEmpty).opacity(age.isEmpty ? 0.5 : 1)
                if manage { Button("Arrêter l'envoi à l'IA") { go(false) }.buttonStyle(CoachSoftButton()).disabled(busy) }
                Text(manage ? "Si tu arrêtes, l'app continue à calculer tes analyses sur ton iPhone. Pour effacer aussi la discussion, utilise « Effacer ses souvenirs et ses analyses »." : "Sans accord, rien n'est envoyé et l'app continue à calculer tes analyses sur ton iPhone. Tu peux arrêter et tout effacer quand tu veux dans Mon coach.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.fixedSize(horizontal: false, vertical: true).padding(20)
        }
        .foregroundStyle(V3C.ink)
        .onAppear { profil = ai.st?.profil ?? false; health = ai.st?.health ?? false; food = ai.st?.food ?? false; age = ai.st?.age ?? "" }
    }
    func box(_ t: String, _ L: [String], yes: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(t).font(.headline)
            ForEach(L, id: \.self) { x in
                HStack(alignment: .firstTextBaseline, spacing: 12) { Image(systemName: yes ? "checkmark" : "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(yes ? V3C.green : .secondary).frame(width: 18); Text(x).font(.callout).foregroundStyle(yes ? V3C.ink : .secondary) }
            }
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    func option(_ t: String, _ s: String, _ v: Binding<Bool>) -> some View {
        Toggle(isOn: v) { VStack(alignment: .leading, spacing: 1) { Text(t).font(.callout); Text(s).font(.footnote).foregroundStyle(.secondary) } }.tint(V3C.accent).padding(.horizontal, 18).padding(.vertical, 10)
    }
    func go(_ on: Bool) {
        busy = true; error = ""
        Task { @MainActor in
            do { try await ai.consent(on, health: on && health && age == "18", food: on && food && age == "18", profil: on && profil && age == "18", age: age); Haptic.note(.success); done() } catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: Administrateur : qui peut tester, et combien ça coûte

struct CoachAdminSection: View {
    struct Info: Decodable { let ready: Bool; let users: [String]; let cost, cap: Double; let n: Int }
    @ObservedObject private var nut = Nut.shared
    @State private var d: Info?
    @State private var name = ""
    @State private var error = ""
    private func money(_ v: Double) -> String { Fmt.num(v, v < 1 ? 3 : 2) + " $" }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            V3Header("Coach IA (toi seul le vois)")
            VStack(alignment: .leading, spacing: 12) {
                if let d {
                    Label(d.ready ? "Clé branchée" : "Clé pas encore branchée", systemImage: d.ready ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").foregroundStyle(d.ready ? V3C.green : CoachC.watch).font(.subheadline.weight(.semibold))
                    Text("Ce mois-ci : \(money(d.cost)) sur \(money(d.cap)), \(d.n) réponse\(d.n > 1 ? "s" : "")").font(.subheadline)
                    Text("Comptes autorisés à tester, en plus du tien").font(.footnote).foregroundStyle(.secondary)
                    ForEach(d.users, id: \.self) { u in HStack { Text("@" + u).font(.subheadline.weight(.semibold)); Spacer(); Button("Retirer") { run(u, false) }.font(.subheadline).foregroundStyle(.red) } }
                    HStack { TextField("Pseudo", text: $name).textInputAutocapitalization(.never).autocorrectionDisabled(); Button("Autoriser") { run(name, true) }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).disabled(name.isEmpty) }
                } else if error.isEmpty { ProgressView() }
                if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
        }.task { await load([:]) }
    }
    func run(_ u: String, _ on: Bool) { Task { await load(["u": u, "on": on]); if error.isEmpty { name = "" } } }
    func load(_ a: [String: Any]) async { error = ""; do { d = try await nut.call(Info.self, "coachiaadmin", a, wait: 25) } catch { self.error = error.localizedDescription } }
}
