import SwiftUI
import Charts
import AVFoundation
import ImageIO

/// Mode salle natif. Chaque action est envoyée à la vue web (même logique, mêmes données) ;
/// « Mode complet » ouvre le mode salle web pour la fiche ⓘ, les techniques et l'ajout d'exercices.
struct V3Workout: View {
    let w: V3.Workout
    let full: () -> Void
    @Binding var pull: CGFloat
    @ObservedObject var ui = PhoneUI.shared
    @ObservedObject var store = V3Store.shared
    @ObservedObject var choice = V3DemoChoice.shared
    /// Démonstration en grand, ou en vignette à côté du nom (le choix est retenu).
    @AppStorage("demoBig") private var demoBig = false
    @Namespace private var glass
    @State private var editing: Int?
    @State private var plan = false
    @State private var ending = false
    @State private var note = false
    @State private var noteText = ""
    @State private var fiche = false
    @State private var help = false
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var ai = CoachAI.shared
    @State private var chat = false
    private var tip: CoachTip? { pro.unlocked ? w.coach : nil }

    private var current: Int? { w.sets.firstIndex { !$0.ok } }
    private var resting: Bool { ui.session.isResting }
    private var isLast: Bool { w.index >= w.total - 1 }

    func act(_ op: String, row: Int? = nil, kg: String? = nil, reps: String? = nil, value: String = "") {
        var extra: [String: Any] = ["id": w.id, "index": w.index, "name": w.ex.n]
        if let row { extra["row"] = row }
        if let kg { extra["kg"] = kg.replacingOccurrences(of: ",", with: ".") }
        if let reps { extra["reps"] = reps }
        switch op {
        case "gnext", "gprev": Haptic.select()
        case "undo", "delset", "stoprest": Haptic.hit(.light)
        case "abort": Haptic.note(.warning); V3Stage.loads = []
        default: break
        }
        ui.command(op, value, extra: extra)
    }
    func validate(_ i: Int) {
        let s = w.sets[i]
        // Un petit coup par série ; la réussite est gardée pour la plaque qui se pose.
        if w.sets.filter({ !$0.ok }).count <= 1 { Haptic.note(.success) } else { Haptic.hit(.medium) }
        act("validate", row: i, kg: s.kg.isEmpty ? "0" : s.kg, reps: s.r.isEmpty ? (w.ex.reps.split(separator: "-").first.map(String.init) ?? "10") : s.r)
    }

