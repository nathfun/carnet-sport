import SwiftUI

// MARK: - Petits messages de première fois, et présentation de Premium

/// Ce que ce compte a déjà vu, sur cet iPhone.
@MainActor final class V3Hints: ObservableObject {
    static let shared = V3Hints()
    @Published private var tick = 0
    private func key(_ k: String) -> String { "vu-\(k)-\(V3Store.shared.data?.user.handle ?? "")" }
    func seen(_ k: String) -> Bool { UserDefaults.standard.bool(forKey: key(k)) }
    func done(_ k: String) { guard !seen(k) else { return }; UserDefaults.standard.set(true, forKey: key(k)); withAnimation(.easeOut(duration: 0.25)) { tick += 1 } }
    func reset() { for k in ["brief", "phrase", "seance", "analyse", "suivi"] { UserDefaults.standard.removeObject(forKey: key(k)) }; tick += 1 }
}

/// Un message d'aide affiché une seule fois, à l'endroit où il sert.
struct V3Hint: View {
    let key: String
    let title: String
    let text: String
    /// La pointe vise ce qui est dessous (sinon ce qui est au-dessus).
    var down = false
    @ObservedObject private var hints = V3Hints.shared
    @ObservedObject private var tour = V3Tour.shared
    var body: some View {
        // Pendant la visite guidée, une seule bulle à la fois.
        if !hints.seen(key), tour.index == nil {
            VStack(alignment: .leading, spacing: 0) {
                if !down { tip }
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.callout.weight(.bold))
                    Text(text).font(.subheadline).opacity(0.92)
                    Button("Compris") { Haptic.select(); hints.done(key) }
                        .font(.subheadline.weight(.bold)).buttonStyle(.plain).frame(maxWidth: .infinity, minHeight: 34, alignment: .trailing)
                }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)
                    .frame(maxWidth: .infinity, alignment: .leading).background(V3C.accent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                if down { tip.rotationEffect(.degrees(180)) }
            }.foregroundStyle(.white).transition(.opacity)
        }
    }
    private var tip: some View {
        Path { p in p.move(to: CGPoint(x: 0, y: 9)); p.addLine(to: CGPoint(x: 10, y: 0)); p.addLine(to: CGPoint(x: 20, y: 9)); p.closeSubpath() }
            .fill(V3C.accent).frame(width: 20, height: 9).padding(.horizontal, 26).accessibilityHidden(true)
    }
}

