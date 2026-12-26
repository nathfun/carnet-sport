import SwiftUI
import PhotosUI

struct IDBox: Identifiable {
    let id: String
    /// Essai de l'écran de fin par l'administrateur.
    var test = ""
}

// MARK: - Analyse d'une séance

struct V3AnalysisSheet: View {
    let id: String
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @Environment(\.dismiss) private var dismiss
    @State private var publish = false
    @State private var edit = false
    @State private var askDelete = false
    @State private var err = ""
    @ObservedObject private var pro = Premium.shared
    /// Une des 3 analyses offertes : elle reste lisible.
    @State private var gift = false
    var body: some View {
        NavigationStack {
            ScrollView {
                if let a = store.analysis[id] {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 12) {
                            V3Badge(Fmt.emoji(a.kind ?? "gym"), size: 56)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.name ?? "Séance").font(.title.weight(.heavy))
                                if let t = a.start { Text(Date(timeIntervalSince1970: t / 1000).formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute().locale(Locale(identifier: "fr_FR")))).font(.subheadline).foregroundStyle(.secondary) }
                            }
                        }
                        if (pro.unlocked || gift) && a.kind == "gym" { CoachDayBody(id: id) }
                        if let t = a.pub?.txt, !t.isEmpty { Text(t).font(.body).fixedSize(horizontal: false, vertical: true) }
                        if let ph = a.pub?.ph, !ph.isEmpty { SPhotoStrip(u: store.data?.user.handle ?? "", ids: ph) }
                        Button { publish = true } label: {
                            Label(AppMode.solo && (a.hide == true || a.pub?.txt.isEmpty == false || a.pub?.ph.isEmpty == false) ? "Modifier les photos et le texte" : a.hide == true ? "Masquée du fil · Modifier" : a.pub?.txt.isEmpty == false || a.pub?.ph.isEmpty == false ? "Modifier ma publication" : "Ajouter des photos et un texte", systemImage: a.hide == true ? "eye.slash" : "camera")
                                .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 46)
                        }.buttonStyle(.plain).foregroundStyle(V3C.accentSoft).background(V3C.fill, in: Capsule())
                        if let r = store.routes[id] { V3ActivityDetail(r: r) }
                        else { LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                            if let m = a.minutes, m > 0 { V3Tile(emoji: "⏱️", value: Fmt.minutes(m), label: "durée") }
                            if let v = a.vol, v > 0 { V3Tile(emoji: "💪", value: Fmt.tons(Int(v)), label: "soulevés") }
                            if let k = a.km, k > 0 { V3Tile(emoji: "📏", value: Fmt.num(k), unit: " km", label: "distance") }
                            if let k = a.km, k > 0, let s = a.sec, s > 0 {
                                if a.kind == "run" { V3Tile(emoji: "⚡️", value: "\(Int(s / k) / 60):\(String(format: "%02d", Int(s / k) % 60))", unit: " /km", label: "allure") }
                                else { V3Tile(emoji: "⚡️", value: Fmt.num(k / s * 3600), unit: " km/h", label: "vitesse moy.") }
                            }
                            if let e = a.elev, e > 0 { V3Tile(emoji: "⛰️", value: "\(Int(e))", unit: " m", label: "dénivelé") }
                            if let h = a.hr, h > 0 { V3Tile(emoji: "❤️", value: "\(Int(h))", unit: " bpm", label: "cardio moyen") }
                            if let p = a.prs, !p.isEmpty { V3Tile(emoji: "🏆", value: "\(p.count)", label: "record\(p.count > 1 ? "s" : "")") }
                        } }
                        if (a.kind == "run" || a.kind == "bike") && store.routes[id] == nil { V3RouteMissing(id: id, start: a.start ?? 0, run: a.kind == "run") }
                        if let c = a.cmp, c.rows.count > 1 { V3CardioCompare(c: c) }
                        if let p = a.prs, !p.isEmpty { Text(symbol: "trophy.fill", p.joined(separator: ", ")).font(.callout.weight(.semibold)).foregroundStyle(V3C.accentSoft) }
                        if let ex = a.ex, !ex.isEmpty {
                            V3Header("Exercices")
                            ForEach(Array(ex.enumerated()), id: \.offset) { _, e in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack { Text(e.n).font(.headline); Spacer(); if e.vol > 0 { Text(Fmt.tons(Int(e.vol))).v3Rounded(14).foregroundStyle(.secondary) } }
                                    ForEach(Array(e.sets.enumerated()), id: \.offset) { i, s in
                                        HStack {
                                            Text(s.t == "e" ? "É" : s.t == "d" ? "D" : s.t == "f" ? "F" : "\(i + 1)").v3Rounded(14).foregroundStyle(.secondary).frame(width: 22)
                                            Text("\(Fmt.num(s.kg)) kg × \(Int(s.r))").v3Rounded(17)
                                            Spacer()
                                        }
                                    }
                                }.padding(16).v3Card(22)
                            }
                        }
                        if let n = a.note, !n.isEmpty { V3Header("Note"); Text(n).padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card(22) }
                        HStack(spacing: 10) {
                            action("Modifier", "pencil", V3C.accentSoft) { edit = true }
                            action("Supprimer", "trash", .red) { askDelete = true }
                        }.padding(.top, 8)
                    }.padding(16)
                } else {
                    ProgressView().padding(60)
                }
            }
            .background(V3Background())
            .navigationTitle("Analyse").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Menu {
                        Button { edit = true } label: { Label("Modifier la séance", systemImage: "pencil") }
                        Button(role: .destructive) { askDelete = true } label: { Label("Supprimer la séance", systemImage: "trash") }
                    } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Modifier ou supprimer").disabled(store.analysis[id] == nil)
                }
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
            }
            .confirmationDialog("Supprimer cette séance ?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { Task { if let e = await Seance.delete(id) { err = e } else { dismiss() } } }
                Button("Annuler", role: .cancel) { }
            } message: { Text(Seance.warning(kind: store.analysis[id]?.kind ?? "gym", strava: store.analysis[id]?.strava ?? false)) }
            .alert("Séance non supprimée", isPresented: Binding(get: { !err.isEmpty }, set: { if !$0 { err = "" } })) { Button("OK") { } } message: { Text(err) }
        }
        .preferredColorScheme(V3C.scheme)
        .onAppear { ui.command("analysis", id) }
        .sheet(isPresented: $edit) { SeanceEditor(id: id) }
        .task { if !pro.unlocked, let f = await Nut.shared.get(CoachFree.self, "coachfree", ["id": id]) { gift = f.used } }
        .sheet(isPresented: $publish) { if let a = store.analysis[id] { SActEditor(id: id, name: a.name ?? "Séance", pub: a.pub ?? ActPub(txt: "", ph: []), hide: a.hide ?? false) } }
    }
    private func action(_ title: String, _ symbol: String, _ color: Color, _ act: @escaping () -> Void) -> some View {
        Button { Haptic.select(); act() } label: {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 46).contentShape(Capsule())
        }.buttonStyle(V3PressStyle()).foregroundStyle(color).background(V3C.fill, in: Capsule())
    }
}

