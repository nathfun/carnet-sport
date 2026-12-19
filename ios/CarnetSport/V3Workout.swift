import SwiftUI

/// Mode salle natif. Chaque action est envoyée à la vue web (même logique, mêmes données) ;
/// « Mode complet » ouvre le mode salle web pour la fiche ⓘ, les techniques et l'ajout d'exercices.
struct V3Workout: View {
    let w: V3.Workout
    let full: () -> Void
    @ObservedObject var ui = PhoneUI.shared
    @ObservedObject var store = V3Store.shared
    @State private var editing: Int?
    @State private var plan = false
    @State private var ending = false
    @State private var note = false
    @State private var noteText = ""

    private var current: Int? { w.sets.firstIndex { !$0.ok } }
    private var allDone: Bool { current == nil }
    private var isLast: Bool { w.index >= w.total - 1 }

    func act(_ op: String, row: Int? = nil, kg: String? = nil, reps: String? = nil, value: String = "") {
        var extra: [String: Any] = ["id": w.id, "index": w.index, "name": w.ex.n]
        if let row { extra["row"] = row }
        if let kg { extra["kg"] = kg.replacingOccurrences(of: ",", with: ".") }
        if let reps { extra["reps"] = reps }
        ui.command(op, value, extra: extra)
    }
    func validate(_ i: Int) {
        let s = w.sets[i]
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        act("validate", row: i, kg: s.kg.isEmpty ? "0" : s.kg, reps: s.r.isEmpty ? (w.ex.reps.split(separator: "-").first.map(String.init) ?? "10") : s.r)
    }

