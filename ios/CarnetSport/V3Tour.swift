import SwiftUI

// MARK: - Visite guidée : elle accompagne à travers les onglets et met en lumière les éléments importants.

final class V3Tour: ObservableObject {
    static let shared = V3Tour()
    struct Step {
        let tab: String
        let anchor: String?
        let icon: String
        let title: String
        let text: String
    }
    static let steps: [Step] = [
        Step(tab: "home", anchor: nil, icon: "hand.wave.fill", title: "Bienvenue", text: "Je te fais faire le tour en 1 minute. Touche « Suivant » pour avancer, ou « Passer » si tu préfères découvrir seul."),
        Step(tab: "home", anchor: "today", icon: "play.circle.fill", title: "Ta séance du jour", text: "Ce qui est prévu aujourd'hui s'affiche ici. Touche Commencer : l'app te guide série par série, avec les chronos de repos."),
        Step(tab: "home", anchor: "week", icon: "calendar", title: "Ta semaine", text: "Tes jours d'entraînement de la semaine. Touche-la pour ouvrir le calendrier et planifier tes séances."),
        Step(tab: "home", anchor: "flame", icon: "flame.fill", title: "Ta flamme", text: "Chaque semaine où tu atteins ton objectif de séances, elle grandit. Ne la laisse pas s'éteindre !"),
        Step(tab: "home", anchor: "feed", icon: "person.2.fill", title: "Le fil de tes amis", text: "Plus bas sur l'accueil : les séances de tes amis et des gens de ta salle. Tu peux ajouter des photos et un texte aux tiennes."),
        Step(tab: "home", anchor: "avatar", icon: "person.crop.circle.fill", title: "Ton profil", text: "Ta photo, ta carte athlète avec ton QR code pour ajouter des amis, ta confidentialité et les réglages."),
        Step(tab: "program", anchor: "tab:program", icon: "dumbbell.fill", title: "Séances", text: "Tes séances et ton calendrier. Dis-moi où tu t'entraînes : la bibliothèque et tes programmes s'adaptent au matériel de ta salle."),
        Step(tab: "progress", anchor: "tab:progress", icon: "chart.bar.fill", title: "Progrès", text: "Ton journal, tes records, ta charge max, les courbes de chaque exercice, tes mesures et tes bilans du mois."),
        Step(tab: "tools", anchor: "tab:tools", icon: "square.grid.2x2.fill", title: "Outils", text: "Le journal de tes repas, le scanner de produits et plus de 200 recettes. Et aussi les chronos et ta charge max. La petite étoile dorée signale ce qui est dans Premium."),
        Step(tab: "me", anchor: "tab:me", icon: "person.fill", title: "Moi", text: "Tes stats, tes badges et ta carte athlète. Incline ton iPhone pour la voir bouger, touche-la pour la retourner."),
        Step(tab: "home", anchor: nil, icon: "checkmark.seal.fill", title: "Tu es prêt 💪", text: "Tu peux revoir cette visite quand tu veux dans Réglages › Compte. Bonne séance !"),
    ]
    @Published var index: Int? = nil
    /// Positions des éléments à montrer. Elles changent à chaque pixel de défilement : on ne prévient l'écran que pendant la visite, sinon toute l'app se redessine en continu.
    private(set) var frames: [String: CGRect] = [:]
    func place(_ id: String, _ f: CGRect) {
        guard frames[id] != f else { return }
        if index != nil { objectWillChange.send() }
        frames[id] = f
    }
    var step: Step? { index.map { Self.steps[$0] } }
    func start() { withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { index = 0 } }
    func next() {
        Haptic.select()
        guard let i = index else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { index = i + 1 < Self.steps.count ? i + 1 : nil }
        if index == nil { finish() }
    }
    func back() { guard let i = index, i > 0 else { return }; withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { index = i - 1 } }
    func skip() { withAnimation(.easeOut(duration: 0.25)) { index = nil }; finish() }
    private func finish() {
        UserDefaults.standard.set(true, forKey: "tourDone"); PhoneUI.shared.command("tourdone")
        // Course ou vélo choisis : on propose tout de suite Apple Santé pour importer les sorties.
        if let d = V3Store.shared.data, d.hasRun || d.hasBike, AppMode.proches || d.user.admin != true, !UserDefaults.standard.bool(forKey: "healthAsked") {
            UserDefaults.standard.set(true, forKey: "healthAsked")
            Task { @MainActor in try? await Task.sleep(nanoseconds: 600_000_000); await HealthImport.shared.sync(request: true) }
        }
    }
}

extension View {
    /// Repère un élément pour la visite guidée.
    func tourAnchor(_ id: String) -> some View {
        background(GeometryReader { g in
            Color.clear
                .onAppear { V3Tour.shared.place(id, g.frame(in: .global)) }
                .onChange(of: g.frame(in: .global)) { _, f in V3Tour.shared.place(id, f) }
        })
    }
}

