import SwiftUI
import StoreKit

// MARK: - Premium : achats (StoreKit 2), page d'abonnement, anneau, thèmes
// Les prix viennent toujours de l'App Store (ou de Premium.storekit en test depuis Xcode), jamais du code.

@MainActor final class Premium: ObservableObject {
    static let shared = Premium()
    static let monthlyID = "com.nathfun.premium.mensuel", yearlyID = "com.nathfun.premium.annuel"

    @Published var active = false
    @Published var plan = ""
    @Published var until: Date?
    @Published var renews = true
    @Published var monthly: Product?
    @Published var yearly: Product?
    @Published var trial = false
    @Published var loading = true
    @Published var busy = false
    @Published var error = ""
    private var listener: Task<Void, Never>?

    private var admin: Bool { V3Store.shared.data?.user.admin == true }
    /// Réservé à l'administrateur : voir l'app comme quelqu'un sans abonnement. Ne peut que retirer l'accès, jamais l'ouvrir.
    @Published var asFree = UserDefaults.standard.bool(forKey: "adminAsFree") { didSet { UserDefaults.standard.set(asFree, forKey: "adminAsFree") } }
    private var hidden: Bool { asFree && admin && !AppMode.free }
    /// L'administrateur garde l'accès pour tester.
    var unlocked: Bool { !hidden && (active || granted || admin || AppMode.free) }

    /// Accordé par le serveur : compte d'avant la sortie publique (offert), ou abonnement pris sur un autre appareil.
    /// Gardé par compte sur l'iPhone, pour rester ouvert sans réseau.
    private var handle: String { V3Store.shared.data?.user.handle ?? "" }
    private var kept: [String: Double] { handle.isEmpty ? [:] : UserDefaults.standard.dictionary(forKey: "premiumServer-\(handle)") as? [String: Double] ?? [:] }
    var gift: Bool { !AppMode.free && !hidden && kept["gift"] == 1 }
    var granted: Bool { gift || !hidden && (kept["until"] ?? 0) > Date().timeIntervalSince1970 * 1000 }
    private struct Server: Decodable { var pro: Bool; var gift: Bool?; var until: Double? }

