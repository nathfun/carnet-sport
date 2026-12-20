import SwiftUI
import UniformTypeIdentifiers

private let fr = Locale(identifier: "fr_FR")
private let dayLetters: [(Int, String)] = [(1, "L"), (2, "M"), (3, "M"), (4, "J"), (5, "V"), (6, "S"), (0, "D")]
private let dayNames = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]

// MARK: - Une séance planifiée

/// Ce qui est prévu un jour donné : muscu (commencer, modifier) ou course et vélo (Strava, marquer comme faite).
struct V3PlanSheet: View {
    let item: V3.Slot
    var edit: ((String) -> Void)? = nil
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDel = false
    private var date: Date { Date(timeIntervalSince1970: item.at / 1000) }
    private var isPast: Bool { Calendar.current.startOfDay(for: date) <= Calendar.current.startOfDay(for: Date()) }

    var body: some View {
        let t = store.data?.templates.first { $0.id == item.sid }
        let ex = store.data?.models.first { $0.id == item.sid }?.ex ?? []
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        Text(Fmt.emoji(item.kind)).font(.system(size: 34))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(fr)).capitalized).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft)
                            Text([item.moment, item.repeat ? "chaque " + item.days.sorted { ($0 + 6) % 7 < ($1 + 6) % 7 }.map { dayNames[$0] }.joined(separator: ", ") : "une seule fois"].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if item.done { Label("Faite", systemImage: "checkmark.circle.fill").font(.subheadline.weight(.bold)).foregroundStyle(V3C.green) }
                    }
                    Text(item.name).font(.system(size: 26, weight: .heavy)).fixedSize(horizontal: false, vertical: true)
                    if !item.note.isEmpty { Text(item.note).font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                    if item.kind == "gym" {
                        if let t {
                            HStack(spacing: 16) {
                                BodyPair(muscles: t.muscles, height: 90)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("\(t.count) exercices · environ \(t.minutes) min").font(.subheadline.weight(.semibold))
                                    Text(t.muscles.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary)
                                }
                            }.padding(14).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                            if !ex.isEmpty {
                                V3Group {
                                    ForEach(Array(ex.enumerated()), id: \.offset) { i, e in
                                        if i > 0 { V3Divider(inset: 16) }
                                        HStack { Text(e.n).font(.subheadline.weight(.semibold)).lineLimit(1); Spacer(); Text("\(e.sets) × \(e.reps)").v3Rounded(14).foregroundStyle(.secondary) }
                                            .padding(.horizontal, 16).frame(minHeight: 44)
                                    }
                                }
                            }
                            if !item.done {
                                Button { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); dismiss(); ui.command("start", item.sid) } label: { Label("Commencer", systemImage: "play.fill") }
                                    .buttonStyle(V3PrimaryStyle(height: 52))
                            }
                            if let edit {
                                Button { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { edit(item.sid) } } label: {
                                    Label("Modifier la séance", systemImage: "slider.horizontal.3").font(.headline).frame(maxWidth: .infinity).frame(height: 48)
                                }.buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true)
                            }
                        } else {
                            Text("Cette séance a été supprimée de tes modèles.").foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Le suivi se fait dans Strava : la sortie arrive toute seule dans l'app.").font(.footnote).foregroundStyle(.secondary)
                        HStack(spacing: 10) {
                            Link(destination: URL(string: "https://www.strava.com/dashboard")!) {
                                Text("Ouvrir Strava").font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 50)
                                    .background(Color(red: 0.99, green: 0.3, blue: 0.01), in: Capsule())
                            }
                            if !item.done && isPast {
                                Button { UINotificationFeedbackGenerator().notificationOccurred(.success); ui.command("plandone", item.pid, extra: ["at": item.at]); dismiss() } label: {
                                    Text("Marquer faite").font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                                }.buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true)
                            }
                        }
                    }
                    HStack(spacing: 18) {
                        if item.repeat && !item.done {
                            Button("Pas cette fois") { ui.command("planskip", item.pid, extra: ["at": item.at]); dismiss() }
                        }
                        Spacer()
                        Button("Retirer de l'agenda", role: .destructive) { confirmDel = true }
                    }.font(.subheadline.weight(.semibold)).padding(.top, 6)
                }.padding(20)
            }
            .background(V3Background())
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("OK") { dismiss() }.fontWeight(.semibold) } }
            .confirmationDialog(item.repeat ? "Retirer cette séance de toutes les semaines ?" : "Retirer cette séance de l'agenda ?", isPresented: $confirmDel, titleVisibility: .visible) {
                Button("Retirer", role: .destructive) { ui.command("plandel", item.pid); dismiss() }
            }
        }
        .preferredColorScheme(V3C.scheme)
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Planifier une séance

