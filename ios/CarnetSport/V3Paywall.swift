import SwiftUI
import StoreKit

// MARK: - Page d'abonnement : noire et or, comme sur le site
// Les prix et la durée de l'essai viennent de l'App Store. Toujours sombre, quel que soit le thème choisi.

struct V3Paywall: View {
    /// Le titre change selon l'endroit d'où l'on vient (un record, la fin des analyses offertes).
    var title = "Un coach qui connaît chacune de tes séances"
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var pro = Premium.shared
    @State private var year = true
    @State private var legal = false
    @State private var card: Int? = 0
    /// La frise de l'essai se dessine quand elle arrive à l'écran.
    @State private var drawn = false
    @State private var scrolled = false
    @State private var mood = V3Mood.present
    /// L'achat vient d'aboutir.
    @State private var done = false
    @Namespace private var frame
    private static let night = Color(red: 0.043, green: 0.035, blue: 0.047), soft = Color(red: 0.73, green: 0.7, blue: 0.75)
    private var chosen: Product? { year ? pro.yearly : pro.monthly }
    private var trial: Bool { year && pro.trial }
    private var ready: Bool { pro.monthly != nil || pro.yearly != nil }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 0) {
                    head
                    cards.padding(.top, 16)
                    if ready { plans.padding(.top, 14); terms.padding(.top, 20) } else { missing.padding(.top, 20) }
                    note("Ce qui reste gratuit", "Tes séances, ton suivi, tes amis et tes repas. Si tu arrêtes Premium, tu gardes tout ça.").padding(.top, 12)
                    Button("Conditions et confidentialité") { legal = true }.font(.footnote.weight(.semibold)).foregroundStyle(Self.soft).frame(minHeight: 44).padding(.top, 6)
                }.padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 12)
                    .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView(axis: .vertical)).minY < -40 } action: { scrolled = $0 }
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom, spacing: 0) { if ready { buyBar } }
            .overlay(alignment: .top) { bar }
            .opacity(done ? 0 : 1).allowsHitTesting(!done)
            if done { V3PremiumWelcome(price: pro.yearly?.displayPrice ?? "") { dismiss() }.transition(.opacity) }
        }
        .background { ZStack { Self.night; RadialGradient(colors: [Color(red: 0.44, green: 0.28, blue: 0.06), .clear], center: UnitPoint(x: 0.5, y: 0.12), startRadius: 0, endRadius: 380) }.ignoresSafeArea() }
        .foregroundStyle(.white).environment(\.colorScheme, .dark).preferredColorScheme(.dark)
        .onChange(of: pro.unlocked) { _, on in if on { Haptic.note(.success); withAnimation(V3Motion.pass) { done = true } } }
        .onAppear { if pro.yearly == nil && pro.monthly != nil { year = false } }
        .task {
            if !ready && !pro.loading { await pro.load() }
            try? await Task.sleep(nanoseconds: 450_000_000); mood = .salut
            try? await Task.sleep(nanoseconds: 1_900_000_000); mood = .present
        }
        .sheet(isPresented: $legal) { NavigationStack { V3LegalPage().background(V3Background()).toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { legal = false } } } }.foregroundStyle(V3C.ink).environment(\.colorScheme, V3C.scheme).preferredColorScheme(V3C.scheme) }
    }

    // MARK: Haut de page

    private var bar: some View {
        HStack {
            V3RoundButton(symbol: "xmark", tint: .white) { dismiss() }.accessibilityLabel("Fermer")
            Spacer()
            Button("Restaurer") { Task { await pro.restore() } }.font(.subheadline.weight(.semibold)).foregroundStyle(Self.soft).frame(minHeight: 44).disabled(pro.busy)
        }.padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 14)
            .background { LinearGradient(stops: [.init(color: Self.night, location: 0), .init(color: Self.night.opacity(0.9), location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom).ignoresSafeArea().opacity(scrolled ? 1 : 0).animation(.easeOut(duration: 0.25), value: scrolled) }
    }
    private var head: some View {
        VStack(spacing: 6) {
            ZStack { V3GoldRing(line: 5); V3Mascot(mood: mood, height: 90) }.frame(width: 140, height: 140).padding(.bottom, 4)
            HStack(spacing: 7) { V3ProStar(size: 17).accessibilityHidden(true); Text("Premium").font(.body.weight(.bold)) }.foregroundStyle(V3Gold.mid)
            Text(title).font(.system(size: 28, weight: .bold)).tracking(-0.6).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: Le coach au travail

    private var cards: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    demo(0, "Avant la séance", "Il prépare tes charges") { row("Développé haltères", "26 kg × 8"); line; row("Développé incliné", "22 kg × 8") }
                    demo(1, "Après la séance", "Il te dit quoi changer") { row("Repos sur la fin", "2 min"); line; row("Élévations latérales", "essaie 9 kg") }
                    demo(2, "Quand tu veux", "Il répond à tes questions") {
                        say("J'ai mal dormi, je fais quoi ?", me: true).padding(.bottom, 6)
                        say("Garde tes charges et enlève une série.", me: false)
                    }
                    demo(3, "Chaque jour", "Ta vraie dépense, tes repas") { row("Dépense mesurée", "2 810 kcal"); line; row("Avant ta séance", "banane") }
                }.scrollTargetLayout().fixedSize(horizontal: false, vertical: true)
            }
            .scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned).scrollPosition(id: $card)
            .contentMargins(.horizontal, 18, for: .scrollContent).padding(.horizontal, -18)
            HStack(spacing: 7) { ForEach(0..<4, id: \.self) { i in Circle().fill(i == (card ?? 0) ? V3Gold.mid : .white.opacity(0.28)).frame(width: 7, height: 7).scaleEffect(i == (card ?? 0) ? 1.25 : 1) } }
                .animation(V3Motion.touch, value: card).accessibilityHidden(true)
            Text("Exemples").font(.caption).foregroundStyle(Self.soft)
        }
    }
    private func demo<V: View>(_ id: Int, _ when: String, _ what: String, @ViewBuilder _ v: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(when).font(.subheadline.weight(.semibold)).foregroundStyle(V3Gold.mid)
            Text(what).font(.title3.weight(.bold)).padding(.top, 1)
            Spacer(minLength: 10)
            v()
        }.padding(.horizontal, 18).padding(.vertical, 16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .containerRelativeFrame(.horizontal) { w, _ in w * 0.86 }.id(id).accessibilityElement(children: .combine)
    }
    private var line: some View { Rectangle().fill(.white.opacity(0.1)).frame(height: 1) }
    private func row(_ a: String, _ b: String) -> some View {
        HStack { Text(a).font(.subheadline.weight(.semibold)); Spacer(minLength: 8); Text(b).font(.subheadline.weight(.bold)).foregroundStyle(V3Gold.light) }.padding(.vertical, 7)
    }
    private func say(_ t: String, me: Bool) -> some View {
        Text(t).font(.subheadline).foregroundStyle(me ? V3Gold.ink : .white).padding(.horizontal, 13).padding(.vertical, 7)
            .background(me ? V3Gold.mid : .white.opacity(0.12), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .frame(maxWidth: .infinity, alignment: me ? .trailing : .leading).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Prix

    private var plans: some View {
        VStack(spacing: 10) {
            if let y = pro.yearly { plan(true, "Annuel", pro.yearlyPerMonth.map { "Soit \($0) par mois" } ?? "", y.displayPrice, "an", pro.saving.map { "\($0) % de moins" } ?? "") }
            if let m = pro.monthly { plan(false, "Mensuel", "Sans engagement", m.displayPrice, "mois", "") }
        }
    }
    /// Le montant vraiment débité est le plus gros texte de la ligne : c'est la règle d'Apple, et c'est plus clair.
    private func plan(_ y: Bool, _ name: String, _ sub: String, _ price: String, _ per: String, _ note: String) -> some View {
        let on = year == y, shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return Button { guard !on else { return }; Haptic.select(); withAnimation(V3Motion.pass) { year = y } } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(name).font(.body.weight(.bold))
                        if !note.isEmpty { Text(note).font(.caption.weight(.bold)).foregroundStyle(V3Gold.light).padding(.horizontal, 8).padding(.vertical, 2).background(V3Gold.mid.opacity(0.2), in: Capsule()) }
                    }
                    if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(Self.soft) }
                }.lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                HStack(alignment: .firstTextBaseline, spacing: 4) { Text(price).v3Rounded(26, .bold); Text("/ \(per)").font(.footnote.weight(.medium)) }.lineLimit(1).minimumScaleFactor(0.7).layoutPriority(1)
            }.padding(.horizontal, 18).frame(minHeight: 76).contentShape(Rectangle())
                .background(.white.opacity(0.065), in: shape)
                .background { if on { shape.fill(V3Gold.mid.opacity(0.13)).overlay(shape.strokeBorder(V3Gold.mid, lineWidth: 2)).matchedGeometryEffect(id: "choix", in: frame) } }
        }.buttonStyle(V3PressStyle()).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
    }
    /// Les deux explications sont superposées : changer de formule ne fait rien sauter dans la page.
    private var terms: some View {
        ZStack(alignment: .topLeading) {
            steps.opacity(trial ? 1 : 0).offset(y: trial ? 0 : 14).accessibilityHidden(!trial)
            note(year ? "Un seul paiement par an" : "Tu paies mois par mois", year ? "\(pro.yearly?.displayPrice ?? "") aujourd'hui, puis chaque année à la même date." : "\(pro.monthly?.displayPrice ?? "") aujourd'hui, puis chaque mois à la même date.\(pro.trial ? " L'essai gratuit est réservé à l'annuel." : "")")
                .opacity(trial ? 0 : 1).offset(y: trial ? 14 : 0).accessibilityHidden(trial)
        }
        .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView(axis: .vertical)).minY < 480 } action: { if $0 { drawn = true } }
    }
    @ViewBuilder private var steps: some View {
        if pro.trial {
            VStack(alignment: .leading, spacing: 0) {
                step(0, "Aujourd'hui, 0 €", "Premium s'ouvre en entier.")
                step(1, "Le \(V3Trial.day(in: pro.trialDays - V3Trial.notice)), on te prévient", "Une notification, \(V3Trial.notice) jours avant la fin de l'essai.")
                step(2, "Le \(V3Trial.day(in: pro.trialDays)), \(pro.yearly?.displayPrice ?? "")", "Sauf si tu annules au moins 24 heures avant.")
            }
        }
    }
    private func step(_ i: Int, _ t: String, _ s: String) -> some View {
        let wait = Double(i) * 0.24 + 0.25
        return HStack(alignment: .top, spacing: 14) {
            Circle().fill(V3Gold.mid.opacity(0.22)).frame(width: 24, height: 24)
                .overlay { Circle().fill(V3Gold.mid).frame(width: 12, height: 12).scaleEffect(drawn ? 1 : 0.01).animation(V3Motion.pass.delay(wait), value: drawn) }
            VStack(alignment: .leading, spacing: 1) { Text(t).font(.body.weight(.bold)); Text(s).font(.subheadline).foregroundStyle(Self.soft) }.fixedSize(horizontal: false, vertical: true).padding(.bottom, i < 2 ? 16 : 0)
        }
        .background(alignment: .topLeading) {
            if i < 2 {
                ZStack { Rectangle().fill(V3Gold.mid.opacity(0.22)); Rectangle().fill(V3Gold.mid).scaleEffect(y: drawn ? 1 : 0, anchor: .top).animation(V3Motion.pass.delay(wait + 0.12), value: drawn) }
                    .frame(width: 3).padding(.leading, 10.5).padding(.top, 24)
            }
        }.accessibilityElement(children: .combine)
    }
    private func note(_ t: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(t).font(.body.weight(.bold)); Text(s).font(.subheadline).foregroundStyle(Self.soft) }.fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 18).padding(.vertical, 15).frame(maxWidth: .infinity, alignment: .leading).background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
    @ViewBuilder private var missing: some View {
        if pro.loading { ProgressView().tint(.white).padding(.vertical, 40) }
        else {
            VStack(spacing: 6) {
                Text("Les abonnements ne sont pas disponibles pour le moment.").foregroundStyle(Self.soft).multilineTextAlignment(.center)
                Button("Réessayer") { Task { await pro.load() } }.font(.body.weight(.semibold)).foregroundStyle(V3Gold.mid).frame(minHeight: 44)
            }.padding(18).frame(maxWidth: .infinity).background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }
    private var buyBar: some View {
        VStack(spacing: 8) {
            if !pro.error.isEmpty { Text(pro.error).font(.footnote.weight(.semibold)).foregroundStyle(Color(red: 1, green: 0.55, blue: 0.5)).multilineTextAlignment(.center) }
            Button { if let p = chosen { Task { await pro.buy(p) } } } label: {
                ZStack {
                    Text("Essayer \(pro.trialDays) jours gratuits").opacity(!pro.busy && trial ? 1 : 0).accessibilityHidden(!trial)
                    Text("S'abonner").opacity(!pro.busy && !trial ? 1 : 0).accessibilityHidden(trial)
                    if pro.busy { ProgressView().tint(V3Gold.ink) }
                }
            }.buttonStyle(V3GoldStyle()).disabled(pro.busy || chosen == nil)
            if let p = chosen {
                Text("\(trial ? "Puis " : "")\(p.displayPrice) par \(year ? "an" : "mois"), renouvelé automatiquement. Annulable à tout moment dans les réglages de l'App Store.")
                    .font(.footnote).foregroundStyle(Self.soft).multilineTextAlignment(.center).contentTransition(.opacity).lineLimit(3, reservesSpace: false).fixedSize(horizontal: false, vertical: true)
            }
        }.padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 10)
            .background { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: Self.night, location: 0.12), .init(color: Self.night, location: 1)], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
    }
}