    func start() {
        guard !AppMode.free else { active = true; loading = false; return } // tout est inclus : aucun achat, rien à demander à l'App Store
        guard listener == nil else { return }
        listener = Task { @MainActor [weak self] in
            for await r in StoreKit.Transaction.updates {
                if case .verified(let t) = r { await t.finish() }
                await self?.refresh()
            }
        }
        Task { @MainActor in await load(); await refresh() }
    }
    func load() async {
        loading = true
        if let list = try? await Product.products(for: [Self.monthlyID, Self.yearlyID]) {
            monthly = list.first { $0.id == Self.monthlyID }
            yearly = list.first { $0.id == Self.yearlyID }
            if let s = yearly?.subscription, s.introductoryOffer != nil { trial = await s.isEligibleForIntroOffer } else { trial = false }
        }
        loading = false
    }
    func refresh() async {
        guard !AppMode.free else { active = true; return }
        var found: StoreKit.Transaction?, jws = ""
        for await r in StoreKit.Transaction.currentEntitlements {
            if case .verified(let t) = r, [Self.monthlyID, Self.yearlyID].contains(t.productID), t.revocationDate == nil { found = t; jws = r.jwsRepresentation }
        }
        active = found != nil && !hidden
        plan = found?.productID ?? ""
        until = found?.expirationDate
        renews = true
        let info = (yearly ?? monthly)?.subscription
        let states = (try? await info?.status) ?? []
        for s in states {
            if case .verified(let i) = s.renewalInfo, i.currentProductID == plan { renews = i.willAutoRenew }
        }
        // Le serveur vérifie l'achat, puis montre l'anneau aux autres.
        let who = handle
        guard !who.isEmpty else { return }
        var reply = try? await Social.shared.get(Server.self, "/me/premium", "POST", ["jws": jws])
        // Reçu refusé (remboursé, par exemple) : on demande quand même ce que le serveur accorde à ce compte.
        if reply == nil, !jws.isEmpty { reply = try? await Social.shared.get(Server.self, "/me/premium", "POST", ["jws": ""]) }
        guard let r = reply else { return }
        let new: [String: Double] = ["gift": r.gift == true ? 1 : 0, "until": r.pro ? r.until ?? 0 : 0]
        let key = "premiumServer-\(who)"
        if UserDefaults.standard.dictionary(forKey: key) as? [String: Double] != new { objectWillChange.send(); UserDefaults.standard.set(new, forKey: key) }
        // Fin de l'abonnement : on revient à une couleur gratuite. Seulement après la réponse du serveur, qui peut avoir offert Premium.
        if !unlocked && V3C.palette.premium { UserDefaults.standard.set("orange", forKey: "v3Accent") }
    }
    func buy(_ p: Product) async {
        busy = true; error = ""
        do {
            switch try await p.purchase() {
            case .success(let r):
                if case .verified(let t) = r { await t.finish(); asFree = false; await refresh(); Haptic.note(.success) }
                else { error = "L'App Store n'a pas pu confirmer l'achat." }
            case .pending: error = "Achat en attente d'une validation (par exemple un parent)."
            case .userCancelled: break
            @unknown default: break
            }
        } catch { self.error = "L'achat n'a pas abouti. Tu n'as pas été débité." }
        busy = false
    }
    func restore() async {
        busy = true; error = ""
        do { try await AppStore.sync(); await refresh(); if !active { error = "Aucun abonnement trouvé sur ce compte Apple." } }
        catch { self.error = "Restauration annulée." }
        busy = false
    }
    /// « Soit 2,92 € par mois »
    var yearlyPerMonth: String? { yearly.map { ($0.price / 12).formatted($0.priceFormatStyle) } }
    /// Économie de l'annuel par rapport à douze mois.
    var saving: Int? {
        guard let m = monthly, let y = yearly, m.price > 0 else { return nil }
        let r = 1 - NSDecimalNumber(decimal: y.price / (m.price * 12)).doubleValue
        return r > 0.01 ? Int((r * 100).rounded()) : nil
    }
}