    var body: some View {
        ZStack {
            V3Background()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // La toucher ouvre la liste des exercices.
                    Button { Haptic.select(); plan = true } label: {
                        V3Barbell(loads: w.loads, current: w.index, height: 42, sets: w.plan.map(\.count)).frame(height: 48).contentShape(Rectangle())
                    }.buttonStyle(V3PressStyle()).accessibilityHint("Ouvre la liste des exercices")
                    if demoBig { media.transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .topTrailing))) }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(w.ex.n).font(.title.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                                Text("\(w.sets.count) séries\(w.ex.reps.isEmpty ? "" : " × \(w.ex.reps)") · repos \(restText(w.ex.rest))")
                                    .font(.subheadline).foregroundStyle(.secondary)
                                if !w.previous.isEmpty {
                                    Text("La dernière fois\(lastDateText) : \(w.previous)").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer(minLength: 0)
                            if !demoBig { thumb }
                        }
                        if !w.ex.superset.isEmpty || !w.ex.tech.isEmpty || !w.ex.hint.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    if !w.ex.superset.isEmpty { chip("Superset · \(w.ex.superset)", hot: true) }
                                    ForEach(w.ex.tech, id: \.self) { chip($0, hot: true) }
                                    if !w.ex.hint.isEmpty { chip(w.ex.hint, hot: false) }
                                }
                            }.padding(.top, 6)
                        }
                    }
                    sets
                    lastTime
                    if !resting, let t = tip {
                        CoachTipCard(tip: t).transition(.opacity.combined(with: .move(edge: .bottom)))
                        V3Hint(key: "phrase", title: "Il ne parle que si c'est utile", text: "Un record, une charge à ajuster, un repos trop court. Ça marche même sans réseau.")
                    }
                    if pro.unlocked && ai.open {
                        V3Hint(key: "seance", title: "Ton coach est avec toi", text: "Fatigué, pressé, un exercice qui te gêne ? Demande-lui en pleine séance : il voit ce que tu viens de faire.", down: true)
                        Button { V3Hints.shared.done("seance"); chat = true } label: { HStack(spacing: 8) { Image(systemName: "bubble.left.and.text.bubble.right"); Text("Demander au coach"); V3ProStar(size: 13) }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft) }
                            .buttonStyle(.plain).padding(.horizontal, 4)
                    }
                    Button { noteText = w.note; note = true } label: {
                        Label(w.note.isEmpty ? "Ajouter une note" : w.note, systemImage: "note.text").font(.subheadline)
                            .foregroundStyle(.secondary).lineLimit(2)
                    }.buttonStyle(.plain).padding(.horizontal, 4)
                }
                .padding(.horizontal, 16).padding(.top, 84).padding(.bottom, resting ? 270 : 170)
            }
            .scrollIndicators(.hidden)
            .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { g in
                guard abs(g.translation.width) > abs(g.translation.height) * 1.6 else { return }
                act(g.translation.width < 0 ? "gnext" : "gprev")
            })
            VStack { topBar; Spacer(); bottomBar }
        }
        .foregroundStyle(V3C.ink)
        .animation(V3Motion.pass, value: resting)
        .animation(V3Motion.pass, value: w.index)
        .animation(V3Motion.touch, value: w.sets)
        .onChange(of: w.loads, initial: true) { _, l in V3Stage.loads = l }
        .sheet(item: Binding(get: { editing.map { EditTarget(row: $0) } }, set: { editing = $0?.row })) { t in
            V3SetEditor(w: w, row: t.row, act: { op, kg, reps in act(op, row: t.row, kg: kg, reps: reps) }, typeTap: { act("stype", row: t.row) })
                .presentationDetents([.medium]).presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $fiche) { V3Fiche(w: w, saveGuide: { act("guide", value: $0) }, full: { fiche = false; full() }).presentationDetents([.large]).presentationDragIndicator(.visible) }
        .sheet(isPresented: $plan) { V3Plan(w: w, go: { i in Haptic.select(); plan = false; ui.command("goex", String(i)) }, full: { plan = false; full() },
                   act: { act($0) }, tech: { ui.command("tech2", $0) }, addEx: { ui.command("addex2", $0) }) .presentationDetents([.medium, .large]) }
        .sheet(isPresented: $chat) { V3CoachChat(on: "workout") }
        .task { if pro.unlocked { await ai.load() } }
        .sheet(isPresented: $note) {
            NavigationStack {
                TextEditor(text: $noteText).padding().scrollContentBackground(.hidden)
                    .navigationTitle("Note de séance").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { note = false; act("note", value: noteText) } } }
            }.presentationDetents([.medium])
        }
        .confirmationDialog("Terminer la séance ?", isPresented: $ending, titleVisibility: .visible) {
            Button("Terminer et enregistrer") { act("finish") }
            Button("Abandonner sans enregistrer", role: .destructive) { act("abort") }
            Button("Continuer", role: .cancel) {}
        }
    }

    struct EditTarget: Identifiable { let row: Int; var id: Int { row } }

    /// Numéro affiché d'une série (les échauffements ne comptent pas).
    func number(_ i: Int) -> Int { w.sets.prefix(i).filter { $0.t != "e" }.count + 1 }
    func restText(_ s: Int) -> String { s >= 60 ? "\(s / 60) min\(s % 60 > 0 ? " \(s % 60)" : "")" : "\(s) s" }
    func chip(_ t: String, hot: Bool) -> some View {
        Text(t).font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 5)
            .foregroundStyle(hot ? V3C.accentSoft : .secondary)
            .background((hot ? V3C.accent.opacity(0.18) : V3C.ink.opacity(0.08)), in: Capsule())
    }

    /// Tirer le haut vers le bas réduit la séance ; relâcher trop tôt la remet en place.
    private var minimize: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { g in pull = max(0, g.translation.height) }
            .onEnded { g in
                let leave = g.translation.height > 140 || g.predictedEndTranslation.height > 380
                if leave { Haptic.hit(.light); ui.command("view", "home") }
                withAnimation(V3Motion.pass) { pull = 0 }
            }
    }

    var topBar: some View {
        VStack(spacing: 8) {
            Capsule().fill(V3C.ink.opacity(0.35)).frame(width: 36, height: 5).accessibilityHidden(true)
            controls
        }.padding(.top, 2).contentShape(Rectangle()).gesture(minimize)
    }
    private var controls: some View {
        V3GlassGroup { HStack {
            V3RoundButton(symbol: "chevron.down") { Haptic.hit(.light); ui.command("view", "home") }.accessibilityLabel("Réduire la séance")
            Spacer()
            VStack(spacing: 0) {
                Text(Date(timeIntervalSince1970: w.start / 1000), style: .timer)
                    .font(.system(size: 22, weight: .bold, design: .rounded)).monospacedDigit()
                HStack(spacing: 4) {
                    Text("\(w.name) · \(w.index + 1)/\(w.total)")
                    if let bpm = ui.dashboard?.bpm, bpm > 0 { Image(systemName: "heart.fill").foregroundStyle(.red); Text("\(bpm)").monospacedDigit() }
                }.font(.footnote.weight(.medium)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            V3RoundButton(symbol: "list.bullet") { plan = true }
            Button { ending = true } label: { Text("Terminer").font(.callout.weight(.semibold)).padding(.horizontal, 16).frame(height: 44) }
                .buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
        } }.padding(.horizontal, 16)
    }

    @ViewBuilder private func demo(_ body: CGFloat) -> some View {
        if choice.drawn(w.ex.id) { ExoDemo(id: w.ex.id, light: V3C.light).padding(body > 100 ? 8 : 2) }
        else if let url = store.videos[w.ex.id] { LoopingVideo(url: url) }
        else if let img = store.media[w.ex.id] { AnimatedImage(image: img, data: store.animData[w.ex.id]) }
        else { BodyPair(muscles: w.ex.muscles, height: body) }
    }
    /// La démonstration en vignette : toucher l'agrandit.
    var thumb: some View {
        Button { Haptic.select(); withAnimation(V3Motion.pass) { demoBig = true } } label: {
            demo(62).frame(width: 76, height: 76).background(V3C.card).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }.buttonStyle(V3PressStyle()).accessibilityLabel("Agrandir la démonstration")
            .onAppear { store.ask(w.ex.id) }
            .onChange(of: w.ex.id) { _, id in store.ask(id) }
    }

    var media: some View {
        ZStack(alignment: .bottomTrailing) {
            demo(170).frame(maxWidth: .infinity).frame(height: 220).clipped()
            V3RoundButton(symbol: "arrow.down.right.and.arrow.up.left", tint: V3C.ink) { Haptic.select(); withAnimation(V3Motion.pass) { demoBig = false } }
                .padding(10).accessibilityLabel("Réduire la démonstration")
        }
        .background(V3C.card).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onAppear { store.ask(w.ex.id) }
        .onChange(of: w.ex.id) { _, id in store.ask(id) }
    }

    /// « La dernière fois », la progression conseillée et l'aide pour trouver ses charges.
    var lastTime: some View {
        VStack(alignment: .leading, spacing: 8) {
            if w.deload == true { Label("Semaine de décharge : charges à 60 %, une série en moins.", systemImage: "leaf").font(.callout).foregroundStyle(.cyan) }
            Button { fiche = true } label: {
                Label("Fiche de l'exercice", systemImage: "info.circle").font(.subheadline.weight(.semibold)).frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).foregroundStyle(V3C.accentSoft)
            if !w.ex.hint.isEmpty { Label(w.ex.hint, systemImage: "arrow.up").font(.callout.weight(.semibold)).foregroundStyle(V3C.accentSoft) }
            if let st = w.stag, !st.isEmpty { Label(st, systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(.yellow) }
            Button { withAnimation(V3Motion.touch) { help.toggle() } } label: {
                Label("Aide pour trouver mes charges", systemImage: "arrow.left.and.right").font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).foregroundStyle(V3C.accentSoft)
            if help {
                Group {
                    if let r = w.rec {
                        Text("Ton record : **\(Fmt.num(r.kg)) kg × \(r.r)** (1RM estimé \(Fmt.num(r.e1)) kg). Pour \(w.target ?? 10) répétitions, vise environ **\(Fmt.num(w.sug ?? 0)) kg**. Si toutes les séries passent facilement, ajoute 2,5 kg la prochaine fois.")
                    } else {
                        Text("Pas encore d'historique ici. Fais une première série légère de \(w.target ?? 10) reps : si elle est facile, ajoute 5 kg ; si tu finis à 1 ou 2 reps de l'échec, c'est la bonne charge.")
                    }
                }.font(.callout).foregroundStyle(V3C.ink.opacity(0.9)).transition(.opacity.combined(with: .move(edge: .top)))
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22)
    }
    var lastDateText: String {
        guard let t = w.lastDate, t > 0 else { return "" }
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "d MMM"
        return " (\(f.string(from: Date(timeIntervalSince1970: t / 1000))))"
    }

    var sets: some View {
        VStack(spacing: 0) {
            ForEach(Array(w.sets.enumerated()), id: \.offset) { i, s in
                if i > 0 { V3Divider() }
                setRow(i, s)
                    .contextMenu {
                        Button { act("stype", row: i) } label: { Label("Changer le type (normale, échauff., dégressive, échec)", systemImage: "arrow.triangle.2.circlepath") }
                        if s.ok { Button { act("undo", row: i) } label: { Label("Annuler la validation", systemImage: "arrow.uturn.backward") } }
                        if w.sets.count > 1 { Button(role: .destructive) { act("delset", row: i) } label: { Label("Supprimer la série", systemImage: "trash") } }
                    }
                if s.t == "d" && !s.drops.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.turn.down.right").foregroundStyle(V3C.accentSoft)
                        Text(s.drops.map { "\(Fmt.kg($0.kg)) × \($0.r.isEmpty ? "max" : $0.r)" }.joined(separator: "  ↘  "))
                    }.font(.footnote.weight(.medium)).foregroundStyle(.secondary).padding(.leading, 52).padding(.bottom, 10)
                }
            }
            V3Divider()
            Button { Haptic.hit(.light); act("addset") } label: {
                Label("Ajouter une série", systemImage: "plus").font(.body).foregroundStyle(V3C.accentSoft)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).frame(height: 50)
            }.buttonStyle(.plain)
        }.v3Card()
    }

    func setRow(_ i: Int, _ s: V3.SetRow) -> some View {
        let cur = i == current
        let label: String = s.t == "e" ? "É" : s.t == "d" ? "D" : s.t == "f" ? "F" : "\(number(i))"
        return HStack(spacing: 12) {
            Text(label).v3Rounded(15).frame(width: 24)
                .foregroundStyle(s.t == "e" ? Color.cyan : s.t == "d" ? V3C.accentSoft : s.t == "f" ? Color.pink : .secondary)
            Button { editing = i } label: {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(s.kg.isEmpty ? "—" : Fmt.kg(s.kg)).v3Rounded(24).contentTransition(.numericText())
                    Text(" kg").font(.subheadline).foregroundStyle(.secondary)
                    Text("  ×  ").font(.headline).foregroundStyle(.secondary)
                    Text(s.r.isEmpty ? "—" : s.r).v3Rounded(24).contentTransition(.numericText())
                    Text(" rép.").font(.subheadline).foregroundStyle(.secondary)
                    if s.pr { Text("  PR").font(.caption.weight(.heavy)).foregroundStyle(V3C.accent) }
                    Spacer(minLength: 8)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button {
                if s.ok { act("undo", row: i) } else { validate(i) }
            } label: {
                ZStack {
                    if s.ok { Group { Circle().fill(V3C.green); Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy)).foregroundStyle(.black) }.transition(.scale(scale: 0.4).combined(with: .opacity)) }
                    else { Circle().stroke(cur ? V3C.accent : Color(white: 0.28), lineWidth: 2) }
                }.frame(width: 32, height: 32).frame(width: 44, height: 44).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle())
            .accessibilityLabel(s.ok ? "Série validée, toucher pour annuler" : "Valider la série")
        }
        .padding(.horizontal, 16).frame(minHeight: 56)
        .background(cur ? V3C.accent.opacity(0.12) : .clear)
        .opacity(!s.ok && !cur ? 0.6 : 1)
    }

    var bottomBar: some View {
        V3GlassGroup { VStack(spacing: 8) {
            if resting, let t = tip { CoachTipCard(tip: t).transition(.opacity) }
            if !resting && !w.next.isEmpty {
                Button { act("gnext") } label: {
                    HStack(spacing: 8) {
                        Text("Ensuite").foregroundStyle(.secondary)
                        Text(w.next).fontWeight(.semibold).lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }.font(.subheadline).padding(.horizontal, 16).frame(height: 44)
                }.buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
            }
            if resting {
                V3RestPanel(w: w, act: { act($0) }).v3GlassID("main", glass).transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .bottom)))
            } else if let c = current {
                Button { validate(c) } label: {
                    Text(w.sets[c].t == "d" ? "Valider la dégressive" : w.sets[c].t == "e" ? "Valider l'échauffement" : "Valider la série \(number(c))")
                }.buttonStyle(V3PrimaryStyle(height: 58)).v3GlassID("main", glass)
            } else if !isLast {
                Button { act("gnext") } label: { Label("Exercice suivant", systemImage: "arrow.right") }.buttonStyle(V3PrimaryStyle(height: 58))
            } else {
                Button { ending = true } label: { Label("Terminer la séance", systemImage: "flag.checkered") }.buttonStyle(V3PrimaryStyle(height: 58))
            }
        } }.padding(.horizontal, 14).padding(.bottom, 8)
    }
}

