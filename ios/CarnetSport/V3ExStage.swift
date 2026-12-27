import SwiftUI

// MARK: - Bibliothèque d'exercices : le mannequin sur la scène, les exercices dans le panneau qui monte par-dessus

enum V3Gears {
    /// Familles de matériel pour le filtre.
    static let all: [(String, String, [String])] = [
        ("machines", "Machines guidées", ["Machine", "Smith"]), ("poulie", "Poulies", ["Poulie"]),
        ("libres", "Poids libres", ["Haltères", "Barre", "Kettlebell"]), ("corps", "Poids du corps", ["Poids du corps"]), ("elastique", "Élastique", ["Élastique"])]
}

/// Trois positions, comme sur l'accueil : le mannequin en grand, le mannequin et ses exercices, la liste entière.
struct V3ExerciseLibrary<Top: View>: View {
    let d: V3
    let open: (String) -> Void
    /// Le sélecteur de la page Séances, qui reste en haut.
    @ViewBuilder let top: Top
    @StateObject private var body3D = V3Body3D()
    @State private var muscle = "Tous"
    @State private var query = ""
    @State private var picked: V3.LibEx?
    @State private var gear: Set<String> = []
    @State private var covered = false
    @State private var placed = false
    /// Compte les demandes de faire monter les exercices jusqu'au milieu.
    @State private var rise = 0
    @AppStorage("libMine") private var mine = true
    @AppStorage("v3Accent") private var theme = ""
    @ObservedObject var ui = PhoneUI.shared
    private var gearEq: Set<String> { Set(V3Gears.all.filter { gear.contains($0.0) }.flatMap { $0.2 }) }
    @Namespace private var chipNS
    private var muscles: [String] { ["Tous"] + V3.LibEx.muscles.filter { m in d.lib.contains { $0.m == m } } }
    private var list: [V3.LibEx] {
        d.lib.filter { (!mine || $0.ok != false) && (muscle == "Tous" || $0.m == muscle) && (gear.isEmpty || gearEq.contains($0.eq)) && (query.isEmpty || $0.n.localizedCaseInsensitiveContains(query)) }
    }

    /// Les distances de la page. `full` : hauteur du panneau quand le mannequin occupe tout l'écran.
    private struct Room: Equatable {
        let height, bar, full, half, list: CGFloat
        init(_ g: GeometryProxy) {
            height = g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom
            bar = g.safeAreaInsets.top + 56
            full = max(height - g.safeAreaInsets.bottom - 84, bar + 200)
            half = max(full - height * 0.58, 1)
            list = max(full - bar + 12, half + 1)   // glisse un peu sous le sélecteur
        }
    }