/// Première ouverture de Premium : ce qui vient de s'ouvrir, puis deux ou trois questions pour personnaliser le coach.
struct V3PremiumIntro: View {
    @ObservedObject private var ai = CoachAI.shared
    @ObservedObject private var nut = Nut.shared
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var obj = ""
    @State private var sens = ""
    @State private var tone = 0
    @State private var consent = false
    @State private var busy = false
    private let tones = ["direct", "doux", "tech"]
    enum Kind: Hashable { case hello, before, during, after, chat, food, me }
    private var pages: [Kind] { ai.open ? [.hello, .before, .during, .after, .chat, .food, .me] : [.hello, .before, .during, .after, .food, .me] }
    private var last: Bool { page >= pages.count - 1 }
    var body: some View {
        VStack(spacing: 0) {
            HStack { Spacer(); if !last { Button("Passer") { withAnimation { page = pages.count - 1 } }.font(.subheadline.weight(.semibold)).foregroundStyle(.secondary) } }.frame(height: 44).padding(.horizontal, 20)
            TabView(selection: $page) {
                ForEach(Array(pages.enumerated()), id: \.offset) { i, k in
                    ScrollView { content(k).padding(.horizontal, 22).padding(.vertical, 10) }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively).tag(i)
                }
            }.tabViewStyle(.page(indexDisplayMode: .never))
            HStack(spacing: 6) { ForEach(0..<pages.count, id: \.self) { k in Capsule().fill(k == page ? V3C.accent : V3C.ink.opacity(0.18)).frame(width: k == page ? 18 : 6, height: 6) } }
                .padding(.vertical, 14).accessibilityElement().accessibilityLabel("Page \(page + 1) sur \(pages.count)")
            Button(last ? "C'est parti" : "Suivant") { last ? finish() : withAnimation(V3Motion.pass) { page += 1 } }
                .buttonStyle(V3PrimaryStyle(height: 56)).disabled(busy).padding(.horizontal, 20).padding(.bottom, 12)
        }
        .foregroundStyle(V3C.ink).background(V3Background()).preferredColorScheme(V3C.scheme).tint(V3C.accent)
        .onAppear { V3Hints.shared.done("premium"); V3Hints.shared.reset() }
        .task {
            if let v = await nut.get(CoachMe.self, "coachme") { obj = v.obj; sens = v.sens; tone = tones.firstIndex(of: v.tone) ?? 0 }
            await ai.load(true)
        }
        .sheet(isPresented: $consent, onDismiss: { dismiss() }) { V3CoachConsent() }
    }
    func finish() {
        busy = true
        Task { @MainActor in
            _ = await nut.get(CoachMe.self, "coachset", ["obj": obj, "sens": sens, "tone": tones[tone]]); nut.rev += 1; busy = false
            Haptic.note(.success)
            if ai.open && ai.st?.ok != true { consent = true } else { dismiss() }
        }
    }

    func head(_ t: String, _ s: String, _ place: String = "") -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t).font(.system(size: 31, weight: .bold)).tracking(-0.5)
            Text(s).font(.body).foregroundStyle(.secondary)
            if !place.isEmpty { Label(place, systemImage: "mappin.and.ellipse").font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft).padding(.top, 2) }
        }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
    func sample<V: View>(@ViewBuilder _ v: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 8) { v(); Text("Exemple").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 6) }.allowsHitTesting(false)
    }
    @ViewBuilder func content(_ k: Kind) -> some View {
        VStack(alignment: .leading, spacing: 26) {
            switch k {
            case .hello:
                V3ProStar(size: 110).padding(.top, 40)
                head(AppMode.free ? "Tout est inclus pour toi" : "Bienvenue dans Premium", "Tu as maintenant un coach qui suit chacune de tes séances. Voici ce qui vient de s'ouvrir, en une minute.")
                V3ProStarLegend()
            case .before:
                sample { V3Group { CoachLoadRow(n: "Développé haltères", s: "La dernière fois 24 kg", v: "26 kg × 8", k: "up"); V3Divider(inset: 18); CoachLoadRow(n: "Développé incliné", s: "Vise 10 répétitions pour monter", v: "22 kg × 8", k: "") } }
                head("Avant : il prépare tes charges", "Il regarde ce que tu as vraiment fait la dernière fois et te dit quand monter, garder ou alléger.", "Accueil, les jours où une séance est prévue")
            case .during:
                sample { CoachTipCard(tip: CoachTip(k: "good", t: "Nouveau record", s: "26 kg × 8, contre 24 kg × 10 avant. Prends 2 min 30 avant la suivante.")) }
                head("Pendant : il t'accompagne", ai.open ? "Une phrase entre deux séries, seulement quand elle est utile. Et tu peux lui écrire en pleine séance si tu es fatigué, pressé ou gêné." : "Une phrase entre deux séries, seulement quand elle est utile. Ça marche même sans réseau.", ai.open ? "Dans ta séance, sous les séries : « Demander au coach »" : "Dans ta séance, sous les séries")
            case .after:
                sample {
                    VStack(alignment: .leading, spacing: 14) { point("good", "Nouveau record au développé", "Ta force estimée passe de 32 à 33 kg."); point("watch", "Repos courts sur la fin", "1 min 25 au lieu de 2 min.") }
                        .padding(18).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                }
                head("Après : il analyse", "Ce qui a progressé, ce qui a coincé, et ce qu'il prévoit pour la prochaine fois. Chaque semaine, il fait aussi le bilan.", "Fin de séance, puis Outils, Coach")
            case .chat:
                sample {
                    VStack(alignment: .leading, spacing: 8) {
                        say("J'ai une gêne à l'épaule en bas du mouvement", me: true); say("On allège la poussée ce soir. Je te propose de remplacer le développé haltères.", me: false)
                        V3Group { CoachLoadRow(n: "Développé haltères", s: "devient", v: "Chest press", k: "up") }
                    }
                }
                head("Tu peux lui parler", "Une douleur, un doute, un changement de programme. Il propose, tu décides : rien ne change sans que tu appuies sur « Appliquer ».", "Accueil, séance, analyse, et Outils, Coach")
            case .food:
                sample {
                    V3Group {
                        perk("chart.xyaxis.line", "Bilan et analyses", "Ta vraie dépense, tes graphiques"); V3Divider(inset: 58)
                        perk("fork.knife", "Autour de ta séance", "Quoi manger avant et après"); V3Divider(inset: 58)
                        perk("paintbrush", "Thèmes exclusifs", "Or et Carbone")
                    }
                }
                head("Et le reste", "L'alimentation avancée, des thèmes exclusifs et un anneau doré autour de ta photo.", "Outils, Alimentation, et Réglages, Apparence")
            case .me:
                head("Fais connaissance avec ton coach", "Il s'en sert pour adapter ses conseils. Tu peux passer et tout changer plus tard.")
                VStack(alignment: .leading, spacing: 8) { V3Header("Ton objectif"); field("Prendre du muscle, courir un 10 km…", $obj) }
                VStack(alignment: .leading, spacing: 8) { V3Header("Un point sensible ? (facultatif)"); field("Épaule droite, bas du dos…", $sens) }
                VStack(alignment: .leading, spacing: 8) { V3Header("Il te parle comment ?"); V3Segment(options: ["Direct", "Encourageant", "Technique"], selected: $tone) }
            }
        }
    }
    func point(_ k: String, _ t: String, _ s: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) { Circle().fill(CoachC.color(k)).frame(width: 10, height: 10); VStack(alignment: .leading, spacing: 2) { Text(t).font(.body.weight(.semibold)); Text(s).font(.subheadline).foregroundStyle(.secondary) } }
    }
    func say(_ t: String, me: Bool) -> some View {
        Text(t).font(.callout).foregroundStyle(me ? .white : V3C.ink).padding(.horizontal, 15).padding(.vertical, 11).background(me ? V3C.accent : V3C.fill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .frame(maxWidth: .infinity, alignment: me ? .trailing : .leading).fixedSize(horizontal: false, vertical: true)
    }
    func perk(_ i: String, _ t: String, _ s: String) -> some View { V3Row(leading: Image(systemName: i).font(.system(size: 19, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 30), title: t, subtitle: s, chevron: false) }
    func field(_ p: String, _ v: Binding<String>) -> some View { TextField(p, text: v).padding(.horizontal, 18).frame(height: 54).v3Card(20) }
}

/// Fenêtres du coach posées sur toute l'app : fin de séance et présentation de Premium.
/// La présentation ne suit jamais la visite guidée : elle attend la fin de la première séance ou la prochaine ouverture.
struct CoachHost: ViewModifier {
    let workout: Bool
    let offer: (Double) -> Void
    @ObservedObject private var coach = CoachUI.shared
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var store = V3Store.shared
    func body(content: Content) -> some View {
        content
            .background { Color.clear.fullScreenCover(isPresented: $coach.intro) { V3PremiumIntro() } }
            .sheet(item: $coach.ended) { V3EndSheet(id: $0.id, test: $0.test).presentationDragIndicator(.visible) }
            .onAppear { offer(4) }
            .onChange(of: store.data?.user.handle ?? "") { _, u in if !u.isEmpty { Task { await pro.refresh() } } }
            .onChange(of: pro.unlocked) { _, on in if on { offer(1.6) } }
            .onChange(of: coach.ended == nil) { _, closed in if closed { offer(1) } }
            .onChange(of: workout) { _, on in if !on { offer(1.6) } }
    }
}
