import SwiftUI

/// Première ouverture : logo animé, trois pages, puis création de compte et connexion.
/// Les pages ne se montrent qu'une fois ; ensuite on arrive directement sur la connexion.
struct V3Welcome: View {
    let status: Dashboard.Login
    /// Vrai quand l'écran orange de lancement s'est effacé.
    let start: Bool

    enum Page: String, CaseIterable {
        case ouverture, p1, p2, p3, compte, connexion
        var isForm: Bool { self == .compte || self == .connexion }
        var next: Page? { let a = Self.allCases; return a.firstIndex(of: self).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
    }
    enum Field { case name, birth, email, pass, who, whoPass }
    enum Ask: Identifiable, Equatable {
        case pseudo(ticket: String?), link(ticket: String, email: String), forgot
        var id: String { switch self { case .pseudo: return "pseudo"; case .link: return "link"; case .forgot: return "forgot" } }
    }

    @ObservedObject private var sign = SignIn.shared
    @StateObject private var clock = OpeningClock()
    @AppStorage("introSeen") private var seen = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var film: OpeningFilm?
    @State private var loaded = false
    @State private var begun = false
    @State private var page = Page.ouverture
    /// Ce qui est affiché par-dessus le film : une page de texte ou un formulaire.
    @State private var shown: Page?
    @State private var dip = 1.0
    @State private var story: Task<Void, Never>?
    @State private var ask: Ask?
    @State private var name = ""
    @State private var birth = ""
    @State private var sex = ""
    @State private var email = ""
    @State private var pass = ""
    @State private var who = ""
    @State private var whoPass = ""
    @FocusState private var focus: Field?
    private var look: OpeningLook { OpeningLook(night: scheme == .dark) }

    var body: some View {
        GeometryReader { g in
            // La hauteur entière de l'écran, clavier ouvert ou non.
            let top = g.safeAreaInsets.top, w = g.size.width, h = UIScreen.main.bounds.height
            let s = min(w / 390, h / 844), lift = focus == nil ? 0 : max(0, 268 * s - top - 40)
            ZStack(alignment: .topLeading) {
                if let film {
                    OpeningStage(film: film, clock: clock, night: scheme == .dark, calm: calm)
                        .frame(width: w, height: h).opacity(dip).offset(y: -top - lift)
                }
                captions(w, s).padding(.horizontal, max(24, (w - 342 * s) / 2)).frame(width: w).offset(y: 520 * s - top)
                if shown == .compte { form(top: 292 * s - top - lift, short: lift > 0) { signup }.transition(slide(-1)) }
                if shown == .connexion { form(top: 322 * s - top - lift, short: lift > 0) { signin }.transition(slide(1)) }
                if page.isForm && lift == 0 { back.padding(.leading, 14).padding(.top, 8).transition(.opacity) }
            }
            .frame(width: w, height: g.size.height, alignment: .topLeading)
            .animation(calm ? .easeOut(duration: 0.2) : .smooth(duration: 0.4), value: focus == nil)
        }
        .background(look.bg.ignoresSafeArea())
        .contentShape(Rectangle())
        .onTapGesture { if page == .ouverture { land(.p1) } else { focus = nil } }
        .gesture(DragGesture(minimumDistance: 30).onEnded(swipe))
        .foregroundStyle(look.ink)
        .tint(look.accent)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .task {
            sign.start()
            if film == nil { film = await Task.detached(priority: .userInitiated) { OpeningFilm() }.value }
            loaded = true
            begin()
        }
        .onChange(of: start) { _, _ in begin() }
        .onDisappear { story?.cancel() }
        .onChange(of: sign.need) { _, n in
            switch n {
            case .pseudo(let t, let first): if !first.isEmpty { name = first }; ask = .pseudo(ticket: t)
            case .password(let t, let e): ask = .link(ticket: t, email: e)
            case nil: if ask != .forgot { ask = nil }
            }
        }
        .onChange(of: sign.opening) { _, on in if on { ask = nil } }
        .sheet(item: $ask, onDismiss: { sign.need = nil }) { a in
            WelcomeSheet(ask: a, name: name, email: page == .connexion && who.contains("@") ? who : email) { pseudo in
                if case .pseudo(let t?) = a { sign.finish(ticket: t, pseudo: pseudo, name: name) }
                else { sign.register(pseudo: pseudo, name: name, email: email, pass: pass) }
            }
        }
    }