/// Repos : un panneau sort du bouton, les séries restent visibles et modifiables au-dessus.
struct V3RestPanel: View {
    let w: V3.Workout
    let act: (String) -> Void
    @ObservedObject var ui = PhoneUI.shared
    private var next: (String, String)? {
        if let s = w.sets.first(where: { !$0.ok }) { return ("Ensuite", "\(Fmt.kg(s.kg)) kg × \(s.r)") }
        return w.next.isEmpty ? nil : ("Ensuite", w.next)
    }
    var body: some View {
        VStack(spacing: 12) {
            TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                let left = max(0, (ui.session.restEndDate ?? ctx.date).timeIntervalSince(ctx.date))
                let total = max(1, ui.session.restTotal ?? 1), s = Int(left)
                VStack(spacing: 8) {
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: -2) {
                            Text("Repos").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                            Text(String(format: "%d:%02d", s / 60, s % 60)).tracking(-1.5).v3Rounded(60, .bold)
                                .contentTransition(.numericText(countsDown: true)).animation(V3Motion.touch, value: s)
                                .accessibilityLabel("Repos, encore \(s) secondes")
                        }
                        Spacer(minLength: 12)
                        if let n = next {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(n.0).font(.subheadline).foregroundStyle(.secondary)
                                Text(n.1).font(.title3.weight(.semibold)).lineLimit(2).multilineTextAlignment(.trailing).minimumScaleFactor(0.8)
                            }.padding(.bottom, 10)
                        }
                    }
                    GeometryReader { g in
                        Capsule().fill(V3C.track).overlay(alignment: .leading) {
                            Capsule().fill(V3C.accentSoft).frame(width: g.size.width * min(1, left / total)).animation(.linear(duration: 0.25), value: left)
                        }
                    }.frame(height: 6).accessibilityHidden(true)
                }
            }
            // Boutons pleins : jamais de verre posé sur du verre.
            HStack(spacing: 10) {
                Button { Haptic.hit(.light); act("plus15") } label: { Text("+15 s").font(.headline).frame(width: 96, height: 50).background(V3C.ink.opacity(0.14), in: Capsule()).contentShape(Capsule()) }
                Button { act("stoprest") } label: { Text("Passer le repos").font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 50).background(V3C.accentGradient, in: Capsule()).contentShape(Capsule()) }
            }.buttonStyle(V3PressStyle())
        }
        .padding(18).foregroundStyle(V3C.ink)
        .v3Glass(RoundedRectangle(cornerRadius: 32, style: .continuous))
        // 3, 2, 1, puis c'est reparti. Tout s'annule si on passe le repos ou si on ajoute 15 s.
        .task(id: ui.session.restEnd) {
            guard let end = ui.session.restEndDate else { return }
            for (left, last) in [(3.0, false), (2.0, false), (1.0, false), (0.06, true)] {
                let wait = end.timeIntervalSinceNow - left
                if wait < -0.4 { continue }
                if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
                if Task.isCancelled { return }
                if last { Haptic.note(.success) } else { Haptic.hit(.light) }
            }
            // Le repos se finit tout seul : on redessine l'écran pour que le panneau redevienne le bouton.
            try? await Task.sleep(nanoseconds: 120_000_000)
            if !Task.isCancelled { ui.objectWillChange.send() }
        }
    }
}