enum V3Gold {
    static let light = Color(red: 1, green: 0.91, blue: 0.66), mid = Color(red: 0.91, green: 0.7, blue: 0.29), dark = Color(red: 0.6, green: 0.38, blue: 0.09)
    static let ink = Color(red: 0.16, green: 0.1, blue: 0.02)
    static let fill = LinearGradient(colors: [light, mid, Color(red: 0.76, green: 0.52, blue: 0.16)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let ring = AngularGradient(colors: [light, mid, dark, light, mid, light], center: .center, angle: .degrees(120))
    static var text: Color { V3C.light ? dark : mid }
}

extension View {
    /// Anneau doré autour d'un avatar, avec un petit espace comme sur la maquette.
    @ViewBuilder func v3Ring(_ on: Bool, size: CGFloat) -> some View {
        if on {
            let w = max(1.8, size * 0.035)
            self.overlay { Circle().stroke(V3Gold.ring, lineWidth: w).padding(-(w * 1.6)).allowsHitTesting(false) }
                .accessibilityHint("Membre Premium")
        } else { self }
    }
}

/// L'étoile dorée : le signe discret de tout ce que Premium débloque. Le même dessin partout.
struct V3StarShape: Shape {
    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / 100, o = CGPoint(x: r.midX - 50 * k, y: r.midY - 50 * k)
        func star(_ p: inout Path, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
            func at(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: o.x + (x + dx * s) * k, y: o.y + (y + dy * s) * k) }
            let c: CGFloat = 0.113
            p.move(to: at(0, -1))
            p.addQuadCurve(to: at(1, 0), control: at(c, -c)); p.addQuadCurve(to: at(0, 1), control: at(c, c))
            p.addQuadCurve(to: at(-1, 0), control: at(-c, c)); p.addQuadCurve(to: at(0, -1), control: at(-c, -c))
            p.closeSubpath()
        }
        var p = Path(); star(&p, 40, 56, 40); star(&p, 80, 22, 20); return p
    }
}
struct V3ProStar: View {
    var size: CGFloat = 15
    var body: some View {
        V3StarShape().fill(V3C.light ? LinearGradient(colors: [V3Gold.mid, V3Gold.dark], startPoint: .topLeading, endPoint: .bottomTrailing) : V3Gold.fill)
            .frame(width: size, height: size).accessibilityElement().accessibilityLabel("Premium")
    }
}
/// « Cette étoile signale ce qui est inclus dans Premium. »
struct V3ProStarLegend: View {
    var body: some View {
        HStack(spacing: 8) { V3ProStar(size: 16).accessibilityHidden(true); Text(AppMode.free ? "Cette étoile signale ce qui fera partie de l'abonnement plus tard. Pour toi, tout est inclus." : "Cette étoile signale tout ce que Premium débloque dans l'app.").font(.footnote).foregroundStyle(.secondary) }
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Verrou d'une page Premium, posé sur la page elle-même : il tient quel que soit le chemin pour y arriver.
struct V3ProGate<Content: View>: View {
    let title: String
    let head: String
    let text: String
    @ViewBuilder let content: () -> Content
    @ObservedObject private var pro = Premium.shared
    @State private var buy = false
    var body: some View {
        if pro.unlocked { content() }
        else {
            V3Page(title: title) {
                VStack(alignment: .leading, spacing: 12) {
                    V3ProStar(size: 34)
                    Text(head).font(.title2.weight(.bold))
                    Text(text).foregroundStyle(.secondary)
                    Button("Découvrir Premium") { buy = true }.buttonStyle(V3PrimaryStyle(height: 52)).padding(.top, 6)
                }.fixedSize(horizontal: false, vertical: true).padding(20).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            }.sheet(isPresented: $buy) { V3Paywall() }
        }
    }
}

struct V3ProBadge: View {
    var body: some View {
        Text("Premium").font(.caption2.weight(.heavy)).foregroundStyle(V3Gold.ink)
            .padding(.horizontal, 8).frame(height: 20).background(V3Gold.fill, in: Capsule())
    }
}

struct V3GoldStyle: ButtonStyle {
    var height: CGFloat = 54
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 18, weight: .bold)).foregroundStyle(V3Gold.ink)
            .frame(maxWidth: .infinity).frame(height: height).background(V3Gold.fill, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(V3Motion.touch, value: configuration.isPressed)
    }
}

// MARK: - Page d'abonnement