    // MARK: le déroulé

    private func at(_ p: Page) -> (from: Double, to: Double) {
        let f = film?.file
        // L'ouverture s'enchaîne toute seule avec la page 1.
        return (f?.starts[p.rawValue] ?? 0, f?.stops[p == .ouverture ? "p1" : p.rawValue] ?? 0)
    }
    private func begin() {
        guard start, !begun, loaded else { return }
        begun = true
        if seen { land(.connexion) } else { go(.ouverture) }
    }
    /// Les coups qu'on sent dans la main : les plaques, la barre, les impacts.
    private static let hits: [(Double, UIImpactFeedbackGenerator.FeedbackStyle)] = [(1.76, .light), (1.92, .light), (2.1, .medium), (2.26, .heavy), (6.35, .medium), (9.52, .light), (12.2, .light), (15.65, .medium), (17.38, .heavy)]

    private func go(_ p: Page) {
        if calm { land(p); return }
        story?.cancel(); focus = nil
        let t = at(p), first = p == .ouverture
        // On saute des pages : petit fondu pour cacher la coupure.
        if page.next != p, !first { fade() }
        if p.isForm { seen = true; withAnimation(.easeIn(duration: 0.25)) { shown = nil } }
        page = p; sign.error = ""
        clock.play(t.from, t.to)
        let reveal = first ? at(.p1).from + 2.2 : t.from + (p == .compte ? 1.4 : p == .connexion ? 0.4 : 0.05)
        var steps: [(Double, () -> Void)] = [(reveal, { withAnimation(.smooth(duration: 0.6)) { shown = first ? .p1 : p; if first { page = .p1 } } })]
        steps += Self.hits.filter { $0.0 > t.from && $0.0 < t.to }.map { hit -> (Double, () -> Void) in (hit.0, { Haptic.hit(hit.1) }) }
        steps.sort { $0.0 < $1.0 }
        story = Task { @MainActor in
            for (when, act) in steps {
                let wait = when - clock.time
                if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
                if Task.isCancelled { return }
                act()
            }
        }
    }
    private func land(_ p: Page) {
        story?.cancel(); focus = nil
        if p.isForm { seen = true }
        clock.land(at(p).to); sign.error = ""
        if page != p, page != .ouverture { fade() }
        withAnimation(.easeOut(duration: 0.3)) { page = p; shown = p }
    }
    private func fade() { dip = 0; DispatchQueue.main.async { withAnimation(.easeOut(duration: 0.35)) { dip = 1 } } }
    private func forward() {
        Haptic.select()
        if clock.time < at(page).to - 0.05 { land(page) } else if let n = page.next { go(n) }
    }
    private func backward() {
        Haptic.select()
        switch page {
        case .connexion: toSignup()
        case .compte: land(.p3)
        case .p3: land(.p2)
        case .p2: land(.p1)
        default: break
        }
    }
    /// De la connexion à la création de compte : le film se rembobine.
    private func toSignup() {
        if calm { land(.compte); return }
        story?.cancel(); focus = nil; sign.error = ""
        clock.play(clock.time, at(.compte).to, in: 0.8)
        withAnimation(.smooth(duration: 0.5)) { page = .compte; shown = .compte }
    }
    private func swipe(_ g: DragGesture.Value) {
        let x = g.translation.width
        guard abs(x) > 45, abs(x) > abs(g.translation.height), !page.isForm, page != .ouverture else { return }
        if x < 0 { forward() } else if page != .p1 { backward() }
    }
    private func slide(_ way: CGFloat) -> AnyTransition { calm ? .opacity : .opacity.combined(with: .offset(x: 40 * way)) }

    // MARK: les trois pages