    var body: some View {
        ZStack {
            V3Background()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    media
                    VStack(alignment: .leading, spacing: 4) {
                        Text(w.ex.n).font(.system(size: 28, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                        Text("\(w.sets.count) séries\(w.ex.reps.isEmpty ? "" : " × \(w.ex.reps)") · repos \(restText(w.ex.rest))")
                            .font(.subheadline).foregroundStyle(.secondary)
                        if !w.ex.superset.isEmpty || !w.ex.tech.isEmpty || !w.ex.hint.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    if !w.ex.superset.isEmpty { chip("Superset · \(w.ex.superset)", hot: true) }
                                    ForEach(w.ex.tech, id: \.self) { chip("ϟ \($0)", hot: true) }
                                    if !w.ex.hint.isEmpty { chip(w.ex.hint, hot: false) }
                                }
                            }.padding(.top, 6)
                        }
                    }
                    sets
                    if !w.previous.isEmpty {
                        Text("Dernière fois : \(w.previous)").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
                    }
                    Button { noteText = w.note; note = true } label: {
                        Label(w.note.isEmpty ? "Ajouter une note" : w.note, systemImage: "note.text").font(.subheadline)
                            .foregroundStyle(.secondary).lineLimit(2)
                    }.buttonStyle(.plain).padding(.horizontal, 4)
                }
                .padding(.horizontal, 16).padding(.top, 70).padding(.bottom, 170)
            }
            .scrollIndicators(.hidden)
            .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { g in
                guard abs(g.translation.width) > abs(g.translation.height) * 1.6 else { return }
                UISelectionFeedbackGenerator().selectionChanged()
                act(g.translation.width < 0 ? "gnext" : "gprev")
            })
            VStack { topBar; Spacer(); bottomBar }
            if ui.session.isResting { V3Rest(w: w, act: { act($0) }).transition(.opacity.combined(with: .scale(scale: 0.96))) }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: ui.session.isResting)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: w.index)
        .sheet(item: Binding(get: { editing.map { EditTarget(row: $0) } }, set: { editing = $0?.row })) { t in
            V3SetEditor(w: w, row: t.row, act: { op, kg, reps in act(op, row: t.row, kg: kg, reps: reps) }, typeTap: { act("stype", row: t.row) })
                .presentationDetents([.medium]).presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $plan) { V3Plan(w: w, go: { i in plan = false; ui.command("goex", String(i)) }, full: { plan = false; full() }) .presentationDetents([.medium, .large]) }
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
            .foregroundStyle(hot ? Color(red: 1, green: 0.82, blue: 0.72) : .secondary)
            .background((hot ? V3C.accent.opacity(0.18) : Color.white.opacity(0.08)), in: Capsule())
    }

    var topBar: some View {
        HStack {
            V3RoundButton(symbol: "chevron.down") { ui.command("view", "home") }
            Spacer()
            VStack(spacing: 0) {
                Text(w.name).font(.subheadline.weight(.semibold))
                HStack(spacing: 4) {
                    Text("\(w.index + 1) sur \(w.total) ·")
                    Text(Date(timeIntervalSince1970: w.start / 1000), style: .timer)
                    if let bpm = ui.dashboard?.bpm, bpm > 0 { Image(systemName: "heart.fill").foregroundStyle(.red); Text("\(bpm)") }
                }.font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer()
            V3RoundButton(symbol: "list.bullet") { plan = true }
            Button { ending = true } label: { Text("Terminer").font(.system(size: 16, weight: .semibold)).padding(.horizontal, 16).frame(height: 44) }
                .buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
        }.padding(.horizontal, 16).padding(.top, 4)
    }

    var media: some View {
        ZStack(alignment: .bottomTrailing) {
            if let img = store.media[w.ex.id] {
                Image(uiImage: img).resizable().scaledToFill().frame(height: 200).frame(maxWidth: .infinity).clipped()
            } else {
                BodyPair(muscles: w.ex.muscles, height: 160).frame(maxWidth: .infinity).frame(height: 200)
            }
            Button(action: full) {
                Image(systemName: "info.circle").font(.system(size: 18, weight: .semibold)).frame(width: 38, height: 38)
            }.buttonStyle(.plain).v3Glass(Circle(), interactive: true).padding(10)
                .accessibilityLabel("Fiche de l'exercice et mode complet")
        }
        .background(V3C.card).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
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
            Button { UIImpactFeedbackGenerator(style: .light).impactOccurred(); act("addset") } label: {
                Label("Ajouter une série", systemImage: "plus").font(.system(size: 17)).foregroundStyle(V3C.accentSoft)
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
                    Text(s.kg.isEmpty ? "—" : Fmt.kg(s.kg)).v3Rounded(22)
                    Text(" kg").font(.subheadline).foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Text(s.r.isEmpty ? "—" : s.r).v3Rounded(22)
                    Text(" rép.").font(.subheadline).foregroundStyle(.secondary)
                    if s.pr { Text(" PR").font(.caption.weight(.bold)).foregroundStyle(V3C.accent) }
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button {
                if s.ok { act("undo", row: i) } else { validate(i) }
            } label: {
                ZStack {
                    if s.ok { Circle().fill(V3C.green); Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy)).foregroundStyle(.black) }
                    else { Circle().stroke(cur ? V3C.accent : Color(white: 0.28), lineWidth: 2) }
                }.frame(width: 32, height: 32)
            }.buttonStyle(V3PressStyle())
            .accessibilityLabel(s.ok ? "Série validée, toucher pour annuler" : "Valider la série")
        }
        .padding(.horizontal, 16).frame(minHeight: 56)
        .background(cur ? V3C.accent.opacity(0.12) : .clear)
        .opacity(!s.ok && !cur ? 0.6 : 1)
    }

    var bottomBar: some View {
        VStack(spacing: 8) {
            if !w.next.isEmpty {
                Button { act("gnext") } label: {
                    HStack(spacing: 8) {
                        Text("Ensuite").foregroundStyle(.secondary)
                        Text(w.next).fontWeight(.semibold).lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }.font(.subheadline).padding(.horizontal, 16).frame(height: 44)
                }.buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
            }
            if let c = current {
                Button { validate(c) } label: {
                    Text(w.sets[c].t == "d" ? "Valider la dégressive" : w.sets[c].t == "e" ? "Valider l'échauffement" : "Valider la série \(number(c))")
                }.buttonStyle(V3PrimaryStyle(height: 58))
            } else if !isLast {
                Button { act("gnext") } label: { Label("Exercice suivant", systemImage: "arrow.right") }.buttonStyle(V3PrimaryStyle(height: 58))
            } else {
                Button { ending = true } label: { Label("Terminer la séance", systemImage: "flag.checkered") }.buttonStyle(V3PrimaryStyle(height: 58))
            }
        }.padding(.horizontal, 14).padding(.bottom, 8)
    }
}