/// La carte et les courbes arrivent après le résumé : on dit qu'elles chargent, et pourquoi si elles manquent.
struct V3RouteMissing: View {
    let id: String
    let start: Double
    let run: Bool
    @ObservedObject private var store = V3Store.shared
    @State private var busy = false
    /// Ce que Santé a répondu quand la carte n'y est pas.
    @State private var why = ""
    /// Santé d'abord pour cette sortie, puis pour toutes les autres : un seul geste suffit.
    private func search() {
        Haptic.select(); busy = true; why = ""
        Task {
            let r = await HealthImport.shared.detail(of: id, start: start, run: run)
            why = r ?? ""
            busy = false
            if r == nil { await HealthImport.shared.sync(request: true) }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let off = store.noRoute[id] {
                Label("Carte et courbes indisponibles", systemImage: off ? "wifi.slash" : "map").font(.headline)
                Text(off ? "Tu es hors connexion. Une fois chargé, le détail reste sur ton iPhone." : why.isEmpty ? "Elles peuvent être dans Apple Santé. Le résumé reste juste." : why)
                    .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Button { if off || !HealthImport.shared.importCardio { Haptic.select(); store.noRoute[id] = nil; PhoneUI.shared.command("analysis", id) } else { search() } } label: {
                    Label(busy ? "Lecture de Santé…" : off || !HealthImport.shared.importCardio ? "Réessayer" : "Chercher dans Apple Santé", systemImage: off ? "arrow.clockwise" : "heart.fill").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 44)
                }.buttonStyle(.plain).foregroundStyle(V3C.accentSoft).background(V3C.fill, in: Capsule()).disabled(busy)
            } else {
                HStack(spacing: 12) { ProgressView(); Text("Chargement de la carte, du cardio et des zones…").font(.subheadline).foregroundStyle(.secondary) }
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
}

// MARK: - Historique complet (filtre animé par sport)

struct V3HistoryPage: View {
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var kind = "all"
    @State private var query = ""
    @State private var detail: IDBox?
    @State private var edit: IDBox?
    /// La séance à supprimer, gardée le temps que la question se referme.
    @State private var doomed: V3Store.HistItem?
    @State private var askDelete = false
    @State private var err = ""
    @Namespace private var ns
    private var groups: [(String, [V3Store.HistItem])] {
        let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "LLLL yyyy"
        var out: [(String, [V3Store.HistItem])] = []
        for h in store.history where (kind == "all" || h.kind == kind) && (query.isEmpty || h.name.localizedCaseInsensitiveContains(query)) {
            let k = f.string(from: Date(timeIntervalSince1970: h.at / 1000)).capitalized
            if let i = out.firstIndex(where: { $0.0 == k }) { out[i].1.append(h) } else { out.append((k, [h])) }
        }
        return out
    }
    var body: some View {
        V3Page(title: "Historique") {
            HStack(spacing: 8) {
                ForEach([("all", "Tout"), ("gym", "🏋️ Muscu"), ("run", "🏃 Course"), ("bike", "🚴 Vélo")], id: \.0) { k in
                    Button { withAnimation(V3Motion.pass) { kind = k.0 } } label: {
                        Text(glyph: k.1).font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 12).frame(height: 34).foregroundStyle(kind == k.0 ? Color.white : V3C.ink)
                            .background { if kind == k.0 { Capsule().fill(V3C.accent).matchedGeometryEffect(id: "k", in: ns) } else { Capsule().fill(V3C.fill) } }
                    }.buttonStyle(.plain)
                }
            }
            if !query.isEmpty && groups.isEmpty { ContentUnavailableView.search(text: query) }
            if store.history.isEmpty {
                if store.historyRead { ContentUnavailableView("Aucune séance", systemImage: "clock.arrow.circlepath", description: Text("Tes séances enregistrées apparaîtront ici.")).transition(.opacity) }
                else { ProgressView().frame(maxWidth: .infinity).padding(40) }
            }
            ForEach(groups, id: \.0) { g in
                V3Header("\(g.0) · \(g.1.count)")
                VStack(spacing: 0) {
                    ForEach(g.1) { h in
                        Button { detail = IDBox(id: h.id) } label: {
                            V3Row(leading: V3Badge(Fmt.emoji(h.kind)), title: h.name,
                                  subtitle: Date(timeIntervalSince1970: h.at / 1000).formatted(.dateTime.weekday(.abbreviated).day().locale(Locale(identifier: "fr_FR"))).capitalized + " · " + h.sub)
                        }.buttonStyle(V3PressStyle())
                        .contextMenu {
                            Button { edit = IDBox(id: h.id) } label: { Label("Modifier", systemImage: "pencil") }
                            Button(role: .destructive) { doomed = h; askDelete = true } label: { Label("Supprimer", systemImage: "trash") }
                        }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                        V3Divider(inset: 62)
                    }
                }.v3Card()
            }
        }
        .searchable(text: $query, prompt: "Chercher une séance")
        .onAppear { ui.command("history") }
        .sheet(item: $detail) { V3AnalysisSheet(id: $0.id).presentationDragIndicator(.visible) }
        .sheet(item: $edit) { SeanceEditor(id: $0.id) }
        .confirmationDialog("Supprimer « \(doomed?.name ?? "") » ?", isPresented: $askDelete, titleVisibility: .visible, presenting: doomed) { h in
            Button("Supprimer", role: .destructive) { Task { if let e = await Seance.delete(h.id) { err = e } } }
            Button("Annuler", role: .cancel) { }
        } message: { h in Text(Seance.warning(kind: h.kind, strava: h.strava ?? false)) }
        .alert("Séance non supprimée", isPresented: Binding(get: { !err.isEmpty }, set: { if !$0 { err = "" } })) { Button("OK") { } } message: { Text(err) }
    }
}

// MARK: - Choisir un exercice dans la bibliothèque

struct V3ExercisePicker: View {
    let d: V3
    let pick: (V3.LibEx) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var muscle = "Tous"
    @State private var query = ""
    @AppStorage("libMine") private var mine = true
    @Namespace private var ns
    var body: some View {
        let muscles = ["Tous"] + V3.LibEx.muscles.filter { m in d.lib.contains { $0.m == m } }
        let list = d.lib.filter { (!mine || $0.ok != false) && (muscle == "Tous" || $0.m == muscle) && (query.isEmpty || $0.n.localizedCaseInsensitiveContains(query)) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(muscles, id: \.self) { m in
                                Button { withAnimation(V3Motion.pass) { muscle = m } } label: {
                                    Text(m).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 34).foregroundStyle(m == muscle ? Color.white : V3C.ink)
                                        .background { if m == muscle { Capsule().fill(V3C.accent).matchedGeometryEffect(id: "c", in: ns) } else { Capsule().fill(V3C.fill) } }
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    if d.lib.contains(where: { $0.ok == false }) { V3SalleChip(on: $mine) }
                    LazyVStack(spacing: 0) {
                        ForEach(list) { e in
                            Button { Haptic.hit(.light); pick(e); dismiss() } label: {
                                HStack(spacing: 12) {
                                    BodyPair(muscles: [e.zone], height: 34).frame(width: 42, height: 42).background(V3C.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(e.n).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(2)
                                        Text([e.m, e.eq].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(V3C.accent)
                                }.padding(.horizontal, 14).frame(minHeight: 60).contentShape(Rectangle())
                            }.buttonStyle(V3PressStyle())
                            .transition(.scale(scale: 0.9).combined(with: .opacity))
                            Rectangle().fill(V3C.line).frame(height: 0.5).padding(.leading, 68)
                        }
                    }.v3Card()
                }.padding(16)
            }
            .background(V3Background())
            .navigationTitle("Ajouter un exercice").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Rechercher un exercice")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } }
        }.preferredColorScheme(V3C.scheme)
    }
}

// MARK: - Éditeur de séance (réordonner, régler, supprimer, ajouter, renommer)

struct V3ModelEditor: View {
    let d: V3
    let id: String
    @ObservedObject var ui = PhoneUI.shared
    @State private var adding = false
    @State private var renaming = false
    @State private var newName = ""
    @State private var editing: Int?
    func tpl(_ action: String, _ extra: [String: Any] = [:]) {
        var e = extra; e["action"] = action
        ui.command("tpl", id, extra: e)
    }
    var body: some View {
        let t = d.templates.first { $0.id == id }
        let ex = d.models.first { $0.id == id }?.ex ?? []
        List {
            Section {
                ForEach(Array(ex.enumerated()), id: \.offset) { i, e in
                    Button { editing = i } label: {
                        HStack(spacing: 12) {
                            BodyPair(muscles: e.m, height: 36).frame(width: 42, height: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.n).font(.callout.weight(.semibold)).foregroundStyle(V3C.ink)
                                Text("\(e.sets) × \(e.reps) · repos \(e.rest) s\(e.ss ? " · superset" : "")").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .listRowBackground(V3C.card)
                }
                .onMove { from, to in if let f = from.first { tpl("move", ["i": f, "j": to > f ? to - 1 : to]) } }
                .onDelete { idx in if let i = idx.first { tpl("del", ["i": i]) } }
                Button { adding = true } label: { Label("Ajouter un exercice", systemImage: "plus") }
                    .foregroundStyle(V3C.accentSoft).listRowBackground(V3C.card)
            } footer: { Text("Glisse ≡ pour réordonner, glisse vers la gauche pour supprimer, touche un exercice pour le régler.") }
        }
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
        .background(V3Background())
        .navigationTitle(t?.name ?? "Séance")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button("Renommer") { newName = t?.name ?? ""; renaming = true } }
        }
        .alert("Renommer la séance", isPresented: $renaming) {
            TextField("Nom", text: $newName)
            Button("OK") { tpl("rename", ["v": newName]) }
            Button("Annuler", role: .cancel) {}
        }
        .sheet(isPresented: $adding) { V3ExercisePicker(d: d) { e in tpl("add", ["v": e.id]) } }
        .sheet(item: Binding(get: { editing.map { IDBox(id: String($0)) } }, set: { editing = $0.flatMap { Int($0.id) } })) { b in
            if let i = Int(b.id), i < ex.count {
                V3ExerciseSettings(e: ex[i]) { field, v in tpl("set", ["i": i, "field": field, "v": v]) }
                    .presentationDetents([.height(380)]).presentationDragIndicator(.visible)
            }
        }
    }
}

struct V3ExerciseSettings: View {
    let e: V3.MEx
    let save: (String, String) -> Void
    @State private var sets = 3
    @State private var reps = ""
    @State private var rest = 90
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(e.n).font(.title3.weight(.bold)).padding(.top, 20)
            Stepper("Séries : \(sets)", value: $sets, in: 1...12)
            HStack { Text("Répétitions"); Spacer(); TextField("8-12", text: $reps).multilineTextAlignment(.trailing).frame(width: 90).keyboardType(.numbersAndPunctuation) }
            Stepper("Repos : \(rest >= 60 ? "\(rest / 60) min \(rest % 60 > 0 ? "\(rest % 60) s" : "")" : "\(rest) s")", value: $rest, in: 0...600, step: 15)
            Button {
                if sets != e.sets { save("sets", String(sets)) }
                if reps != e.reps && !reps.isEmpty { save("reps", reps) }
                if rest != e.rest { save("rest", String(rest)) }
                dismiss()
            } label: { Text("Enregistrer") }.buttonStyle(V3PrimaryStyle(height: 50))
        }
        .padding(.horizontal, 20)
        .onAppear { sets = e.sets; reps = e.reps; rest = e.rest }
        .preferredColorScheme(V3C.scheme)
    }
}