    private static let words: [(Page, String, String)] = [
        (.p1, "Suis chaque\nséance", "Charges, séries, repos : tout est noté, et tu sais quoi soulever la prochaine fois."),
        (.p2, "Garde ta flamme\nallumée", "Muscu, course ou vélo : chaque semaine active la fait grandir."),
        (.p3, "Une app\nqui te ressemble", AppMode.solo ? "Tes sports, ta salle, tes objectifs : tout s'adapte à toi." : "Tes sports, ta salle, tes objectifs et tes amis : tout s'adapte à toi."),
    ]
    private func captions(_ w: CGFloat, _ s: CGFloat) -> some View {
        let talking = shown.map { !$0.isForm } ?? false
        return VStack(spacing: 0) {
            ZStack(alignment: .top) {
                ForEach(Self.words, id: \.0) { page, title, text in
                    if shown == page {
                        VStack(spacing: 12) {
                            Text(title.uppercased()).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                            Text(text).font(.subheadline).foregroundStyle(look.soft)
                        }
                        .multilineTextAlignment(.center).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .transition(calm ? .opacity : .asymmetric(insertion: .offset(x: page == .p1 ? 0 : w, y: page == .p1 ? 18 : 0).combined(with: .opacity), removal: .offset(x: -w)))
                    }
                }
            }.frame(height: 142 * s, alignment: .top)
            if talking {
                VStack(spacing: 6) {
                    HStack(spacing: 7) {
                        ForEach(Self.words, id: \.0) { p, _, _ in Capsule().fill(shown == p ? look.accent : look.soft.opacity(0.45)).frame(width: shown == p ? 20 : 7, height: 7) }
                    }.frame(height: 22).accessibilityHidden(true)
                    Button(shown == .p3 ? "Commencer" : "Suivant", action: forward).buttonStyle(WelcomeButton(look: look)).padding(.top, 8)
                    Button { Haptic.select(); go(shown == .p3 ? .connexion : .compte) } label: {
                        if shown == .p3 { Text("Déjà un compte ? ").foregroundColor(look.soft).fontWeight(.regular) + Text("Se connecter").foregroundColor(look.accent) }
                        else { Text("Passer").foregroundColor(look.accent) }
                    }.font(.subheadline.weight(.semibold)).frame(minHeight: 44).buttonStyle(.plain)
                }.transition(.opacity.combined(with: .offset(y: 16)))
            }
        }
    }
    private var back: some View {
        Button(action: backward) {
            Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44)
                .background(look.bg.opacity(0.45), in: Circle()).contentShape(Circle())
        }.buttonStyle(.plain).disabled(sign.busy).accessibilityLabel("Retour")
    }

    // MARK: les formulaires