/// Saisie d'une série : molettes (pas de 2,5 kg, rép. de 1 en 1) et type de série.
struct V3SetEditor: View {
    let w: V3.Workout
    let row: Int
    let act: (String, String, String) -> Void
    let typeTap: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var kg: Double = 0
    @State private var reps: Int = 10
    @AppStorage("kgStep") private var step = 2.5

    private var set: V3.SetRow { w.sets[min(row, w.sets.count - 1)] }
    private var kgValues: [Double] {
        var v = Array(stride(from: 0.0, through: 300.0, by: step))
        if !v.contains(kg) { v.append(kg); v.sort() }
        return v
    }
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                V3RoundButton(symbol: "xmark", size: 40) { dismiss() }
                Spacer()
                VStack(spacing: 0) {
                    Text(set.ok ? "Corriger la série" : "Série \(row + 1)").font(.headline)
                    if !w.previous.isEmpty { Text("Dernière fois : \(w.previous)").font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer()
                Button {
                    Haptic.note(.success)
                    act(set.ok ? "edit" : "validate", Fmt.num(kg, 2).replacingOccurrences(of: ",", with: "."), String(reps)); dismiss()
                } label: { Image(systemName: "checkmark").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).frame(width: 40, height: 40).background(V3C.accent, in: Circle()) }
                .buttonStyle(V3PressStyle())
            }
            Button { Haptic.select(); typeTap() } label: {
                HStack {
                    Text("Type").foregroundStyle(.secondary)
                    Spacer()
                    Text(["": "Normale", "e": "Échauffement", "d": "Dégressive", "f": "Échec"][set.t] ?? "Normale").fontWeight(.semibold)
                    Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(V3C.accentSoft)
                }.padding(.horizontal, 16).frame(height: 44)
            }.buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
            HStack(spacing: 0) {
                Picker("Charge", selection: $kg) {
                    ForEach(kgValues, id: \.self) { v in Text("\(Fmt.num(v, 2)) kg").v3Rounded(22).tag(v) }
                }.pickerStyle(.wheel)
                Picker("Répétitions", selection: $reps) {
                    ForEach(1...60, id: \.self) { v in Text("\(v) rép.").v3Rounded(22).tag(v) }
                }.pickerStyle(.wheel)
            }.frame(height: 170)
            Button { Haptic.select(); step = step == 2.5 ? 5 : (step == 5 ? 1 : 2.5) } label: {
                Text("Pas de la charge : \(Fmt.num(step)) kg").font(.footnote).foregroundStyle(.secondary)
            }.buttonStyle(.plain)
        }
        .padding(20)
        .onAppear {
            kg = Double(set.kg.replacingOccurrences(of: ",", with: ".")) ?? 0
            reps = Int(set.r) ?? (Int(w.ex.reps.split(separator: "-").first ?? "10") ?? 10)
            UISelectionFeedbackGenerator().prepare()
        }
        .onChange(of: kg) { _, _ in Haptic.select() }
        .onChange(of: reps) { _, _ in Haptic.select() }
        .preferredColorScheme(V3C.scheme)
    }
}