// MARK: - Allures (calcul vitesse / distance / temps)

struct V3PacePage: View {
    @State private var km: Double = 10
    @State private var h = 0
    @State private var m = 45
    @State private var s = 0
    private var total: Double { Double(h * 3600 + m * 60 + s) }
    private var pace: Double { km > 0 ? total / km : 0 }
    func mmss(_ v: Double) -> String { let x = Int(v.rounded()); return x >= 3600 ? "\(x / 3600) h \(String(format: "%02d", x % 3600 / 60))" : "\(x / 60):\(String(format: "%02d", x % 60))" }
    var body: some View {
        V3Page(title: "Allures") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([("5 km", 5.0), ("10 km", 10.0), ("Semi", 21.0975), ("Marathon", 42.195)], id: \.0) { p in
                        Button { withAnimation(V3Motion.touch) { km = p.1 } } label: {
                            Text(p.0).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36).foregroundStyle(abs(km - p.1) < 0.01 ? Color.white : V3C.ink)
                                .background(Capsule().fill(abs(km - p.1) < 0.01 ? V3C.accent : V3C.fill))
                        }.buttonStyle(.plain)
                    }
                }
            }
            VStack(spacing: 6) {
                Text("Distance").font(.footnote).foregroundStyle(.secondary)
                HStack(spacing: 18) {
                    V3RoundButton(symbol: "minus") { km = max(0.5, km - 0.5) }
                    (Text(Fmt.num(km, 2)).font(.system(size: 44, weight: .bold, design: .rounded)) + Text(" km").font(.title3).foregroundColor(.secondary)).monospacedDigit()
                    V3RoundButton(symbol: "plus") { km += 0.5 }
                }
            }.padding(16).frame(maxWidth: .infinity).v3Card()
            VStack(spacing: 6) {
                Text("Temps").font(.footnote).foregroundStyle(.secondary)
                HStack(spacing: 0) {
                    Picker("h", selection: $h) { ForEach(0..<10, id: \.self) { Text("\($0) h").tag($0) } }.pickerStyle(.wheel)
                    Picker("min", selection: $m) { ForEach(0..<60, id: \.self) { Text("\($0) min").tag($0) } }.pickerStyle(.wheel)
                    Picker("s", selection: $s) { ForEach(0..<60, id: \.self) { Text("\($0) s").tag($0) } }.pickerStyle(.wheel)
                }.frame(height: 130)
            }.padding(16).v3Card()
            HStack(alignment: .firstTextBaseline) {
                Text("Allure").font(.headline); Spacer()
                Text(pace > 0 ? mmss(pace) + " /km" : "—").v3Rounded(30, .bold)
            }.padding(16).background(LinearGradient(colors: [Color.blue.opacity(0.25), V3C.card], startPoint: .topLeading, endPoint: .center), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            HStack { Text("Vitesse").foregroundStyle(.secondary); Spacer(); Text(total > 0 ? Fmt.num(km / total * 3600) + " km/h" : "—").v3Rounded(17) }.padding(16).v3Card()
            V3Header("Temps de passage")
            V3Group {
                ForEach(Array([1.0, 5, 10, 21.0975, 42.195].filter { $0 <= km + 0.001 }.enumerated()), id: \.offset) { i, d in
                    if i > 0 { V3Divider() }
                    HStack { Text(d == 21.0975 ? "Semi" : d == 42.195 ? "Marathon" : "\(Fmt.num(d, 0)) km"); Spacer(); Text(mmss(pace * d)).v3Rounded(17) }.padding(.horizontal, 16).frame(minHeight: 48)
                }
            }
        }
    }
}