    private func form<C: View>(top: CGFloat, short: Bool, @ViewBuilder _ content: () -> C) -> some View {
        ScrollView {
            VStack(spacing: 10) { content() }
                .padding(.horizontal, 24).padding(.top, 6).padding(.bottom, 20)
                .frame(maxWidth: 480).frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
        .padding(.top, max(0, top))
    }
    @ViewBuilder private var signup: some View {
        row("person", "Prénom", $name, .name, .givenName, next: .birth)
        row("calendar", "Naissance (JJ/MM/AAAA)", $birth, .birth, nil, next: .email).keyboardType(.numberPad)
            .onChange(of: birth) { _, v in birth = Self.spaced(v); if birth.count == 10, focus == .birth { focus = .email } }
        if birth.count == 10, let e = ageError { note(e) }
        HStack(spacing: 10) {
            ForEach([("f", "Femme"), ("h", "Homme")], id: \.0) { k, t in
                let on = sex == k
                Button { sex = on ? "" : k; Haptic.select() } label: {
                    Text(t).font(.subheadline.weight(.medium)).frame(maxWidth: .infinity).frame(minHeight: 47)
                        .foregroundStyle(on ? look.bg : look.ink)
                        .background(on ? look.accent : look.bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? look.accent : look.line, lineWidth: 1.5))
                }.buttonStyle(V3PressStyle()).accessibilityAddTraits(on ? .isSelected : []).accessibilityHint("Facultatif")
            }
        }
        row("envelope", "E-mail", $email, .email, .username, next: .pass).keyboardType(.emailAddress)
        row("lock", "Mot de passe (8 caractères)", $pass, .pass, .newPassword, secure: true)
        problem
        Button(action: create) { if sign.busy { ProgressView().tint(.white) } else { Text("Créer mon compte") } }
            .buttonStyle(WelcomeButton(look: look)).disabled(!canCreate || sign.busy)
        if sign.apple || sign.google { or("ou avec") }
        if sign.apple && sign.google {
            HStack(spacing: 10) { appleButton(small: true); googleButton(small: true) }
        } else if sign.apple { appleButton(small: false) } else if sign.google { googleButton(small: false) }
        swap("Déjà un compte ? ", "Se connecter") { go(.connexion) }
        V3ConsentLine().tint(look.accent)
    }
    @ViewBuilder private var signin: some View {
        if sign.apple { appleButton(small: false) }
        if sign.google { googleButton(small: false) }
        if sign.apple || sign.google { or("ou") }
        row("envelope", "E-mail ou pseudo", $who, .who, .username, next: .whoPass).keyboardType(.emailAddress)
        row("lock", "Mot de passe", $whoPass, .whoPass, .password, secure: true)
        HStack { Spacer(); Button("Mot de passe oublié ?") { sign.error = ""; ask = .forgot }.font(.subheadline.weight(.semibold)).foregroundStyle(look.accent).frame(minHeight: 36) }
        problem
        Button(action: login) { if sign.busy { ProgressView().tint(.white) } else { Text("Me connecter") } }
            .buttonStyle(WelcomeButton(look: look)).disabled(!canLogin || sign.busy)
        swap("Première fois ici ? ", "Créer un compte", toSignup)
        V3ConsentLine().tint(look.accent)
    }
    @ViewBuilder private var problem: some View {
        if ask == nil, !sign.error.isEmpty { note(sign.error) } else if ask == nil, !status.error.isEmpty { note(status.error) }
    }
    private func note(_ t: String) -> some View {
        Label(t, systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
    }
    private func or(_ t: String) -> some View {
        HStack(spacing: 14) { Rectangle().fill(look.line).frame(height: 1); Text(t).font(.footnote).foregroundStyle(look.soft).fixedSize(); Rectangle().fill(look.line).frame(height: 1) }.padding(.vertical, 2)
    }
    private func swap(_ a: String, _ b: String, _ act: @escaping () -> Void) -> some View {
        Button { Haptic.select(); act() } label: { (Text(a).foregroundColor(look.soft) + Text(b).foregroundColor(look.accent).fontWeight(.semibold)).font(.subheadline).frame(minHeight: 44) }
            .buttonStyle(.plain).disabled(sign.busy)
    }
    private func row(_ icon: String, _ title: String, _ value: Binding<String>, _ f: Field, _ content: UITextContentType?, next: Field? = nil, secure: Bool = false) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon).font(.system(size: 17)).foregroundStyle(look.soft).frame(width: 22)
            Rectangle().fill(look.line).frame(width: 1.5, height: 28)
            Group {
                if secure { SecureField(title, text: value, prompt: Text(title).foregroundColor(look.soft)) }
                else { TextField(title, text: value, prompt: Text(title).foregroundColor(look.soft)) }
            }
            .textContentType(content).autocorrectionDisabled().textInputAutocapitalization(f == .name ? .words : .never)
            .focused($focus, equals: f).submitLabel(next == nil ? .go : .next)
            .onSubmit { if let next { focus = next } else if f == .pass { create() } else { login() } }
        }
        .padding(.horizontal, 13).frame(minHeight: 47)
        .background(look.bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(focus == f ? look.accent : look.line, lineWidth: 1.5))
        .contentShape(Rectangle()).onTapGesture { focus = f }
    }
    private func appleButton(small: Bool) -> some View {
        Button { focus = nil; Haptic.hit(.medium); sign.withApple() } label: {
            HStack(spacing: 9) { Image(systemName: "apple.logo").font(.system(size: 19)); if !small { Text("Continuer avec Apple").font(.body.weight(.medium)) } }
                .frame(maxWidth: .infinity).frame(minHeight: 48).foregroundStyle(look.bg)
                .background(look.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }.buttonStyle(V3PressStyle()).disabled(sign.busy).accessibilityLabel("Continuer avec Apple")
    }
    private func googleButton(small: Bool) -> some View {
        Button { focus = nil; Haptic.hit(.medium); sign.withGoogle() } label: {
            HStack(spacing: 9) { Image("GoogleG").resizable().scaledToFit().frame(width: 19, height: 19); if !small { Text("Continuer avec Google").font(.body.weight(.medium)) } }
                .frame(maxWidth: .infinity).frame(minHeight: 48).foregroundStyle(look.ink)
                .background(look.bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(look.line, lineWidth: 1.5))
        }.buttonStyle(V3PressStyle()).disabled(sign.busy).accessibilityLabel("Continuer avec Google")
    }

    // MARK: vérifications et envoi

    static func isMail(_ e: String) -> Bool { e.range(of: #"^[^\s@]+@[^\s@]+\.[A-Za-z]{2,}$"#, options: .regularExpression) != nil }
    /// « 01022000 » devient « 01/02/2000 » pendant la frappe.
    static func spaced(_ v: String) -> String {
        let d = Array(v.filter(\.isNumber).prefix(8))
        return d.enumerated().map { ($0.offset == 2 || $0.offset == 4 ? "/" : "") + String($0.element) }.joined()
    }
    private var born: Date? {
        let p = birth.split(separator: "/").compactMap { Int($0) }; guard birth.count == 10, p.count == 3, p[2] > 1900 else { return nil }
        let c = DateComponents(calendar: Calendar(identifier: .gregorian), year: p[2], month: p[1], day: p[0])
        return c.isValidDate ? c.date : nil
    }
    private var ageError: String? {
        guard let b = born, b < Date() else { return "Cette date n'existe pas." }
        let age = Calendar(identifier: .gregorian).dateComponents([.year], from: b, to: Date()).year ?? 0
        return age < 15 ? "L'app est réservée aux personnes de 15 ans ou plus." : nil
    }
    private var mail: String { email.trimmingCharacters(in: .whitespaces) }
    private var canCreate: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && birth.count == 10 && ageError == nil && Self.isMail(mail) && pass.count >= 8 }
    private var canLogin: Bool { !who.trimmingCharacters(in: .whitespaces).isEmpty && !whoPass.isEmpty }
    private func create() {
        guard canCreate, !sign.busy else { return }
        focus = nil; Haptic.hit(.medium); email = mail; sign.error = ""
        // Seule l'année sert à l'app (zones cardio, calories) : le jour et le mois ne sont ni gardés ni envoyés.
        UserDefaults.standard.set(String(birth.suffix(4)), forKey: "signupYear")
        UserDefaults.standard.set(sex, forKey: "signupSex")
        ask = .pseudo(ticket: nil)
    }
    private func login() {
        guard canLogin, !sign.busy else { return }
        focus = nil; Haptic.hit(.medium)
        sign.login(who.trimmingCharacters(in: .whitespaces), whoPass)
    }
}

/// Bouton principal de la première ouverture.
struct WelcomeButton: ButtonStyle {
    let look: OpeningLook
    @Environment(\.isEnabled) private var on
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.body.weight(.semibold)).foregroundStyle(on ? Color.white : look.offInk)
            .frame(maxWidth: .infinity).frame(minHeight: 50)
            .background(on ? AnyShapeStyle(look.button) : AnyShapeStyle(look.off), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .brightness(configuration.isPressed ? -0.08 : 0).scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(V3Motion.touch, value: configuration.isPressed)
    }
}

