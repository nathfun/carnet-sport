import SwiftUI

// MARK: - Corriger ou supprimer une séance enregistrée

/// La fiche envoyée par le moteur (seance.js).
struct SeanceForm: Decodable {
    struct Drop: Decodable { let kg, r: Double }
    struct Row: Decodable { let k: Int; let t: String; let kg, r: Double; let d: [Drop] }
    struct Exo: Decodable { let k: Int; let id, n: String; let sets: [Row] }
    let id, v, name, kind: String
    let start: Double
    let minutes: Int
    let note: String
    let km: Double
    /// Sortie importée : les horaires et les mesures restent ceux de la montre.
    let locked, strava: Bool
    let ex: [Exo]
}
struct SeanceGone: Decodable { var ph: [String]? }

/// Une charge et des répétitions, telles qu'on les tape.
struct SeanceLoad: Identifiable, Equatable {
    let id = UUID()
    var kg = "", r = ""
    init(_ kg: Double, _ r: Double) { self.kg = Self.text(kg); self.r = r > 0 ? String(Int(r)) : "" }
    init(kg: String, r: String) { self.kg = kg; self.r = r }
    /// Sans séparateur de milliers, pour rester modifiable.
    static func text(_ v: Double) -> String { v > 0 ? String(format: "%g", (v * 100).rounded() / 100).replacingOccurrences(of: ".", with: ",") : "" }
    var body: [String: Any] { ["kg": kg, "r": r] }
}
struct SeanceSet: Identifiable, Equatable {
    let id = UUID()
    /// Place d'origine dans la séance : le moteur y retrouve l'heure et les mesures de la série.
    var k: Int?
    var t = ""
    var load: SeanceLoad
    var drops: [SeanceLoad] = []
    var body: [String: Any] {
        var o = load.body; o["t"] = t; if let k { o["k"] = k }
        if t == "d" { o["d"] = drops.map(\.body) }
        return o
    }
}
struct SeanceExo: Identifiable, Equatable {
    let id = UUID()
    var k: Int?
    let ex, name: String
    var sets: [SeanceSet]
    var body: [String: Any] { var o: [String: Any] = ["id": ex, "sets": sets.map(\.body)]; if let k { o["k"] = k }; return o }
}

@MainActor enum Seance {
    /// Supprime partout : journal, statistiques, fil des amis, autres appareils. Renvoie le message d'erreur, ou rien.
    static func delete(_ id: String) async -> String? {
        do {
            let r = try await Nut.shared.call(SeanceGone.self, "seancedel", ["id": id])
            withAnimation(V3Motion.pass) {
                V3Store.shared.history.removeAll { $0.id == id }
                let me = V3Store.shared.data?.user.handle ?? ""
                Social.shared.feed.removeAll { $0.id == id && $0.owner == me }
            }
            for p in r.ph ?? [] { Task { _ = try? await Social.shared.call("/social/photodel", "POST", ["id": p]) } }
            Haptic.note(.success); refresh(); return nil
        } catch { Haptic.note(.error); return error.localizedDescription }
    }
    /// Les pages déjà ouvertes se remettent à jour.
    static func refresh() {
        Nut.shared.rev += 1
        PhoneUI.shared.command("history")
        for id in V3Store.shared.exos.keys { PhoneUI.shared.command("exo", id) }
        guard !AppMode.solo, Social.shared.loaded else { return }
        // le temps que la synchro parte, puis le fil se recharge
        Task { try? await Task.sleep(nanoseconds: 3_000_000_000); await Social.shared.refresh() }
    }
    static func warning(kind: String, strava: Bool) -> String {
        let base = AppMode.solo ? "Elle quitte ton journal et tes statistiques, sur tous tes appareils." : "Elle quitte ton journal, tes statistiques et le fil de tes amis, sur tous tes appareils."
        let more = strava ? " Elle reste sur Strava : supprime-la aussi là-bas." : kind == "run" || kind == "bike" ? " Si elle vient d'Apple Santé ou de Strava, elle y reste." : ""
        return base + more + " C'est définitif."
    }
}