// MARK: - Photos de progrès (prendre, importer, supprimer)

struct V3PhotosPage: View {
    let push: (V3Route) -> Void
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var item: PhotosPickerItem?
    @State private var camera = false
    @State private var zoom: V3Store.Photo?
    func send(_ img: UIImage) {
        let maxSide: CGFloat = 1600, sc = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * sc, height: img.size.height * sc)
        let r = UIGraphicsImageRenderer(size: size).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        guard let data = r.jpegData(compressionQuality: 0.85) else { return }
        ui.command("addphoto", "data:image/jpeg;base64," + data.base64EncodedString())
        Haptic.note(.success)
    }
    var body: some View {
        V3Page(title: "Mes photos") {
            Text("Une par mois, même endroit, même lumière, même tenue. Elles restent sur ton téléphone.").font(.footnote).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button { camera = true } label: { Label("Prendre", systemImage: "camera.fill") }.buttonStyle(V3PrimaryStyle(height: 50))
                PhotosPicker(selection: $item, matching: .images) {
                    Label("Importer", systemImage: "photo.on.rectangle").font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                }.buttonStyle(.plain).v3Glass(Capsule(), interactive: true)
            }
            if store.photos.count >= 2 {
                NavigationLink(value: V3Route.compare) { V3Row(leading: Image(systemName: "rectangle.split.2x1").foregroundStyle(V3C.accentSoft).frame(width: 34), title: "Comparer deux photos") }
                    .buttonStyle(V3PressStyle()).v3Card()
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(store.photos.reversed()) { p in
                    Button { zoom = p } label: {
                        Image(uiImage: p.image).resizable().scaledToFill().frame(height: 150).frame(maxWidth: .infinity).clipped()
                            .overlay(alignment: .bottomLeading) {
                                Text(Date(timeIntervalSince1970: p.t / 1000).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))))
                                    .font(.caption2.weight(.semibold)).padding(.horizontal, 7).padding(.vertical, 3).background(.black.opacity(0.5), in: Capsule()).padding(6)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }.buttonStyle(V3PressStyle())
                    .contextMenu { Button(role: .destructive) { ui.command("delphoto", p.k) } label: { Label("Supprimer", systemImage: "trash") } }
                }
            }
        }
        .onAppear { ui.command("photos") }
        .onChange(of: item) { _, it in
            guard let it else { return }
            Task { if let d = try? await it.loadTransferable(type: Data.self), let img = UIImage(data: d) { send(img) }; item = nil }
        }
        .fullScreenCover(isPresented: $camera) { CameraView { img in camera = false; if let img { send(img) } }.ignoresSafeArea() }
        .sheet(item: $zoom) { p in
            Image(uiImage: p.image).resizable().scaledToFit().padding().presentationDragIndicator(.visible).preferredColorScheme(V3C.scheme)
        }
    }
}

/// Appareil photo iOS.
struct CameraView: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void
    func makeCoordinator() -> Coord { Coord(done: done) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    final class Coord: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void
        init(done: @escaping (UIImage?) -> Void) { self.done = done }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { done(info[.originalImage] as? UIImage) }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