/// Le petit panneau du bas : choisir son pseudo, relier un compte existant, ou récupérer son mot de passe.
struct WelcomeSheet: View {
    let ask: V3Welcome.Ask
    let name: String, email: String
    let choose: (String) -> Void
    @ObservedObject private var sign = SignIn.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var sent = false
    @State private var tall: CGFloat = 330
    @FocusState private var typing: Bool
    private var look: OpeningLook { OpeningLook(night: scheme == .dark) }

    private var title: String {
        switch ask { case .pseudo: return "Choisis ton pseudo"; case .link: return "Tu as déjà un compte"; case .forgot: return sent ? "E-mail envoyé" : "Mot de passe oublié" }
    }
    private var lead: String {
        switch ask {
        case .pseudo: return AppMode.solo ? "C'est ton nom dans l'app." : "C'est le nom que tes amis verront dans l'app."
        case .link(_, let e): return "\(e) est déjà utilisé. Donne ton mot de passe une fois pour relier les deux."
        case .forgot: return sent ? "Si un compte existe avec cette adresse, tu vas recevoir un lien. Pense aux spams." : "Donne l'e-mail de ton compte : tu recevras un lien pour choisir un nouveau mot de passe."
        }
    }
    private var ready: Bool {
        switch ask {
        case .pseudo: return text.range(of: "^[a-z0-9][a-z0-9_.-]{2,19}$", options: .regularExpression) != nil
        case .link: return !text.isEmpty
        case .forgot: return sent || V3Welcome.isMail(text)
        }
    }
    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
            Text(lead).font(.subheadline).foregroundStyle(look.soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if !sent {
                field.font(.title3.weight(.semibold)).multilineTextAlignment(.center).autocorrectionDisabled().textInputAutocapitalization(.never)
                    .focused($typing).submitLabel(.go).onSubmit(send)
                    .frame(minHeight: 58).padding(.horizontal, 14)
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(typing ? look.accent : look.line, lineWidth: 1.5))
            }
            if !sign.error.isEmpty { Text(sign.error).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
            Button(action: send) {
                if sign.busy { ProgressView().tint(.white) } else { Text(sent ? "OK" : button) }
            }.buttonStyle(WelcomeButton(look: look)).disabled(!ready || sign.busy)
        }
        .padding(.horizontal, 24).padding(.top, 34).padding(.bottom, 18)
        .foregroundStyle(look.ink).tint(look.accent)
        .background(GeometryReader { g in Color.clear.onAppear { tall = g.size.height }.onChange(of: g.size.height) { _, h in tall = h } })
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(tall)]).presentationDragIndicator(.visible).presentationBackground(look.bg)
        .interactiveDismissDisabled(sign.busy)
        .onAppear {
            sign.error = ""
            if case .pseudo = ask { text = Self.idea(name) }
            if ask == .forgot { text = email }
        }
        .onChange(of: text) { _, v in if case .pseudo = ask { text = String(v.lowercased().filter { !$0.isWhitespace }.prefix(20)) } }
    }
    @ViewBuilder private var field: some View {
        switch ask {
        case .pseudo: TextField("Pseudo", text: $text).textContentType(.nickname)
        case .link: SecureField("Mot de passe", text: $text).textContentType(.password)
        case .forgot: TextField("E-mail", text: $text).textContentType(.emailAddress).keyboardType(.emailAddress)
        }
    }
    private var button: String { switch ask { case .pseudo: return "C'est parti"; case .link: return "Relier mon compte"; case .forgot: return "Recevoir le lien" } }
    private func send() {
        guard ready, !sign.busy else { return }
        if sent { dismiss(); return }
        Haptic.hit(.medium)
        switch ask {
        case .pseudo: choose(text)
        case .link(let t, _): sign.link(ticket: t, pass: text)
        case .forgot: typing = false; Task { @MainActor in let ok = await sign.forgot(text); withAnimation { sent = ok } }
        }
    }
    /// Une idée de pseudo tirée du prénom.
    static func idea(_ name: String) -> String {
        let base = name.folding(options: .diacriticInsensitive, locale: Locale(identifier: "fr_FR")).lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        return base.isEmpty ? "" : String(base.prefix(14)) + ".\(Int.random(in: 10...99))"
    }
}