/// L'anneau d'or qui tourne lentement. Seule sa rotation change : rien n'est redessiné.
struct V3GoldRing: View {
    var line: CGFloat = 6
    @State private var turn = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        Circle().strokeBorder(V3Gold.ring, lineWidth: line).rotationEffect(.degrees(turn ? 360 : 0))
            .animation(reduce ? nil : .linear(duration: 9).repeatForever(autoreverses: false), value: turn)
            .onAppear { turn = true }.accessibilityHidden(true)
    }
}

/// Les dates de l'essai, écrites en toutes lettres.
enum V3Trial {
    /// Le rappel part ce nombre de jours avant la fin.
    static let notice = 2
    static func text(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "d MMMM"
        let t = f.string(from: d); return t.hasPrefix("1 ") ? "1er" + t.dropFirst(1) : t
    }
    static func day(in n: Int) -> String { text(Calendar.current.date(byAdding: .day, value: max(0, n), to: Date()) ?? Date()) }
}

/// Juste après l'achat : Braizy lève sa barre, et les dates de l'essai sont rappelées.
private struct V3PremiumWelcome: View {
    let price: String
    let close: () -> Void
    @ObservedObject private var pro = Premium.shared
    @State private var up = false
    /// nil tant que la personne n'a pas répondu à la question d'iOS.
    @State private var told: Bool?
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 30)
            ZStack { V3GoldRing(line: 8); V3Mascot(mood: up ? .fiere : .present, height: 118, arms: true, rod: V3Gold.mid); if up { V3Sparks() } }
                .frame(width: 270, height: 270).scaleEffect(up ? 1 : 0.86).animation(V3Motion.pass, value: up)
            Text("Premium est à toi").font(.system(size: 34, weight: .bold)).tracking(-0.8).padding(.top, 28).accessibilityAddTraits(.isHeader)
            Text(message).foregroundStyle(Color(red: 0.92, green: 0.85, blue: 0.7)).padding(.top, 8)
            if pro.trialEnd != nil, told == false {
                Button("Activer les notifications pour le rappel") { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) } }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(V3Gold.mid).frame(minHeight: 44).padding(.top, 6)
            }
            Spacer(minLength: 30)
            Button("C'est parti", action: close).buttonStyle(V3GoldStyle())
        }.multilineTextAlignment(.center).padding(.horizontal, 22).padding(.bottom, 16)
            .task {
                try? await Task.sleep(nanoseconds: 350_000_000); up = true
                // L'abonnement est relu juste après l'achat : on attend de savoir s'il commence par un essai.
                for _ in 0..<20 where !pro.active { try? await Task.sleep(nanoseconds: 250_000_000) }
                guard pro.trialEnd != nil else { return }
                try? await Task.sleep(nanoseconds: 1_300_000_000)
                let ok = await Notifier.ask(); withAnimation(V3Motion.pass) { told = ok }
                pro.remind()
            }
    }
    private var message: String {
        guard let end = pro.trialEnd, let day = Calendar.current.date(byAdding: .day, value: -V3Trial.notice, to: end) else { return "Ton coach suit maintenant chacune de tes séances." }
        return "\(told == false ? "" : "Rappel le \(V3Trial.text(day)). ")Premier paiement de \(price) le \(V3Trial.text(end)), sauf si tu annules au moins 24 heures avant."
    }
}

/// Une poignée d'étincelles dorées qui partent vers le haut, une seule fois.
struct V3Sparks: View {
    @State private var out = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack {
            if !reduce {
                ForEach(0..<16, id: \.self) { i in
                    let a = Double.pi * (1.08 + Double(i) / 15 * 0.84), far = 110 + Double(i * 53 % 90)
                    Circle().fill(V3Gold.light).frame(width: 7, height: 7).scaleEffect(out ? 1.1 : 0.4)
                        .offset(x: out ? cos(a) * far : 0, y: out ? sin(a) * far : 0).opacity(out ? 0 : 1)
                        .animation(.timingCurve(0.12, 0.7, 0.3, 1, duration: 1.3 + Double(i % 5) * 0.16), value: out)
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true).onAppear { out = true }
    }
}