    var body: some View {
        GeometryReader { g in
            let r = Room(g)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        ZStack(alignment: .top) {
                            V3BodyTouch(body3D: body3D)
                            // Le haut de chaque tranche est une position d'arrêt.
                            VStack(spacing: 0) {
                                Color.clear.frame(height: r.half).id("full")
                                Color.clear.frame(height: r.list - r.half).id("half")
                                Color.clear.frame(height: r.full - r.list).id("list")
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }.frame(height: r.full)
                        VStack(alignment: .leading, spacing: 14) { V3Grip(); panel }
                            .frame(minHeight: r.height - r.bar, alignment: .top)
                            .modifier(V3Panel(covered: $covered)).zIndex(1)
                    }
                    .background(GeometryReader { c in
                        let y = -c.frame(in: .scrollView).minY
                        Color.clear.onChange(of: y, initial: true) { _, y in fit(r, y) }.onChange(of: r) { _, r in fit(r, y) }
                    })
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(V3StageStops(stops: [0, r.half, r.list]))
                .scrollDismissesKeyboard(.immediately)
                .ignoresSafeArea()
                .opacity(placed ? 1 : 0)
                .onChange(of: r, initial: true) { _, r in
                    // La première mesure peut être vide : on attend la vraie taille de l'écran.
                    guard r.height > 300, !covered || !placed else { return }
                    DispatchQueue.main.async { proxy.scrollTo("half", anchor: .top); placed = true }
                }
                .onChange(of: rise) { _, _ in
                    if body3D.bottom < r.height * 0.3 { withAnimation(V3Motion.pass) { proxy.scrollTo("half", anchor: .top) } }
                }
                .onAppear {
                    ui.command("medialist")
                    body3D.onTap = { m in
                        Haptic.select()
                        choose(m == nil || m == muscle ? "Tous" : m!, turn: false)
                        // En plein écran, choisir un muscle fait monter ses exercices.
                        if muscle != "Tous" { rise += 1 }
                    }
                }
            }
        }
        .background {
            ZStack {
                V3Scene()
                if body3D.failed { BodyPair(muscles: muscle == "Tous" ? [] : [muscle], height: 210).frame(maxHeight: .infinity, alignment: .top).padding(.top, 80) }
                V3BodyCanvas(body3D: body3D).ignoresSafeArea()
            }.accessibilityHidden(true)
        }
        .overlay(alignment: .top) {
            top.padding(.horizontal, 16).padding(.vertical, 6).background {
                LinearGradient(stops: [.init(color: V3C.sheet, location: 0.8), .init(color: V3C.sheet.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: .top).opacity(covered ? 1 : 0).allowsHitTesting(false)
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .onChange(of: theme) { _, _ in glow() }
        .sheet(item: $picked) { e in V3ExerciseSheet(e: e).presentationDragIndicator(.visible) }
    }

    /// Le corps se cadre entre le sélecteur et le panneau ; passé la position du milieu, le panneau le recouvre.
    private func fit(_ r: Room, _ y: CGFloat) {
        body3D.top = r.bar + 4
        body3D.bottom = r.height - (r.full - min(max(y, 0), r.half)) + 14
    }
    private func glow() { body3D.light(muscle == "Tous" ? [:] : [muscle: V3C.palette.muscle]) }
    private func choose(_ m: String, turn: Bool) {
        withAnimation(V3Motion.pass) { muscle = m }
        glow()
        if turn { body3D.face(m) }
    }

    @ViewBuilder private var panel: some View {
            VStack(alignment: .leading, spacing: 2) {
                Text(muscle == "Tous" ? "Tous les muscles" : muscle).font(.title2.weight(.bold)).foregroundStyle(V3C.ink).contentTransition(.opacity).accessibilityAddTraits(.isHeader)
                Text("\(list.count) exercice\(list.count > 1 ? "s" : "")").font(.subheadline).foregroundStyle(.secondary).contentTransition(.numericText())
            }
            V3Hint(key: "mannequin", title: "Touche un muscle", text: "Il s'allume et ses exercices s'affichent ici. Glisse sur le côté pour tourner le mannequin, et tire ce panneau vers le bas pour le voir en grand.")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(muscles, id: \.self) { m in
                        Button { Haptic.select(); choose(m, turn: true) } label: {
                            Text(m).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36).foregroundStyle(m == muscle ? Color.white : V3C.ink)
                                .background {
                                    if m == muscle { Capsule().fill(V3C.accent).matchedGeometryEffect(id: "chip", in: chipNS) }
                                    else { Capsule().fill(V3C.fill) }
                                }
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Rechercher un exercice", text: $query).textInputAutocapitalization(.never)
                }.padding(.horizontal, 14).frame(height: 44).v3Glass(Capsule())
                Menu {
                    Section("Matériel") {
                        ForEach(V3Gears.all, id: \.0) { g in
                            Button {
                                withAnimation(V3Motion.pass) { if gear.contains(g.0) { gear.remove(g.0) } else { gear.insert(g.0) } }
                            } label: { if gear.contains(g.0) { Label(g.1, systemImage: "checkmark") } else { Text(g.1) } }
                        }
                    }
                    if !gear.isEmpty { Button("Tout le matériel", role: .destructive) { withAnimation(V3Motion.pass) { gear = [] } } }
                } label: {
                    Image(systemName: gear.isEmpty ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill").font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(gear.isEmpty ? V3C.ink : V3C.accent).frame(width: 44, height: 44).v3Glass(Circle(), interactive: true)
                        .overlay(alignment: .topTrailing) {
                            if !gear.isEmpty { Text("\(gear.count)").font(.caption2.weight(.heavy)).foregroundStyle(.white).frame(width: 18, height: 18).background(V3C.accent, in: Circle()).offset(x: 4, y: -4) }
                        }
                }.menuActionDismissBehavior(.disabled)
            }
            HStack(spacing: 8) {
                if d.lib.contains(where: { $0.ok == false }) { V3SalleChip(on: $mine) }
                NavigationLink(value: V3Route.salle) {
                    Label("Mon matériel", systemImage: "mappin.and.ellipse").font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(height: 34).foregroundStyle(V3C.ink).background(V3C.fill, in: Capsule())
                }.buttonStyle(.plain)
            }
            if !gear.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(V3Gears.all.filter { gear.contains($0.0) }, id: \.0) { g in
                            Button { withAnimation(V3Motion.pass) { _ = gear.remove(g.0) } } label: {
                                HStack(spacing: 4) { Text(g.1); Image(systemName: "xmark").font(.caption2.weight(.bold)) }
                                    .font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(height: 30).foregroundStyle(V3C.accentSoft).background(V3C.accent.opacity(0.16), in: Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                }.transition(.opacity.combined(with: .move(edge: .top)))
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(list) { e in
                    Button { Haptic.select(); picked = e } label: { V3ExCard(e: e) }
                        .buttonStyle(V3PressStyle())
                        .transition(.asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .scale(scale: 0.85).combined(with: .opacity)))
                }
            }
    }
}

/// Le défilement s'arrête sur les trois positions, puis redevient libre dans la liste.
struct V3StageStops: ScrollTargetBehavior {
    let stops: [CGFloat]
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let y = target.rect.minY
        guard let end = stops.last, y < end, let s = stops.min(by: { abs($0 - y) < abs($1 - y) }) else { return }
        target.rect.origin.y = s
    }
}
