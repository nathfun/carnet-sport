import SwiftUI
import WebKit

/// Premiers réglages, et création du compte administrateur. La connexion et la création de compte sont dans V3Welcome.
/// Les champs sont remplis dans la page web cachée, qui garde toute la logique (serveur, synchro).
struct V3Auth: View {
    let status: Dashboard.Login
    @State private var name = ""
    @State private var email = ""
    @State private var user = ""
    @State private var pass = ""
    @State private var pass2 = ""
    @State private var by = ""
    @State private var h = ""
    @State private var w = ""
    @State private var goal = ""
    @State private var obj = ""
    @State private var prog = "beg"
    @State private var sex = ""
    @State private var freq = 3
    @State private var healthOK = false
    @State private var aims: Set<String> = []
    static let aimList: [(String, String, String)] = [("muscle", "💪", "Prendre du muscle"), ("force", "🏋️", "Gagner en force"), ("perte", "🔥", "Perdre du poids"), ("forme", "🌱", "Me remettre en forme"), ("endurance", "🫀", "Endurance"), ("course", "🏁", "Préparer une course")]
    @State private var sending = false
    @State private var failure = false
    @State private var mode = ""
    @FocusState private var focus: Field?
    enum Field { case name, email, user, pass, pass2 }
    private var m: String { status.mode ?? "login" }

    var body: some View {
        ZStack {
            V3Background()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if m == "setup" { setup } else {
                        card
                        if m != "forgot" { V3ConsentLine() }
                    }
                    if !status.error.isEmpty { Label(status.error, systemImage: "exclamationmark.triangle.fill").font(.subheadline).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
                    if failure { Text("Connexion indisponible. Réessaie, ou passe par la version complète.").font(.footnote).foregroundStyle(.secondary) }
                    if m != "setup" { links }
                }
                .padding(.horizontal, 22).padding(.top, 40).padding(.bottom, 60)
                .frame(maxWidth: 520).frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .foregroundStyle(V3C.ink)
        .preferredColorScheme(V3C.scheme)
        .tint(V3C.accent)
        .onAppear(perform: load)
        .onChange(of: m) { _, _ in load(); failure = false }
        .animation(V3Motion.pass, value: m)
    }

    func load() {
        guard mode != m else { return }
        mode = m
        if let v = status.name, !v.isEmpty { name = v }
        if let v = status.u, !v.isEmpty { user = v }
        if let v = status.email, !v.isEmpty { email = v }
        if let v = status.by, !v.isEmpty { by = v }
        if m == "setup" {   // déjà donnés à la création du compte
            if by.isEmpty { by = UserDefaults.standard.string(forKey: "signupYear") ?? "" }
            if sex.isEmpty { sex = UserDefaults.standard.string(forKey: "signupSex") ?? "" }
        }
        if let v = status.h, !v.isEmpty { h = v }
        if let v = status.w, !v.isEmpty { w = v }
    }

    var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image("LaunchLogo").resizable().scaledToFit().frame(width: 64, height: 64)
                .padding(14).background(LinearGradient(colors: V3C.gradient, startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: V3C.accent.opacity(0.45), radius: 20, y: 8)
            Text(m == "setup" ? "Bienvenue" : AppMode.name).font(.subheadline.weight(.bold)).foregroundStyle(V3C.accentSoft)
            Text(status.title ?? "Connexion").font(.largeTitle.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
            if let l = status.lead, !l.isEmpty { Text(l).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }

    // MARK: connexion, création, première fois

    @ViewBuilder var card: some View {
        if m == "noinvite" {
            Text("Demande-lui de t'envoyer le lien depuis Réglages › Compte › Inviter un ami, puis ouvre-le sur cet iPhone.")
                .font(.subheadline).foregroundStyle(.secondary).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        } else {
            VStack(spacing: 0) {
                if m == "forgot" {
                    input("E-mail de ton compte", $email, .email, content: .emailAddress).keyboardType(.emailAddress)
                } else {
                    if m != "login" { input("Prénom", $name, .name, content: .givenName); Divider() }
                    if m == "register" { input("E-mail", $email, .email, content: .emailAddress).keyboardType(.emailAddress); Divider() }
                    input(m == "login" ? "Pseudo ou e-mail" : (AppMode.solo ? "Pseudo" : "Pseudo (visible par tes amis)"), $user, .user, content: .username)
                    Divider()
                    secure(m == "login" ? "Mot de passe" : "Mot de passe (8 caractères min.)", $pass, .pass, content: m == "login" ? .password : .newPassword)
                    if m == "register" { Divider(); secure("Confirme le mot de passe", $pass2, .pass2, content: .newPassword) }
                }
            }
            .padding(.horizontal, 16).v3Card()
            Button(action: submit) {
                HStack(spacing: 8) {
                    if busy { ProgressView().tint(.white) }
                    Text(busy ? (m == "login" ? "Connexion…" : m == "forgot" ? "Envoi…" : "Création…") : (m == "login" ? "Me connecter" : m == "forgot" ? "Recevoir le lien" : "Créer mon compte"))
                }
            }
            .buttonStyle(V3PrimaryStyle(height: 54))
            .disabled(busy || !ready).opacity(ready ? 1 : 0.55)
            if m == "claim" { Text("Une copie de tes données d'avant reste sur le serveur, au cas où.").font(.footnote).foregroundStyle(.secondary) }
        }
    }
    private var busy: Bool { status.busy || sending }
    private var ready: Bool {
        switch m {
        case "login": return !user.isEmpty && !pass.isEmpty
        case "forgot": return email.contains("@") && email.contains(".")
        case "register": return !name.isEmpty && email.contains("@") && !user.isEmpty && pass.count >= 8 && pass == pass2
        default: return !user.isEmpty && pass.count >= 8
        }
    }
    func input(_ title: String, _ b: Binding<String>, _ f: Field, content: UITextContentType) -> some View {
        TextField(title, text: b).textContentType(content).autocorrectionDisabled().textInputAutocapitalization(f == .name ? .words : .never)
            .focused($focus, equals: f).submitLabel(m == "forgot" ? .send : .next)
            .onSubmit { if m == "forgot" { submit() } else { focus = f == .name ? (m == "register" ? .email : .user) : f == .email ? .user : .pass } }
            .frame(minHeight: 52)
    }
    func secure(_ title: String, _ b: Binding<String>, _ f: Field, content: UITextContentType) -> some View {
        SecureField(title, text: b).textContentType(content).focused($focus, equals: f)
            .submitLabel(m == "register" && f == .pass ? .next : .go)
            .onSubmit { if m == "register" && f == .pass { focus = .pass2 } else { submit() } }
            .frame(minHeight: 52)
    }

    @ViewBuilder var links: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(status.links ?? [], id: \.self) { l in
                Button { Haptic.select(); click("[data-au=mode][data-v=\"\(l.v)\"]") } label: { Text(l.t).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft) }
            }
        }.padding(.top, 6)
    }