struct V3TourOverlay: View {
    @ObservedObject private var t = V3Tour.shared
    var body: some View {
        GeometryReader { g in
            if let i = t.index, let s = t.step {
                let screen = CGRect(origin: .zero, size: g.size)
                let hole = target(s, screen: screen, g: g)
                ZStack(alignment: .topLeading) {
                    // voile sombre avec une découpe autour de l'élément
                    Canvas { ctx, size in
                        var p = Path(CGRect(origin: .zero, size: size))
                        if let h = hole { p.addRoundedRect(in: h, cornerSize: CGSize(width: min(26, h.height / 2), height: min(26, h.height / 2))) }
                        ctx.fill(p, with: .color(.black.opacity(0.68)), style: FillStyle(eoFill: true))
                    }
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { t.next() }
                    if let h = hole {
                        RoundedRectangle(cornerRadius: min(26, h.height / 2), style: .continuous)
                            .stroke(V3C.accent, lineWidth: 2.5)
                            .frame(width: h.width, height: h.height).position(x: h.midX, y: h.midY)
                            .shadow(color: V3C.accent.opacity(0.6), radius: 12)
                            .allowsHitTesting(false)
                    }
                    bubble(s, i: i)
                        .frame(width: max(0, min(g.size.width - 32, 380)))
                        .position(x: g.size.width / 2, y: bubbleY(hole, size: g.size))
                }
                .transition(.opacity)
            }
        }
        .ignoresSafeArea()
    }
    /// Zone mise en lumière, en coordonnées de l'écran. Les onglets sont repérés dans la barre du bas.
    func target(_ s: V3Tour.Step, screen: CGRect, g: GeometryProxy) -> CGRect? {
        guard let a = s.anchor else { return nil }
        if a.hasPrefix("tab:") {
            let order = ["home", "program", "progress", "tools", "me"]
            guard let k = order.firstIndex(of: String(a.dropFirst(4))) else { return nil }
            let bottom = (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.keyWindow?.safeAreaInsets.bottom) ?? 34
            let bar = CGRect(x: 16, y: g.size.height - bottom - 62, width: g.size.width - 32, height: 62)
            let w = bar.width / 5
            return CGRect(x: bar.minX + w * CGFloat(k) + 2, y: bar.minY + 2, width: w - 4, height: bar.height - 4)
        }
        guard let f = t.frames[a], f.width > 0 else { return nil }
        let r = f.insetBy(dx: -8, dy: -8)
        // élément hors de l'écran (ex. le fil plus bas) : on ne découpe que la partie visible
        let vis = r.intersection(screen.insetBy(dx: 0, dy: 40))
        return vis.height > 40 ? vis : nil
    }
    func bubbleY(_ hole: CGRect?, size: CGSize) -> CGFloat {
        guard let h = hole else { return size.height * 0.45 }
        return h.midY > size.height * 0.5 ? max(150, h.minY - 120) : min(size.height - 160, h.maxY + 120)
    }
    func bubble(_ s: V3Tour.Step, i: Int) -> some View {
        let n = V3Tour.steps.count
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: s.icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 36, height: 36).background(V3C.accentGradient, in: Circle())
                Text(s.title).font(.system(size: 20, weight: .bold)).foregroundStyle(V3C.ink)
                Spacer()
                Text("\(i + 1)/\(n)").font(.footnote.weight(.semibold)).foregroundStyle(.secondary).monospacedDigit()
            }
            Text(s.text).font(.subheadline).foregroundStyle(V3C.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(0..<n, id: \.self) { k in Capsule().fill(k <= i ? V3C.accent : V3C.ink.opacity(0.15)).frame(width: k == i ? 16 : 6, height: 6) }
            }
            HStack {
                if i < n - 1 { Button("Passer") { t.skip() }.font(.subheadline.weight(.semibold)).foregroundStyle(.secondary) }
                Spacer()
                if i > 0 && i < n - 1 {
                    Button { t.back() } label: { Image(systemName: "chevron.left").font(.system(size: 15, weight: .bold)).frame(width: 40, height: 40) }
                        .buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Circle(), interactive: true).accessibilityLabel("Précédent")
                }
                Button(i == n - 1 ? "C'est parti" : "Suivant") { t.next() }
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 20).frame(height: 40).background(V3C.accent, in: Capsule())
            }
        }
        .padding(18)
        .background(V3C.light ? Color.white : Color(red: 0.13, green: 0.12, blue: 0.15), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(V3C.ink.opacity(0.08), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.4), radius: 24, y: 10)
        .id(i)
        .transition(.scale(scale: 0.92).combined(with: .opacity))
    }
}