struct V3PlanNew: View {
    var date: Date = Date()
    var sid: String = ""
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @Environment(\.dismiss) private var dismiss
    @State private var kind = "muscu"
    @State private var from = ""
    @State private var name = ""
    @State private var note = ""
    @State private var day = Date()
    @State private var weekly = false
    @State private var days: Set<Int> = []
    @State private var moment = "apm"
    @State private var ready = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    V3Header("Quel genre de séance ?")
                    HStack(spacing: 10) {
                        ForEach([("muscu", "🏋️", "Muscu"), ("run", "🏃", "Course"), ("bike", "🚴", "Vélo")], id: \.0) { k in
                            Button { UISelectionFeedbackGenerator().selectionChanged(); withAnimation(.spring(response: 0.3)) { kind = k.0 } } label: {
                                VStack(spacing: 4) { Text(k.1).font(.system(size: 28)); Text(k.2).font(.subheadline.weight(.semibold)) }
                                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                                    .foregroundStyle(kind == k.0 ? Color.white : V3C.ink)
                                    .background(kind == k.0 ? AnyShapeStyle(V3C.accentGradient) : AnyShapeStyle(V3C.card), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }.buttonStyle(V3PressStyle())
                        }
                    }
                    if kind == "muscu" {
                        V3Header("Partir de")
                        V3Group {
                            ForEach(Array(([("", "Une nouvelle séance vide", "")] + (store.data?.templates ?? []).map { ($0.id, $0.name, "\($0.count) exercices") }).enumerated()), id: \.offset) { i, t in
                                if i > 0 { V3Divider(inset: 50) }
                                Button { from = t.0 } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: from == t.0 ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(from == t.0 ? V3C.accent : .secondary)
                                        VStack(alignment: .leading, spacing: 1) { Text(t.1).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink); if !t.2.isEmpty { Text(t.2).font(.caption).foregroundStyle(.secondary) } }
                                        Spacer()
                                    }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                                }.buttonStyle(V3PressStyle())
                            }
                        }
                    }
                    V3Header(kind == "muscu" ? "Nom (facultatif)" : "La séance")
                    VStack(alignment: .leading, spacing: 10) {
                        TextField(kind == "muscu" ? (from.isEmpty ? "ex. Musculation · lundi" : "Laisse vide pour garder ce modèle") : (kind == "run" ? "ex. Fractionné 6 × 1000 m" : "ex. Sortie longue 80 km"), text: $name)
                        if kind != "muscu" {
                            Divider()
                            TextField("Détails (allure, récup, parcours…)", text: $note, axis: .vertical).lineLimit(2...5)
                        }
                    }.padding(16).v3Card()
                    V3Header("Quand")
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("", selection: $weekly) { Text("Une seule fois").tag(false); Text("Chaque semaine").tag(true) }.pickerStyle(.segmented)
                        if weekly {
                            HStack(spacing: 6) {
                                ForEach(dayLetters, id: \.0) { d in
                                    let on = days.contains(d.0)
                                    Button { UISelectionFeedbackGenerator().selectionChanged(); if on { days.remove(d.0) } else { days.insert(d.0) } } label: {
                                        Text(d.1).font(.subheadline.weight(.bold)).frame(maxWidth: .infinity).frame(height: 40)
                                            .foregroundStyle(on ? Color.white : V3C.ink).background(Circle().fill(on ? V3C.accent : V3C.fill))
                                    }.buttonStyle(.plain)
                                }
                            }
                        } else {
                            DatePicker("Date", selection: $day, displayedComponents: .date).environment(\.locale, fr)
                        }
                        V3Pills(options: [("matin", "Matin"), ("midi", "Midi"), ("apm", "Après-midi"), ("soir", "Soir")], selected: moment) { moment = $0 }
                    }.padding(16).v3Card()
                    Button(action: create) { Label("Ajouter à mon agenda", systemImage: "calendar.badge.plus") }
                        .buttonStyle(V3PrimaryStyle(height: 54)).disabled(weekly && days.isEmpty).opacity(weekly && days.isEmpty ? 0.5 : 1)
                }.padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(V3Background())
            .navigationTitle("Planifier").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } }
        }
        .preferredColorScheme(V3C.scheme)
        .onAppear {
            guard !ready else { return }; ready = true
            day = date; from = sid; days = [Calendar.current.component(.weekday, from: date) - 1]
            let h = Calendar.current.component(.hour, from: Date()); moment = h < 11 ? "matin" : h < 14 ? "midi" : h < 18 ? "apm" : "soir"
        }
    }
    func create() {
        let p: [String: Any] = ["kind": kind, "sid": kind == "muscu" ? from : "", "name": name, "note": note, "repeat": weekly ? "week" : "once",
                                "date": Calendar.current.startOfDay(for: day).timeIntervalSince1970 * 1000, "days": weekly ? Array(days) : [Calendar.current.component(.weekday, from: day) - 1], "moment": moment]
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        ui.command("plannew", "", extra: ["p": p])
        dismiss()
    }
}