struct V3Paywall: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var store = V3Store.shared
    @State private var year = true
    @State private var legal = false
    private var chosen: Product? { year ? pro.yearly : pro.monthly }
    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                HStack {
                    V3RoundButton(symbol: "xmark", size: 40, tint: V3C.ink) { dismiss() }.accessibilityLabel("Fermer")
                    Spacer()
                    Button("Restaurer") { Task { await pro.restore() } }.foregroundStyle(.secondary).disabled(pro.busy)
                }
                VStack(spacing: 10) {
                    V3Avatar(name: store.data?.user.name ?? "", size: 84, gold: true).padding(.bottom, 6)
                    Text("Premium").font(.system(size: 36, weight: .heavy)).foregroundStyle(V3Gold.fill)
                    Text("Un coach qui connaît chacune de tes séances.").font(.body).multilineTextAlignment(.center)
                }
                VStack(alignment: .leading, spacing: 16) {
                    line("bubble.left", "Coach", "Il lit tes séances et te dit quoi changer")
                    line("fork.knife", "Alimentation avancée", "Ta vraie dépense, tes repas autour des séances, et des rappels pour tes collations et ton eau")
                    line("paintbrush", "Thèmes exclusifs", "Or et Carbone")
                    line("star", "Anneau doré", "Autour de ta photo, visible par tes amis")
                    V3ProStarLegend()
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
                if pro.monthly == nil && pro.yearly == nil {
                    if pro.loading { ProgressView().padding(.vertical, 30) }
                    else {
                        VStack(spacing: 10) {
                            Text("Les abonnements ne sont pas disponibles pour le moment.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                            Button("Réessayer") { Task { await pro.load() } }.foregroundStyle(V3Gold.text)
                        }.padding(18).frame(maxWidth: .infinity).v3Card()
                    }
                } else {
                    VStack(spacing: 10) {
                        if let y = pro.yearly { plan(true, "Annuel", pro.yearlyPerMonth.map { "Soit \($0) par mois" } ?? "", y.displayPrice, pro.saving.map { "\($0) % de moins" } ?? "") }
                        if let m = pro.monthly { plan(false, "Mensuel", "", m.displayPrice, "") }
                    }
                    if let p = chosen {
                        VStack(spacing: 10) {
                            Button { Task { await pro.buy(p) } } label: {
                                if pro.busy { ProgressView().tint(V3Gold.ink) } else { Text(year && pro.trial ? "Essayer 7 jours gratuits" : "S'abonner") }
                            }.buttonStyle(V3GoldStyle()).disabled(pro.busy)
                            Text("\(year && pro.trial ? "Puis " : "")\(p.displayPrice) par \(year ? "an" : "mois"), renouvelé automatiquement. Annulable à tout moment dans les réglages de l'App Store.")
                                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                    }
                }
                if !pro.error.isEmpty { Text(pro.error).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center) }
                Button("Conditions et confidentialité") { legal = true }.font(.footnote).foregroundStyle(.secondary)
            }.padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(V3Background())
        .onChange(of: pro.active) { _, on in if on { dismiss() } }
        .onAppear { if pro.yearly == nil && pro.monthly != nil { year = false } }
        .sheet(isPresented: $legal) { NavigationStack { V3LegalPage().background(V3Background()).toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { legal = false } } } } }
        .preferredColorScheme(V3C.scheme)
    }
    func line(_ i: String, _ t: String, _ s: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: i).font(.system(size: 20, weight: .medium)).foregroundStyle(V3Gold.text).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) { Text(t).font(.body.weight(.semibold)); Text(s).font(.subheadline).foregroundStyle(.secondary) }
        }
    }
    func plan(_ y: Bool, _ t: String, _ sub: String, _ price: String, _ note: String) -> some View {
        let on = year == y
        return Button { Haptic.select(); year = y } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(on ? V3Gold.text : Color.secondary)
                VStack(alignment: .leading, spacing: 2) { Text(t).font(.body.weight(.semibold)); if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary) } }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) { Text(price).v3Rounded(19, .bold); if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(V3Gold.text) } }
            }.padding(.horizontal, 16).frame(minHeight: 66).foregroundStyle(V3C.ink)
            .background(on ? V3Gold.mid.opacity(0.13) : Color.clear, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).v3Card(22)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(on ? V3Gold.mid : .clear, lineWidth: 1.5))
        }.buttonStyle(V3PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Mon abonnement

struct V3PremiumPage: View {
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var store = V3Store.shared
    @State private var buy = false
    @State private var manage = false
    private var product: Product? { pro.plan == Premium.yearlyID ? pro.yearly : pro.monthly }
    private var day: String { guard let d = pro.until else { return "" }; let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "d MMMM yyyy"; return f.string(from: d) }
    var body: some View {
        V3Page(title: AppMode.free ? "Tout est inclus" : "Premium") {
            if AppMode.solo {
                VStack(alignment: .leading, spacing: 10) {
                    V3ProStar(size: 34)
                    Text("Toute l'app est à toi").font(.title2.weight(.bold))
                    Text("Le coach, l'alimentation avancée et les thèmes, sans rien payer.").foregroundStyle(.secondary)
                }.fixedSize(horizontal: false, vertical: true).padding(20).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            } else if AppMode.free {
                VStack(alignment: .leading, spacing: 10) {
                    V3ProStar(size: 34)
                    Text("Merci d'être parmi les premiers").font(.title2.weight(.bold))
                    Text("Tu as toute l'app, sans rien payer : le coach, l'alimentation avancée et les thèmes. En échange, dis-moi ce qui te plaît et ce qui coince.").foregroundStyle(.secondary)
                    NavigationLink(value: V3Route.feedback) { Text("Donner mon avis") }.buttonStyle(V3PrimaryStyle(height: 50)).padding(.top, 6)
                }.fixedSize(horizontal: false, vertical: true).padding(20).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            } else if pro.gift && !pro.active {
                VStack(alignment: .leading, spacing: 10) {
                    V3ProStar(size: 34)
                    Text("Premium t'est offert").font(.title2.weight(.bold))
                    Text("Tu étais là avant la sortie de \(AppMode.name) : tu gardes le coach, l'alimentation avancée et les thèmes, à vie et sans rien payer. Merci !").foregroundStyle(.secondary)
                }.fixedSize(horizontal: false, vertical: true).padding(20).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            } else if pro.granted && !pro.active {
                VStack(alignment: .leading, spacing: 10) {
                    V3ProStar(size: 34)
                    Text("Premium est actif").font(.title2.weight(.bold))
                    Text("Ton abonnement a été pris avec un autre compte Apple. Pour le changer ou l'annuler, utilise l'appareil où tu t'es abonné.").foregroundStyle(.secondary)
                }.fixedSize(horizontal: false, vertical: true).padding(20).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            } else if pro.active {
                VStack(alignment: .leading, spacing: 4) {
                    Text(pro.plan == Premium.yearlyID ? "Premium annuel" : "Premium mensuel").font(.subheadline.weight(.bold))
                    if let p = product { Text("\(p.displayPrice) par \(pro.plan == Premium.yearlyID ? "an" : "mois")").v3Rounded(28, .heavy).padding(.top, 8) }
                    if !day.isEmpty { Text(pro.renews ? "Prochain renouvellement le \(day)" : "Actif jusqu'au \(day), puis annulé").font(.subheadline) }
                }.foregroundStyle(V3Gold.ink).padding(20).frame(maxWidth: .infinity, alignment: .leading)
                .background(V3Gold.fill, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                V3Group {
                    Button { manage = true } label: { V3Row(leading: Image(systemName: "creditcard").foregroundStyle(V3C.accentSoft).frame(width: 26), title: "Changer ou annuler", subtitle: "Dans ton compte App Store") }.buttonStyle(V3PressStyle())
                    V3Divider()
                    NavigationLink(value: V3Route.appearance) { V3Row(leading: Image(systemName: "paintbrush").foregroundStyle(V3C.accentSoft).frame(width: 26), title: "Choisir un thème") }.buttonStyle(V3PressStyle())
                }
                Text("Si tu annules, tu gardes Premium jusqu'à la fin de la période payée. Tes séances, tes records et tes amis restent, quoi qu'il arrive.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    V3ProBadge()
                    Text("Coach, alimentation avancée et thèmes exclusifs").font(.title3.weight(.bold))
                    Text("Tout le reste de l'app est gratuit et le restera : séances, suivi, amis, flamme, journal des repas, scanner et recettes.").foregroundStyle(.secondary)
                    Button("Découvrir Premium") { buy = true }.buttonStyle(V3GoldStyle(height: 50))
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                Button("Restaurer mes achats") { Task { await pro.restore() } }.foregroundStyle(V3C.accentSoft).disabled(pro.busy)
                if !pro.error.isEmpty { Text(pro.error).font(.footnote).foregroundStyle(.secondary) }
            }
            V3ProStarLegend().padding(.horizontal, 16)
            if pro.unlocked { Button { CoachUI.shared.intro = true } label: { V3Row(leading: V3ProStar(size: 22).frame(width: 26), title: "Revoir la présentation", subtitle: AppMode.free ? "Le coach, l'alimentation et le reste" : "Tout ce que Premium débloque").v3Card(22) }.buttonStyle(V3PressStyle()) }
            if store.data?.user.admin == true && !AppMode.free {
                V3Header("Test (toi seul le vois)")
                Toggle(isOn: Binding(get: { pro.asFree }, set: { pro.asFree = $0; Task { await pro.refresh() } })) {
                    VStack(alignment: .leading, spacing: 2) { Text("Voir l'app sans Premium").font(.callout.weight(.semibold)); Text("Comme quelqu'un qui n'est pas ou plus abonné. Un thème exclusif repasse à l'orange.").font(.footnote).foregroundStyle(.secondary) }
                }.tint(V3C.accent).padding(16).v3Card(22)
            }
        }
        .task { await pro.refresh() }
        .sheet(isPresented: $buy) { V3Paywall() }
        .manageSubscriptionsSheet(isPresented: $manage)
        .onChange(of: manage) { _, open in if !open { Task { await pro.refresh() } } }
    }
}

// MARK: - Thèmes exclusifs (page Apparence)

struct V3PremiumThemes: View {
    let current: String
    let pick: (V3Palette) -> Void
    @ObservedObject private var pro = Premium.shared
    @State private var buy = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) { Text("EXCLUSIFS").font(.footnote).foregroundStyle(.secondary); V3ProStar(size: 14) }.padding(.leading, 16)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(V3Palette.allCases.filter(\.premium)) { p in
                    Button { if pro.unlocked { pick(p) } else { buy = true } } label: { V3ThemeTile(p: p, on: current == p.rawValue, locked: !pro.unlocked) }.buttonStyle(V3PressStyle())
                }
            }
        }.sheet(isPresented: $buy) { V3Paywall() }
    }
}