/// Repos : grand anneau, +15 s, passer, et la série suivante.
struct V3Rest: View {
    let w: V3.Workout
    let act: (String) -> Void
    @ObservedObject var ui = PhoneUI.shared
    var body: some View {
        ZStack {
            V3Background().opacity(0.97)
            VStack(spacing: 28) {
                Text("Repos").font(.headline).foregroundStyle(.secondary).padding(.top, 70)
                TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
                    let end = ui.session.restEndDate ?? ctx.date
                    let total = max(1, ui.session.restTotal ?? 1)
                    let left = max(0, end.timeIntervalSince(ctx.date))
                    ZStack {
                        Circle().stroke(Color(white: 0.17), lineWidth: 12)
                        Circle().trim(from: 0, to: left / total).stroke(V3C.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                            .rotationEffect(.degrees(-90)).animation(.linear(duration: 0.25), value: left)
                        VStack(spacing: 2) {
                            Text(String(format: "%d:%02d", Int(left) / 60, Int(left) % 60)).tracking(-2).v3Rounded(76)
                            Text("sur \(Int(total) / 60):\(String(format: "%02d", Int(total) % 60))").v3Rounded(15, .medium).foregroundStyle(.secondary)
                        }
                    }.frame(width: 270, height: 270)
                }
                HStack(spacing: 14) {
                    Button { UIImpactFeedbackGenerator(style: .light).impactOccurred(); act("plus15") } label: { Text("+15 s").v3Rounded(17).frame(width: 88, height: 64) }
                        .buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
                    Button { act("stoprest") } label: { Text("Passer").font(.system(size: 18, weight: .semibold)).frame(width: 140, height: 64) }
                        .buttonStyle(.plain).v3Glass(Capsule(), tint: V3C.accent.opacity(0.5), interactive: true)
                }
                Spacer()
                if let i = w.sets.firstIndex(where: { !$0.ok }) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Ensuite").font(.footnote).foregroundStyle(.secondary)
                            Text(w.ex.n).font(.headline).lineLimit(1)
                        }
                        Spacer()
                        Text("\(Fmt.kg(w.sets[i].kg)) kg × \(w.sets[i].r)").v3Rounded(22)
                    }.padding(16).v3Card(22).padding(.horizontal, 16).padding(.bottom, 30)
                } else if !w.next.isEmpty {
                    HStack { Text("Ensuite").foregroundStyle(.secondary); Text(w.next).fontWeight(.semibold); Spacer() }
                        .padding(16).v3Card(22).padding(.horizontal, 16).padding(.bottom, 30)
                }
            }
        }.foregroundStyle(.white)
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
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    act(set.ok ? "edit" : "validate", Fmt.num(kg, 2).replacingOccurrences(of: ",", with: "."), String(reps)); dismiss()
                } label: { Image(systemName: "checkmark").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).frame(width: 40, height: 40).background(V3C.accent, in: Circle()) }
                .buttonStyle(V3PressStyle())
            }
            Button { typeTap() } label: {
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
            Button { step = step == 2.5 ? 5 : (step == 5 ? 1 : 2.5) } label: {
                Text("Pas de la charge : \(Fmt.num(step)) kg").font(.footnote).foregroundStyle(.secondary)
            }.buttonStyle(.plain)
        }
        .padding(20)
        .onAppear {
            kg = Double(set.kg.replacingOccurrences(of: ",", with: ".")) ?? 0
            reps = Int(set.r) ?? (Int(w.ex.reps.split(separator: "-").first ?? "10") ?? 10)
            UISelectionFeedbackGenerator().prepare()
        }
        .onChange(of: kg) { _, _ in UISelectionFeedbackGenerator().selectionChanged() }
        .onChange(of: reps) { _, _ in UISelectionFeedbackGenerator().selectionChanged() }
        .preferredColorScheme(.dark)
    }
}

/// Plan de la séance : tous les exercices, avancement, aller directement à l'un d'eux.
struct V3Plan: View {
    let w: V3.Workout
    let go: (Int) -> Void
    let full: () -> Void
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(w.plan.enumerated()), id: \.offset) { i, p in
                        Button { go(i) } label: {
                            HStack(spacing: 12) {
                                Circle().fill(p.done >= p.count && p.count > 0 ? V3C.green : i == w.index ? V3C.accent : Color(white: 0.3)).frame(width: 10, height: 10)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text((p.ss ? "Superset · " : "") + p.n).foregroundStyle(.white)
                                    Text("\(p.done) / \(p.count) séries").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } footer: { Text("Touche un exercice pour y aller.") }
                Section {
                    Button { full() } label: { Label("Ajouter un exercice, superset, techniques…", systemImage: "slider.horizontal.3") }
                }
            }
            .navigationTitle(w.name).navigationBarTitleDisplayMode(.inline)
        }.preferredColorScheme(.dark)
    }
}