/// Plan de la séance : tous les exercices, avancement, aller directement à l'un d'eux.
struct V3Plan: View {
    let w: V3.Workout
    let go: (Int) -> Void
    let full: () -> Void
    var act: (String) -> Void = { _ in }
    var tech: (String) -> Void = { _ in }
    var addEx: (String) -> Void = { _ in }
    @State private var adding = false
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(w.plan.enumerated()), id: \.offset) { i, p in
                        Button { go(i) } label: {
                            HStack(spacing: 12) {
                                Circle().fill(p.done >= p.count && p.count > 0 ? V3C.green : i == w.index ? V3C.accent : Color(white: 0.3)).frame(width: 10, height: 10)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text((p.ss ? "Superset · " : "") + p.n).foregroundStyle(V3C.ink)
                                    Text("\(p.done) / \(p.count) séries").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } footer: { Text("Touche un exercice pour y aller.") }
                Section("Exercice en cours") {
                    Button { adding = true } label: { Label("Ajouter un exercice", systemImage: "plus") }
                    if w.index < w.total - 1 {
                        Button { act("superset") } label: { Label(w.ex.superset.isEmpty ? "Superset avec le suivant" : "Défaire le superset", systemImage: "link") }
                    }
                }
                Section("Techniques") {
                    ForEach(["Dégressive", "Partielles", "Tempo", "Unilatéral", "Forcées", "Négatives", "Explosives", "Pause", "Rest-pause", "Isométrie"], id: \.self) { t in
                        Button { Haptic.select(); tech(t) } label: {
                            HStack { Text(t).foregroundStyle(V3C.ink); Spacer(); if w.ex.tech.contains(t) { Image(systemName: "checkmark").foregroundStyle(V3C.accent) } }
                        }
                    }
                }
                Section { Button { full() } label: { Label("Mode complet (photos, options…)", systemImage: "slider.horizontal.3") } }
            }
            .navigationTitle(w.name).navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $adding) { if let d = V3Store.shared.data { V3ExercisePicker(d: d) { e in addEx(e.id) } } }
        }.preferredColorScheme(V3C.scheme)
    }
}