    // MARK: premiers réglages

    var setup: some View {
        let sp = Set(status.sports ?? [])
        return VStack(alignment: .leading, spacing: 16) {
            Text("Quelques infos pour adapter l'app à toi. Tout se modifie ensuite dans Réglages.").font(.subheadline).foregroundStyle(.secondary)
            V3Header("Tes sports")
            HStack(spacing: 10) {
                ForEach([("gym", "🏋️", "Muscu"), ("run", "🏃", "Course"), ("bike", "🚴", "Vélo")], id: \.0) { k in
                    let on = sp.contains(k.0)
                    Button { Haptic.select(); click("[data-au=sport][data-v=\"\(k.0)\"]") } label: {
                        VStack(spacing: 6) { V3Glyph(k.1, size: 28, tint: on ? .white : nil).frame(height: 36); Text(k.2).font(.subheadline.weight(.semibold)) }
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .foregroundStyle(on ? Color.white : V3C.ink)
                            .background(on ? AnyShapeStyle(V3C.accentGradient) : AnyShapeStyle(V3C.card), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }.buttonStyle(V3PressStyle())
                }
            }
            if status.progs == true {
                V3Header("Ton programme de muscu")
                V3Group {
                    ForEach(Array([("beg", "Débutant", "2 séances « corps entier » sur machines guidées"), ("nathan", "4 séances par semaine", "Haut du corps sur machines : 2 pecs, 2 dos, + une séance records"), ("none", "Je crée le mien", "Tu pars de zéro dans Séances")].enumerated()), id: \.offset) { i, p in
                        if i > 0 { V3Divider() }
                        Button { prog = p.0 } label: {
                            HStack(spacing: 12) {
                                Image(systemName: prog == p.0 ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(prog == p.0 ? V3C.accent : .secondary)
                                VStack(alignment: .leading, spacing: 2) { Text(p.1).font(.headline).foregroundStyle(V3C.ink); Text(p.2).font(.footnote).foregroundStyle(.secondary) }
                                Spacer()
                            }.padding(.horizontal, 16).frame(minHeight: 62).contentShape(Rectangle())
                        }.buttonStyle(V3PressStyle())
                    }
                }
            }
            V3Header("Toi")
            Toggle(isOn: $healthOK) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("J'accepte que l'app enregistre mes données de santé").font(.subheadline.weight(.semibold))
                    Text("Taille, poids, mesures et fréquence cardiaque : seulement pour tes calculs, jamais partagées. Facultatif, et tu peux tout effacer quand tu veux.").font(.footnote).foregroundStyle(.secondary)
                }
            }.tint(V3C.accent).padding(16).v3Card(18)
            HStack(spacing: 10) {
                small("Naissance", "AAAA", $by, .numberPad)
                if healthOK {
                    small("Taille (cm)", "cm", $h, .numberPad)
                    small("Poids (kg)", "kg", $w, .decimalPad)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Sexe (facultatif, pour les calculs)").font(.caption).foregroundStyle(.secondary)
                V3Pills2(options: [("f", "Femme"), ("h", "Homme")], selected: $sex, optional: true)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Séances par semaine").font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ForEach(1...6, id: \.self) { n in
                        Button { freq = n; Haptic.select() } label: {
                            Text("\(n)").v3Rounded(18, .bold).frame(maxWidth: .infinity).frame(height: 44)
                                .foregroundStyle(freq == n ? Color.white : V3C.ink)
                                .background(freq == n ? AnyShapeStyle(V3C.accentGradient) : AnyShapeStyle(V3C.card), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }.buttonStyle(V3PressStyle())
                    }
                }
            }
            V3Header("Tes objectifs")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Self.aimList, id: \.0) { a in
                    let on = aims.contains(a.0)
                    Button { if on { aims.remove(a.0) } else { aims.insert(a.0) }; Haptic.select() } label: {
                        HStack(spacing: 8) { V3Glyph(a.1, size: 20, width: 28); Text(a.2).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading).lineLimit(2); Spacer(minLength: 0) }
                            .padding(.horizontal, 12).frame(height: 56)
                            .foregroundStyle(on ? Color.white : V3C.ink)
                            .background(on ? AnyShapeStyle(V3C.accentGradient) : AnyShapeStyle(V3C.card), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }.buttonStyle(V3PressStyle())
                }
            }
            if status.run == true {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Objectif d'allure en course (facultatif)").font(.caption).foregroundStyle(.secondary)
                    TextField("ex. 5:30 (min/km)", text: $goal).keyboardType(.numbersAndPunctuation)
                }.padding(14).v3Card(18)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Un objectif précis ? (facultatif)").font(.caption).foregroundStyle(.secondary)
                TextField("ex. 100 kg au développé couché", text: $obj)
            }.padding(14).v3Card(18)
            Button {
                Haptic.hit(.medium)
                UserDefaults.standard.set(true, forKey: "welcomePending")
                for k in ["signupYear", "signupSex"] { UserDefaults.standard.removeObject(forKey: k) }
                run(fields: fields(), radio: prog, click: "[data-au=setup]")
            } label: { Label("C'est parti", systemImage: "flame.fill") }
            .buttonStyle(V3PrimaryStyle(height: 54)).disabled(sp.isEmpty || sending).opacity(sp.isEmpty ? 0.55 : 1)
        }
    }
    func small(_ t: String, _ ph: String, _ b: Binding<String>, _ k: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            TextField(ph, text: b).keyboardType(k).font(.system(.title3, design: .rounded, weight: .semibold))
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).v3Card(18)
    }
    func fields() -> [String: String] { ["au-by": by, "au-h": healthOK ? h : "", "au-w": healthOK ? w : "", "au-goal": goal, "au-obj": obj, "au-sex": sex.isEmpty ? "x" : sex, "au-freq": "\(freq)", "au-aims": aims.sorted().joined(separator: ",")] }

    // MARK: envoi à la page web

    func submit() {
        guard !busy, ready else { return }
        focus = nil
        Haptic.hit(.medium)
        if m == "forgot" { run(fields: ["au-email": email], click: "[data-au=forgot]"); return }
        var f = ["au-u": user, "au-p": pass]
        if m != "login" { f["au-name"] = name }
        if m == "register" { f["au-p2"] = pass2; f["au-email"] = email }
        run(fields: f, click: "[data-au=\(m)]") { pass = ""; pass2 = "" }
    }
    func click(_ selector: String) { run(fields: [:], click: selector) }
    func run(fields: [String: String], radio: String? = nil, click: String, done: (() -> Void)? = nil) {
        sending = true; failure = false
        let script = """
        for (const [k, v] of Object.entries(fields)) { const el = document.getElementById(k); if (el) el.value = v; }
        if (radio) { const r = document.querySelector('input[name=au-prog][value="' + radio + '"]'); if (r) r.checked = true; }
        const b = document.querySelector(sel);
        if (!b || b.disabled) return false;
        b.click();
        return true;
        """
        Task { @MainActor in
            defer { sending = false }
            do {
                let ok = try await NativeBridge.shared.webView.callAsyncJavaScript(script, arguments: ["fields": fields, "radio": radio ?? "", "sel": click], in: nil, contentWorld: .page)
                failure = ok as? Bool != true
            } catch { failure = true }
            done?()
        }
    }
}

/// Choix exclusif en pastilles (sexe…).
struct V3Pills2: View {
    let options: [(String, String)]
    @Binding var selected: String
    /// Retoucher le choix l'enlève.
    var optional = false
    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.0) { o in
                Button { selected = optional && selected == o.0 ? "" : o.0; Haptic.select() } label: {
                    Text(o.1).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 44)
                        .foregroundStyle(selected == o.0 ? Color.white : V3C.ink)
                        .background(selected == o.0 ? AnyShapeStyle(V3C.accentGradient) : AnyShapeStyle(V3C.card), in: Capsule())
                }.buttonStyle(V3PressStyle())
            }
        }
    }
}