/// Mini-écran d'un thème : son fond, une carte et un bouton.
struct V3ThemeTile: View {
    let p: V3Palette
    let on: Bool
    var locked = false
    var body: some View {
        ZStack {
            Color(red: 0.024, green: 0.02, blue: 0.027)
            V3ThemeTexture(p: p)
            RadialGradient(colors: [p.glow, .clear], center: UnitPoint(x: 0.5, y: 0), startRadius: 0, endRadius: 190)
            VStack(spacing: 10) {
                HStack {
                    Text(p.name).font(.title3.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    if on { Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).foregroundStyle(.white, p.accent) }
                    else if locked { Image(systemName: "lock.fill").font(.footnote).foregroundStyle(.white.opacity(0.7)) }
                }.frame(height: 24)
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    Image(systemName: "dumbbell.fill").font(.system(size: 12, weight: .bold)).frame(width: 30, height: 30)
                        .background(LinearGradient(colors: p.gradient, startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Pecs A").font(.subheadline.weight(.bold))
                        Text("8 exercices").font(.caption2).foregroundStyle(p.soft)
                    }.lineLimit(1)
                    Spacer(minLength: 0)
                }.padding(10).background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Label("Commencer", systemImage: "play.fill").font(.caption.weight(.bold)).lineLimit(1)
                    .frame(maxWidth: .infinity).frame(height: 32)
                    .background(LinearGradient(colors: p.button, startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                    .overlay { if p == .carbone { Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 1) } }
            }.padding(14).foregroundStyle(.white)
        }
        .frame(height: 180).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(on ? p.accent : V3C.ink.opacity(0.1), lineWidth: on ? 2.5 : 1))
        .accessibilityElement(children: .ignore).accessibilityLabel(p.name + (locked ? ", avec Premium" : "")).accessibilityAddTraits(on ? .isSelected : [])
    }
}