/// Fiche ⓘ de l'exercice : muscles, exécution, mes réglages machine, historique et record.
struct V3Fiche: View {
    let w: V3.Workout
    let saveGuide: (String) -> Void
    let full: () -> Void
    @State private var guide = ""
    @Environment(\.dismiss) private var dismiss
    private var steps: [String] {
        (w.tip ?? "").replacingOccurrences(of: "! ", with: "!|").replacingOccurrences(of: ". ", with: ".|")
            .split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(w.ex.n).font(.title.weight(.heavy))
                    HStack(spacing: 18) {
                        BodyPair(muscles: w.ex.muscles, height: 130)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("**Principal** · \(w.ex.muscles.first ?? "—")")
                            if let e = w.equip, !e.isEmpty { Text("**Matériel** · \(e)") }
                            Text("**Séries** · \(w.sets.count) × \(w.ex.reps)")
                            Text("**Repos** · \(w.ex.rest) s")
                        }.font(.subheadline)
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                    if !steps.isEmpty {
                        V3Header("Exécution")
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(steps.enumerated()), id: \.offset) { i, t in
                                HStack(alignment: .top, spacing: 10) { Text("\(i + 1)").v3Rounded(15, .bold).foregroundStyle(V3C.accent); Text(t) }
                            }
                        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                    }
                    V3Header("Mes réglages")
                    TextField("Ex. siège cran 4, poulie tout en haut, corde", text: $guide, axis: .vertical)
                        .lineLimit(2...4).padding(14).v3Card(18)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Mon historique").font(.headline)
                            Spacer()
                            if let r = w.rec { Text("Record \(Fmt.num(r.kg)) × \(r.r)").v3Rounded(15).foregroundStyle(V3C.accentSoft) }
                        }
                        if let h = w.hist, h.count > 1 {
                            Chart(Array(h.enumerated()), id: \.offset) { i, v in
                                LineMark(x: .value("Séance", i), y: .value("kg", v)).foregroundStyle(V3C.accent)
                                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round)).interpolationMethod(.monotone)
                                PointMark(x: .value("Séance", i), y: .value("kg", v)).foregroundStyle(V3C.accent).symbolSize(24)
                            }.chartYScale(domain: .automatic(includesZero: false)).chartXAxis(.hidden).frame(height: 90)
                        } else { Text("La courbe apparaît après deux séances.").font(.footnote).foregroundStyle(.secondary) }
                        if let r = w.rec { Text("1RM estimé : \(Fmt.num(r.e1)) kg").font(.footnote).foregroundStyle(.secondary) }
                    }.padding(16).v3Card()
                    Button(action: full) {
                        Label("Photos, vidéos, techniques et options", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity).frame(height: 48)
                    }.buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
                }.padding(16)
            }
            .background(V3Background())
            .navigationTitle("Fiche de l'exercice").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
        .preferredColorScheme(V3C.scheme)
        .onAppear { guide = w.guide ?? "" }
        .onDisappear { if guide != (w.guide ?? "") { saveGuide(guide) } }
    }
}