// MARK: - Programme personnalisé

struct V3GeneratorPage: View {
    var done: () -> Void = {}
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var kind = "gym"
    @State private var goal = "muscle"
    @State private var level = "debutant"
    @State private var days: [Int] = [1, 3, 5]
    @State private var dur = 60
    @State private var eq = "machines"
    @State private var prio: Set<String> = []
    @State private var pain: Set<String> = []
    @State private var weeks = 8
    @State private var km = 60
    @State private var plan = true
    @State private var asked = false
    @State private var showOut = false
    @State private var confirmReplace = false
    @State private var applied = false

    var sports: [String] { store.genDef?.sports ?? ["gym", "run", "bike"] }
    func setKind(_ k: String) {
        kind = k; showOut = false
        switch k {
        case "run": goal = "10k"; days = [2, 4, 6]; weeks = 8
        case "bike": goal = "endu"; days = [6]; weeks = 8; km = 60
        default: goal = "muscle"; level = "debutant"; days = [1, 3, 5]; dur = 60; eq = "machines"; prio = []; pain = []
        }
    }
    var body: some View {
        V3Page(title: "Sur mesure") {
            Text("Réponds à quelques questions : l'app construit ton programme, que tu pourras modifier ensuite.").font(.subheadline).foregroundStyle(.secondary)
            if sports.count > 1 {
                HStack(spacing: 10) {
                    ForEach(sports, id: \.self) { k in
                        Button { UISelectionFeedbackGenerator().selectionChanged(); withAnimation(.spring(response: 0.3)) { setKind(k) } } label: {
                            VStack(spacing: 4) { Text(Fmt.emoji(k)).font(.system(size: 26)); Text(k == "gym" ? "Muscu" : k == "run" ? "Course" : "Vélo").font(.subheadline.weight(.semibold)) }
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .foregroundStyle(kind == k ? Color.white : V3C.ink)
                                .background(kind == k ? AnyShapeStyle(V3C.accentGradient) : AnyShapeStyle(V3C.card), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }.buttonStyle(V3PressStyle())
                    }
                }
            }
            if showOut, let o = store.genOut, o.kind == kind { preview(o) } else { form }
        }
        .onAppear { if !asked { asked = true; store.genOut = nil; ui.command("gendef") } }
        .onReceive(store.$genDef) { d in if let d, !d.sports.contains(kind), let f = d.sports.first { setKind(f) } }
        .onChange(of: store.genApplied) { _, _ in if applied { done() } }
        .confirmationDialog("Remplacer tes séances actuelles par ce programme ?", isPresented: $confirmReplace, titleVisibility: .visible) {
            Button("Remplacer", role: .destructive) { apply("replace") }
        } message: { Text("Tes modèles de séance actuels seront retirés. Ton historique ne bouge pas.") }
    }

    func q(_ title: String, _ note: String = "", _ content: some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content
            if !note.isEmpty { Text(note).font(.caption).foregroundStyle(.secondary) }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    func multi(_ opts: [(String, String)], _ sel: Binding<Set<String>>) -> some View {
        V3Flow(spacing: 8) {
            ForEach(opts, id: \.0) { o in
                let on = sel.wrappedValue.contains(o.0)
                Button { UISelectionFeedbackGenerator().selectionChanged(); if on { sel.wrappedValue.remove(o.0) } else { sel.wrappedValue.insert(o.0) } } label: {
                    Text(o.1).font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36)
                        .foregroundStyle(on ? Color.white : V3C.ink).background(Capsule().fill(on ? V3C.accent : V3C.fill))
                }.buttonStyle(.plain)
            }
        }
    }
    var daysPicker: some View {
        let maxN = kind == "gym" ? 5 : 4
        return q("Tes jours", "\(days.count) par semaine · \(maxN) maximum", HStack(spacing: 6) {
            ForEach(dayLetters, id: \.0) { d in
                let on = days.contains(d.0)
                Button {
                    UISelectionFeedbackGenerator().selectionChanged()
                    if on { if days.count > 1 { days.removeAll { $0 == d.0 } } } else if days.count < maxN { days.append(d.0) }
                } label: {
                    Text(d.1).font(.subheadline.weight(.bold)).frame(maxWidth: .infinity).frame(height: 40)
                        .foregroundStyle(on ? Color.white : V3C.ink).background(Circle().fill(on ? V3C.accent : V3C.fill))
                }.buttonStyle(.plain)
            }
        })
    }
    @ViewBuilder var form: some View {
        if kind == "gym" {
            q("Ton objectif", "", V3Pills(options: [("muscle", "💪 Prendre du muscle"), ("tone", "🔥 Tonifier, perdre du gras"), ("force", "🏋️ Gagner en force"), ("forme", "🌱 Remise en forme")], selected: goal) { goal = $0 })
            q("Ton niveau", "", V3Pills(options: [("debutant", "Débutant"), ("inter", "Quelques mois"), ("confirme", "Plus d'un an")], selected: level) { level = $0 })
            daysPicker
            q("Durée d'une séance", "", V3Pills(options: [45, 60, 75, 90].map { ("\($0)", "\($0) min") }, selected: "\(dur)") { dur = Int($0) ?? 60 })
            q("Ton matériel", "Les machines guident le mouvement : plus sûr quand on s'entraîne seul.", V3Pills(options: [("machines", "⚙️ Machines et poulies"), ("all", "🏋️ Tout (haltères, barres…)")], selected: eq) { eq = $0 })
            q("Zones prioritaires", "Facultatif : une série et un exercice de plus pour ces zones.", multi(["Pecs", "Dos", "Épaules", "Bras", "Jambes", "Fessiers", "Abdos"].map { ($0, $0) }, $prio))
            q("Des douleurs ?", "Les exercices qui les sollicitent le plus sont écartés. En cas de douleur, demande l'avis d'un médecin.", multi([("genoux", "Genoux"), ("dos", "Bas du dos"), ("épaules", "Épaules")], $pain))
        } else if kind == "run" {
            q("Ton objectif", "", V3Pills(options: [("start", "🌱 Courir 30 min"), ("5k", "5 km"), ("10k", "10 km"), ("pace", "⚡ Améliorer mon allure"), ("semi", "Semi-marathon")], selected: goal) { goal = $0 })
            daysPicker
            q("Durée du plan", store.genDef.map { !$0.goal.isEmpty ? "Allures calculées sur ton objectif de \($0.goal)/km\($0.ref ? " et tes dernières courses" : "")." : $0.ref ? "Allures calculées sur tes dernières courses." : "Sans course enregistrée, le plan parle en sensations." } ?? "",
              V3Pills(options: [6, 8, 10, 12].map { ("\($0)", "\($0) semaines") }, selected: "\(weeks)") { weeks = Int($0) ?? 8 })
        } else {
            q("Ton objectif", "", V3Pills(options: [("endu", "🛣️ Rouler plus longtemps"), ("speed", "⚡ Rouler plus vite"), ("climb", "⛰️ Mieux grimper")], selected: goal) { goal = $0 })
            q("Distance de ta grande sortie", "", V3Pills(options: [40, 60, 80, 100, 150].map { ("\($0)", "\($0) km") }, selected: "\(km)") { km = Int($0) ?? 60 })
            daysPicker
            q("Durée du plan", "", V3Pills(options: [6, 8, 10, 12].map { ("\($0)", "\($0) semaines") }, selected: "\(weeks)") { weeks = Int($0) ?? 8 })
        }
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            var o: [String: Any] = ["kind": kind, "goal": goal, "days": days]
            if kind == "gym" { o["level"] = level; o["dur"] = dur; o["eq"] = eq; o["prio"] = Array(prio); o["pain"] = Array(pain) }
            else { o["weeks"] = weeks; if kind == "bike" { o["km"] = km } }
            store.genOut = nil
            ui.command("gen", "", extra: ["o": o])
            withAnimation(.spring(response: 0.4)) { showOut = true }
        } label: { Label("Créer mon programme", systemImage: "sparkles") }.buttonStyle(V3PrimaryStyle(height: 54))
    }
    @ViewBuilder func preview(_ o: V3Store.GenOut) -> some View {
        if let sess = o.sess {
            Text("\(sess.count) séances, le \(o.days.map { dayNames[$0] }.joined(separator: ", ")). Tu pourras tout modifier ensuite.").font(.subheadline).foregroundStyle(.secondary)
            ForEach(Array(sess.enumerated()), id: \.offset) { _, s in
                VStack(alignment: .leading, spacing: 8) {
                    HStack { Text(s.name).font(.headline); Spacer(); Text(dayNames[s.day].capitalized).font(.caption.weight(.bold)).padding(.horizontal, 10).frame(height: 24).background(V3C.accent.opacity(0.2), in: Capsule()) }
                    if !s.sub.isEmpty { Text(s.sub).font(.caption).foregroundStyle(.secondary) }
                    ForEach(Array(s.ex.enumerated()), id: \.offset) { i, e in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(i + 1)").v3Rounded(13).foregroundStyle(V3C.accentSoft).frame(width: 18)
                            VStack(alignment: .leading, spacing: 1) { Text(e.n).font(.subheadline.weight(.semibold)); Text("\(e.sets) × \(e.reps) · repos \(e.rest) s").font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            }
            Toggle(isOn: $plan) { Text("Planifier ces séances chaque semaine").font(.subheadline.weight(.semibold)) }.padding(16).v3Card()
            Button { apply("add") } label: { Label("Ajouter à mes séances", systemImage: "plus") }.buttonStyle(V3PrimaryStyle(height: 52))
            Button { confirmReplace = true } label: { Text("Remplacer mes séances").font(.headline).frame(maxWidth: .infinity).frame(height: 48) }
                .buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true)
        } else if let weeksOut = o.weeks {
            Text("\(weeksOut.count) semaines à partir du \(Date(timeIntervalSince1970: (o.first ?? 0) / 1000).formatted(.dateTime.weekday(.wide).day().month(.wide).locale(fr))). Chaque sortie apparaît dans ton calendrier et sur l'accueil le jour J.")
                .font(.subheadline).foregroundStyle(.secondary)
            ForEach(Array(weeksOut.enumerated()), id: \.offset) { wi, w in
                VStack(alignment: .leading, spacing: 8) {
                    Text("Semaine \(wi + 1)").font(.headline)
                    ForEach(Array(w.enumerated()), id: \.offset) { _, s in
                        HStack(alignment: .top, spacing: 10) {
                            Text(String(dayNames[s.d].prefix(3)).capitalized).font(.caption.weight(.bold)).foregroundStyle(V3C.accentSoft).frame(width: 34, alignment: .leading)
                            Text(s.t).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            }
            Button { apply("plan") } label: { Label("Ajouter à mon calendrier", systemImage: "calendar.badge.plus") }.buttonStyle(V3PrimaryStyle(height: 52))
        } else {
            ProgressView().frame(maxWidth: .infinity, minHeight: 120)
        }
        Button { withAnimation(.spring(response: 0.4)) { showOut = false } } label: { Label("Modifier mes réponses", systemImage: "chevron.left").font(.subheadline.weight(.semibold)) }
            .foregroundStyle(V3C.accentSoft).padding(.top, 4)
    }
    func apply(_ mode: String) {
        applied = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        ui.command("genapply", mode, extra: ["plan": plan])
    }
}

// MARK: - Sauvegarde et import

struct V3BackupSection: View {
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @State private var withMedia = true
    @State private var busy = false
    @State private var importing = false
    @State private var share: URL?
    @State private var message = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Une copie de secours de toutes tes données dans un fichier : utile si tu n'as pas la synchro, ou pour la garder dans Fichiers ou iCloud Drive. À l'import, rien n'est dupliqué.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Toggle("Inclure mes photos et vidéos", isOn: $withMedia).font(.subheadline)
            HStack(spacing: 10) {
                Button {
                    busy = true; message = ""; store.backupError = false
                    ui.command("backup", "", extra: ["media": withMedia])
                } label: {
                    HStack(spacing: 6) { if busy { ProgressView() }; Text(busy ? "Préparation…" : "Exporter") }.font(.headline).frame(maxWidth: .infinity).frame(height: 46)
                }.buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true).disabled(busy)
                Button { importing = true } label: { Text("Importer").font(.headline).frame(maxWidth: .infinity).frame(height: 46) }
                    .buttonStyle(.plain).foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true).disabled(busy)
            }
            if !message.isEmpty { Text(message).font(.footnote.weight(.semibold)).foregroundStyle(V3C.accentSoft) }
        }
        .padding(16).v3Card()
        .onChange(of: store.backupFile) { _, u in guard busy, let u else { return }; busy = false; share = u }
        .onChange(of: store.backupError) { _, e in if e { busy = false; message = "L'export n'a pas marché, réessaie." } }
        .onChange(of: store.restored) { _, r in
            guard let r else { return }; busy = false
            message = r.ok ? "Données importées\(r.media > 0 ? ", avec \(r.media) photo(s) ou vidéo(s)" : "")." : "Ce fichier n'est pas une sauvegarde de l'app."
            UINotificationFeedbackGenerator().notificationOccurred(r.ok ? .success : .error)
        }
        .sheet(item: Binding(get: { share.map { IDBox(id: $0.path) } }, set: { if $0 == nil { share = nil } })) { b in
            ActivitySheet(url: URL(fileURLWithPath: b.id)).presentationDetents([.medium, .large])
                .onDisappear { message = store.backupCount > 0 ? "Exporté avec \(store.backupCount) photo(s) ou vidéo(s)." : "Fichier exporté." }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .data]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { message = "Impossible de lire ce fichier."; return }
            busy = true; message = ""; store.restored = nil
            var parts: [String] = []; var i = text.startIndex
            while i < text.endIndex { let j = text.index(i, offsetBy: 1_000_000, limitedBy: text.endIndex) ?? text.endIndex; parts.append(String(text[i..<j])); i = j }
            if parts.isEmpty { parts = [""] }
            for (k, part) in parts.enumerated() { ui.command("restorechunk", "", extra: ["i": k, "n": parts.count, "s": part]) }
        }
    }
}

/// Feuille de partage d'iOS (AirDrop, Fichiers, mail…).
struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    init(url: URL) { items = [url] }
    init(text: String) { items = [text] }
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}