struct SeanceEditor: View {
    let id: String
    @Environment(\.dismiss) private var dismiss
    @State private var form: SeanceForm?
    @State private var name = ""
    @State private var note = ""
    @State private var date = Date()
    @State private var minutes = ""
    @State private var km = ""
    @State private var ex: [SeanceExo] = []
    @State private var err = ""
    @State private var busy = false
    @State private var adding = false
    @State private var leave = false
    @FocusState private var focus: Bool
    /// L'état à l'ouverture, pour savoir s'il y a quelque chose à perdre.
    @State private var first: Snap?
    private struct Snap: Equatable { let name, note, minutes, km: String; let date: Date; let ex: [SeanceExo] }
    private var now: Snap { Snap(name: name, note: note, minutes: minutes, km: km, date: date, ex: ex) }
    private var dirty: Bool { first.map { $0 != now } ?? false }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let f = form { content(f).transition(.opacity) }
                else if !err.isEmpty { Text(err).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(40) }
                else { ProgressView().padding(60) }
            }
            .scrollDismissesKeyboard(.interactively).background(V3Background())
            .navigationTitle("Modifier la séance").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { if dirty { leave = true } else { dismiss() } } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { save() }.bold().disabled(busy || !dirty || name.trimmingCharacters(in: .whitespaces).isEmpty) }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("OK") { focus = false } }
            }
            .confirmationDialog("Abandonner tes modifications ?", isPresented: $leave, titleVisibility: .visible) {
                Button("Abandonner", role: .destructive) { dismiss() }
                Button("Continuer à modifier", role: .cancel) { }
            }
            .sheet(isPresented: $adding) { if let d = V3Store.shared.data { V3ExercisePicker(d: d) { add($0) } } }
        }
        .preferredColorScheme(V3C.scheme).interactiveDismissDisabled(dirty || busy)
        .task { await load() }
    }

    // MARK: Contenu

    private func content(_ f: SeanceForm) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if !err.isEmpty { Label(err, systemImage: "exclamationmark.triangle.fill").font(.subheadline).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true).transition(.opacity) }
            general(f)
            if f.locked { hint("Les horaires et les mesures viennent de ta montre : ils ne se modifient pas ici.") }
            if f.strava { hint("Cette séance est déjà sur Strava. Corrige-la aussi là-bas : Braize ne peut pas la modifier.") }
            if f.kind == "gym" {
                ForEach(ex) { e in card(e).transition(.scale(scale: 0.96).combined(with: .opacity)) }
                Button { Haptic.hit(.light); focus = false; adding = true } label: {
                    Label("Ajouter un exercice", systemImage: "plus").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 48).contentShape(Capsule())
                }.buttonStyle(V3PressStyle()).foregroundStyle(V3C.accentSoft).background(V3C.fill, in: Capsule())
            }
            V3Header("Note privée")
            TextField("Ressenti, réglages, douleur…", text: $note, axis: .vertical).lineLimit(2...8).focused($focus).padding(16).v3Card(22)
        }.padding(16).padding(.bottom, 40)
    }
    private func hint(_ t: String) -> some View {
        Text(t).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
    }
    private func general(_ f: SeanceForm) -> some View {
        VStack(spacing: 0) {
            TextField("Nom de la séance", text: $name).font(.title3.weight(.bold)).focused($focus).padding(16)
            if !f.locked {
                V3Divider()
                DatePicker("Début", selection: $date, in: ...max(Date(), date)).padding(.horizontal, 16).frame(minHeight: 54)
                V3Divider()
                field("Durée", $minutes, "min", .numberPad)
                if f.kind != "gym" { V3Divider(); field("Distance", $km, "km", .decimalPad) }
            }
        }.tint(V3C.accent).v3Card()
    }
    private func field(_ title: String, _ value: Binding<String>, _ unit: String, _ pad: UIKeyboardType) -> some View {
        HStack {
            Text(title); Spacer()
            TextField("0", text: value).keyboardType(pad).multilineTextAlignment(.trailing).focused($focus).frame(width: 90).accessibilityLabel(title)
            Text(unit).foregroundStyle(.secondary)
        }.padding(.horizontal, 16).frame(minHeight: 54)
    }

    private func card(_ e: SeanceExo) -> some View {
        let unit = e.name.contains("(s") ? "s" : "rép."
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Text(e.name).font(.headline).foregroundStyle(V3C.ink).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button { Haptic.select(); focus = false; withAnimation(V3Motion.pass) { ex.removeAll { $0.id == e.id } } } label: {
                    Image(systemName: "trash").font(.subheadline.weight(.semibold)).foregroundStyle(.red).frame(width: 44, height: 32).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle()).accessibilityLabel("Retirer \(e.name)")
            }
            ForEach(Array(e.sets.enumerated()), id: \.element.id) { i, s in
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        kind(e, s, i)
                        box(load(e.id, s.id, nil, \.kg), "kg", .decimalPad)
                        Text("×").foregroundStyle(.secondary).accessibilityHidden(true)
                        box(load(e.id, s.id, nil, \.r), unit, .numberPad)
                        minus("Retirer la série \(i + 1)") { remove(e.id, s.id) }
                    }
                    if s.t == "d" { drops(e, s, unit) }
                }.transition(.scale(scale: 0.96, anchor: .top).combined(with: .opacity))
            }
            Button { Haptic.select(); withAnimation(V3Motion.touch) { more(e.id) } } label: {
                Label("Série", systemImage: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(minHeight: 40).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle()).accessibilityLabel("Ajouter une série à \(e.name)")
        }.padding(16).v3Card(22)
    }
    @ViewBuilder private func drops(_ e: SeanceExo, _ s: SeanceSet, _ unit: String) -> some View {
        ForEach(s.drops) { p in
            HStack(spacing: 8) {
                Image(systemName: "arrow.turn.down.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary).frame(width: 44).accessibilityHidden(true)
                box(load(e.id, s.id, p.id, \.kg), "kg", .decimalPad)
                Text("×").foregroundStyle(.secondary).accessibilityHidden(true)
                box(load(e.id, s.id, p.id, \.r), unit, .numberPad)
                minus("Retirer ce palier") { change(e.id, s.id) { $0.drops.removeAll { $0.id == p.id } } }
            }.transition(.opacity)
        }
        HStack {
            Button { Haptic.select(); withAnimation(V3Motion.touch) { change(e.id, s.id) { $0.drops.append(SeanceLoad(kg: "", r: "")) } } } label: {
                Label("Palier", systemImage: "plus").font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft).frame(minHeight: 32).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle())
            Spacer()
        }.padding(.leading, 52)
    }
    /// Le numéro de la série. Touché, il change son type.
    private func kind(_ e: SeanceExo, _ s: SeanceSet, _ i: Int) -> some View {
        let types: [(String, String)] = [("", "Normale"), ("e", "Échauffement"), ("d", "Dégressive"), ("f", "Jusqu'à l'échec")]
        return Menu {
            Picker("Type de série", selection: Binding(get: { s.t }, set: { v in Haptic.select(); withAnimation(V3Motion.touch) { change(e.id, s.id) { $0.t = v } } })) {
                ForEach(types, id: \.0) { Text($0.1).tag($0.0) }
            }
        } label: {
            Text(s.t == "e" ? "É" : s.t == "d" ? "D" : s.t == "f" ? "F" : "\(i + 1)").v3Rounded(15, .bold).foregroundStyle(s.t.isEmpty ? V3C.ink : V3C.accentSoft)
                .frame(width: 44, height: 44).background(V3C.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }.accessibilityLabel("Série \(i + 1), \(types.first { $0.0 == s.t }?.1 ?? "Normale")")
    }
    private func box(_ v: Binding<String>, _ unit: String, _ pad: UIKeyboardType) -> some View {
        HStack(spacing: 4) {
            TextField("0", text: v).keyboardType(pad).multilineTextAlignment(.trailing).focused($focus).font(.body.weight(.semibold)).monospacedDigit().accessibilityLabel(unit)
            Text(unit).font(.footnote).foregroundStyle(.secondary).accessibilityHidden(true)
        }.padding(.horizontal, 10).frame(maxWidth: .infinity).frame(height: 44).background(V3C.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    private func minus(_ label: String, _ act: @escaping () -> Void) -> some View {
        Button { Haptic.select(); withAnimation(V3Motion.touch) { act() } } label: {
            Image(systemName: "minus.circle.fill").font(.title3).foregroundStyle(.secondary).frame(width: 36, height: 44).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle()).accessibilityLabel(label)
    }

    // MARK: Changements, toujours par identifiant : une ligne retirée pendant la frappe ne gêne pas.

    private func change(_ e: UUID, _ s: UUID, _ f: (inout SeanceSet) -> Void) {
        guard let i = ex.firstIndex(where: { $0.id == e }), let j = ex[i].sets.firstIndex(where: { $0.id == s }) else { return }
        f(&ex[i].sets[j])
    }
    private func load(_ e: UUID, _ s: UUID, _ drop: UUID?, _ key: WritableKeyPath<SeanceLoad, String>) -> Binding<String> {
        Binding {
            guard let x = ex.first(where: { $0.id == e })?.sets.first(where: { $0.id == s }) else { return "" }
            guard let drop else { return x.load[keyPath: key] }
            return x.drops.first { $0.id == drop }?[keyPath: key] ?? ""
        } set: { v in
            change(e, s) { x in
                guard let drop else { x.load[keyPath: key] = v; return }
                if let k = x.drops.firstIndex(where: { $0.id == drop }) { x.drops[k][keyPath: key] = v }
            }
        }
    }
    /// La dernière série retirée emporte l'exercice.
    private func remove(_ e: UUID, _ s: UUID) {
        guard let i = ex.firstIndex(where: { $0.id == e }) else { return }
        if ex[i].sets.count <= 1 { ex.remove(at: i) } else { ex[i].sets.removeAll { $0.id == s } }
    }
    private func more(_ e: UUID) {
        guard let i = ex.firstIndex(where: { $0.id == e }) else { return }
        let last = ex[i].sets.last?.load
        ex[i].sets.append(SeanceSet(load: SeanceLoad(kg: last?.kg ?? "", r: last?.r ?? "")))
    }
    private func add(_ x: V3.LibEx) {
        withAnimation(V3Motion.pass) { ex.append(SeanceExo(ex: x.id, name: x.n, sets: [SeanceSet(load: SeanceLoad(kg: "", r: ""))])) }
    }

    // MARK: Lire, enregistrer

    private func load() async {
        guard form == nil else { return }
        do {
            let f = try await Nut.shared.call(SeanceForm.self, "seanceget", ["id": id])
            name = f.name; note = f.note; minutes = String(f.minutes); km = SeanceLoad.text(f.km)
            date = Date(timeIntervalSince1970: f.start / 1000)
            ex = f.ex.map { e in
                SeanceExo(k: e.k, ex: e.id, name: e.n, sets: e.sets.map { s in SeanceSet(k: s.k, t: s.t, load: SeanceLoad(s.kg, s.r), drops: s.d.map { SeanceLoad($0.kg, $0.r) }) })
            }
            first = now
            withAnimation(V3Motion.pass) { form = f }
        } catch { err = error.localizedDescription }
    }
    private func save() {
        guard let f = form, !busy else { return }
        focus = false; busy = true
        let body: [String: Any] = ["id": id, "v": f.v, "name": name, "note": note, "minutes": minutes, "km": km, "start": (date.timeIntervalSince1970 * 1000).rounded(), "ex": ex.map(\.body)]
        Task {
            do {
                _ = try await Nut.shared.call(NutOK.self, "seancesave", body)
                PhoneUI.shared.command("analysis", id)
                Haptic.note(.success); Seance.refresh(); dismiss()
            } catch { withAnimation(V3Motion.pass) { err = error.localizedDescription }; Haptic.note(.error) }
            busy = false
        }
    }
}