/// Image (GIF animé compris) : SwiftUI n'anime pas les UIImage animées, UIImageView si.
/// GIF animé lu par ImageIO à la vitesse d'origine (comme un navigateur), sinon image fixe.
struct AnimatedImage: UIViewRepresentable {
    let image: UIImage
    var data: Data? = nil
    final class Token { var stop = false }
    final class Coord { var token: Token?; var count = -1 }
    func makeCoordinator() -> Coord { Coord() }
    func makeUIView(context: Context) -> UIImageView {
        let v = UIImageView(); v.contentMode = .scaleAspectFill; v.clipsToBounds = true
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        v.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return v
    }
    func updateUIView(_ v: UIImageView, context: Context) {
        let c = context.coordinator
        if let data {
            guard c.count != data.count else { return }
            c.token?.stop = true
            let t = Token(); c.token = t; c.count = data.count
            v.stopAnimating(); v.image = image.images?.first ?? image
            CGAnimateImageDataWithBlock(data as CFData, nil) { [weak v] _, cg, stop in
                if t.stop || v == nil { stop.pointee = true; return }
                v?.image = UIImage(cgImage: cg)
            }
        } else if v.image !== image { c.token?.stop = true; c.count = -1; v.image = image; v.startAnimating() }
    }
    static func dismantleUIView(_ v: UIImageView, coordinator: Coord) { coordinator.token?.stop = true }
}

struct LoopingVideo: UIViewRepresentable {
    let url: URL
    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var looper: AVPlayerLooper?
        let player = AVQueuePlayer()
    }
    func makeUIView(context: Context) -> PlayerView {
        let v = PlayerView()
        (v.layer as? AVPlayerLayer)?.player = v.player
        (v.layer as? AVPlayerLayer)?.videoGravity = .resizeAspectFill
        v.player.isMuted = true
        v.looper = AVPlayerLooper(player: v.player, templateItem: AVPlayerItem(url: url))
        v.player.play()
        return v
    }
    func updateUIView(_ v: PlayerView, context: Context) {}
}
