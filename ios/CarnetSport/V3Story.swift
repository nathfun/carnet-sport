import SwiftUI
import Combine

private let fr = Locale(identifier: "fr_FR")

// MARK: - Objectifs personnels

struct V3GoalsSection: View {
    let d: V3
    @ObservedObject var ui = PhoneUI.shared
    @State private var adding = false
    @State private var toDelete: V3.Goal?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                V3Header("Mes objectifs")
                Spacer()
                Button { adding = true } label: { Label("Objectif", systemImage: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft) }.buttonStyle(.plain)
            }
            if d.goals.isEmpty {
                Button { adding = true } label: {
                    HStack(spacing: 12) {
                        Text("🎯").font(.system(size: 28))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Fixe-toi un objectif").font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink)
                            Text("100 kg au développé, 10 km sous 45 min, un poids…").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(16).v3Card()
                }.buttonStyle(V3PressStyle())
            }
            ForEach(d.goals) { g in
                card(g).contextMenu { Button(role: .destructive) { toDelete = g } label: { Label("Supprimer l'objectif", systemImage: "trash") } }
            }
        }
        .sheet(isPresented: $adding) { V3GoalNew(d: d).presentationDetents([.large]) }
        .confirmationDialog("Supprimer cet objectif ?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }), titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { if let g = toDelete { ui.command("goaldel", g.id) } }
        }
    }
    func card(_ g: V3.Goal) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Text(g.type == "lift" ? "🏋️" : g.type == "run" ? "🏃" : "⚖️").font(.system(size: 24))
                VStack(alignment: .leading, spacing: 2) {
                    Text(g.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                    Text(g.done ? "🎉 Objectif atteint !" : g.eta > 0 ? "À ce rythme : vers " + Date(timeIntervalSince1970: g.eta / 1000).formatted(.dateTime.month(.wide).year().locale(fr)) : "Continue, la tendance va se dessiner")
                        .font(.caption.weight(g.done ? .bold : .regular)).foregroundStyle(g.done ? V3C.green : .secondary)
                }
                Spacer()
                Text("\(g.pct) %").v3Rounded(20, .bold).foregroundStyle(g.done ? V3C.green : V3C.accentSoft)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(V3C.fill)
                    Capsule().fill(g.done ? AnyShapeStyle(V3C.green) : AnyShapeStyle(V3C.accentGradient)).frame(width: max(10, geo.size.width * CGFloat(g.pct) / 100))
                }
            }.frame(height: 10)
            HStack {
                Text(g.startTxt.isEmpty ? "" : "Départ \(g.startTxt)").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Text("Maintenant \(g.curTxt) → \(g.tgtTxt)").font(.caption2.weight(.semibold))
            }
        }.padding(16).v3Card()
    }
}

struct V3GoalNew: View {
    let d: V3
    @ObservedObject var ui = PhoneUI.shared
    @Environment(\.dismiss) private var dismiss
    @State private var type = "lift"
    @State private var ex = ""
    @State private var kg = 100.0
    @State private var dist = "10k"
    @State private var min = 45
    @State private var sec = 0
    @State private var weight = 70.0
    @State private var q = ""
    var exos: [V3.ExoItem] { d.pv.gym?.exos ?? [] }
    func recKg(_ id: String) -> Double? { exos.first { $0.id == id }.flatMap { Double($0.rec.split(separator: " ").first?.replacingOccurrences(of: ",", with: ".") ?? "") } }
    /// Toute la bibliothèque (machines et poids libres), tes exercices déjà faits en premier.
    var choices: [(String, String, String)] {
        let norm: (String) -> String = { $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current) }
        let k = norm(q.trimmingCharacters(in: .whitespaces))
        let done = exos.map { ($0.id, $0.n, $0.rec.isEmpty ? $0.m : "record " + $0.rec) }
        let ids = Set(done.map(\.0))
        let rest = d.lib.filter { !ids.contains($0.id) }.map { ($0.id, $0.n, [$0.m, $0.eq].filter { !$0.isEmpty }.joined(separator: " · ")) }
        let all = done + rest
        return k.isEmpty ? all : all.filter { norm($0.1 + " " + $0.2).contains(k) }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("", selection: $type) { Text("Une charge").tag("lift"); Text("Une course").tag("run"); Text("Un poids").tag("weight") }.pickerStyle(.segmented)
                    if type == "lift" {
                        V3Header("L'exercice")
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                            TextField("Chercher un exercice (ex. développé couché)", text: $q).autocorrectionDisabled()
                        }.padding(.horizontal, 14).frame(height: 44).v3Glass(Capsule())
                        V3Group {
                            ForEach(Array(choices.prefix(40).enumerated()), id: \.element.0) { i, e in
                                if i > 0 { V3Divider(inset: 50) }
                                Button { ex = e.0; if let r = recKg(e.0) { kg = (r / 2.5 + 2).rounded() * 2.5 } } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: ex == e.0 ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(ex == e.0 ? V3C.accent : .secondary)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(e.1).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(1)
                                            Text(e.2).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                        Spacer()
                                    }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
                                }.buttonStyle(V3PressStyle())
                            }
                        }
                        stepper("Objectif", "\(Fmt.num(kg)) kg", { kg = max(2.5, kg - 2.5) }, { kg += 2.5 })
                    } else if type == "run" {
                        V3Header("La distance")
                        V3Pills(options: [("5k", "5 km"), ("10k", "10 km"), ("semi", "Semi-marathon")], selected: dist) { dist = $0; min = $0 == "5k" ? 25 : $0 == "10k" ? 50 : 110 }
                        stepper("En moins de", "\(min / 60 > 0 ? "\(min / 60) h " : "")\(min % 60) min \(sec > 0 ? "\(sec) s" : "")", { if min > 10 { min -= 1 } }, { min += 1 })
                        stepper("Secondes", "\(sec) s", { sec = (sec + 45) % 60 }, { sec = (sec + 15) % 60 })
                        Text("Calculé avec ta meilleure course assez longue, ramenée à la distance.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        stepper("Poids visé", "\(Fmt.num(weight)) kg", { weight = max(35, weight - 0.5) }, { weight += 0.5 })
                    }
                    Button {
                        var g: [String: Any] = ["type": type]
                        switch type { case "lift": g["ex"] = ex; g["target"] = kg; case "run": g["dist"] = dist; g["target"] = min * 60 + sec; default: g["target"] = weight }
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        ui.command("goaladd", "", extra: ["g": g]); dismiss()
                    } label: { Label("Créer l'objectif", systemImage: "target") }
                    .buttonStyle(V3PrimaryStyle(height: 52)).disabled(type == "lift" && ex.isEmpty).opacity(type == "lift" && ex.isEmpty ? 0.5 : 1)
                }.padding(20)
            }
            .background(V3Background())
            .navigationTitle("Nouvel objectif").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } }
        }
        .preferredColorScheme(V3C.scheme)
        .onAppear { if d.me.weight > 0 { weight = (d.me.weight * 2).rounded() / 2 } }
    }
    func stepper(_ t: String, _ v: String, _ minus: @escaping () -> Void, _ plus: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) { Text(t).font(.caption).foregroundStyle(.secondary); Text(v).v3Rounded(24, .bold) }
            Spacer()
            V3RoundButton(symbol: "minus", size: 40) { UISelectionFeedbackGenerator().selectionChanged(); minus() }
            V3RoundButton(symbol: "plus", size: 40) { UISelectionFeedbackGenerator().selectionChanged(); plus() }
        }.padding(16).v3Card()
    }
}

// MARK: - Bilans : liste et bannière

struct V3RecapsRow: View {
    let d: V3
    @State private var open: V3.RecapRef?
    var body: some View {
        if !d.recaps.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                V3Header("Mes bilans")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(d.recaps) { r in
                            Button { UIImpactFeedbackGenerator(style: .light).impactOccurred(); open = r } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(r.kind == "year" ? "🎁" : "📅").font(.system(size: 26))
                                    Text(r.label.prefix(1).uppercased() + r.label.dropFirst()).font(.subheadline.weight(.bold)).foregroundStyle(r.kind == "year" ? Color.white : V3C.ink).lineLimit(2)
                                    if r.hot { Text("Nouveau").font(.caption2.weight(.heavy)).foregroundStyle(r.kind == "year" ? Color.white : V3C.accentSoft) }
                                }
                                .padding(14).frame(width: 130, height: 120, alignment: .topLeading)
                                .background(r.kind == "year" ? AnyShapeStyle(LinearGradient(colors: V3C.gradient, startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(V3C.card), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }.buttonStyle(V3PressStyle())
                        }
                    }
                }
            }
            .fullScreenCover(item: $open) { V3Story(ref: $0) }
        }
    }
}

/// Bannière d'accueil quand un bilan est tout frais (année en décembre et début janvier, mois les 7 premiers jours).
struct V3RecapBanner: View {
    let d: V3
    @State private var open: V3.RecapRef?
    @AppStorage("recapSeen") private var seen = ""
    var body: some View {
        if let r = d.recaps.first(where: { $0.hot }), seen != r.id {
            Button { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); open = r } label: {
                HStack(spacing: 12) {
                    Text(r.kind == "year" ? "🎁" : "📅").font(.system(size: 32))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.kind == "year" ? "\(r.label) est prête" : "Ton bilan de \(r.label)").font(.headline).foregroundStyle(.white)
                        Text("Tes chiffres, tes records, ton profil : touche pour découvrir").font(.caption).foregroundStyle(.white.opacity(0.85))
                    }
                    Spacer()
                    Image(systemName: "play.fill").foregroundStyle(.white)
                }
                .padding(16).frame(maxWidth: .infinity)
                .background(LinearGradient(colors: V3C.gradient, startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Button { withAnimation { seen = r.id } } label: { Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(.white.opacity(0.8)).padding(10) }
                }
            }
            .buttonStyle(V3PressStyle())
        }
        // la story reste ouverte même si la bannière disparaît ensuite
        Color.clear.frame(height: 0)
            .fullScreenCover(item: $open, onDismiss: { if let r = d.recaps.first(where: { $0.hot }) { withAnimation { seen = r.id } } }) { V3Story(ref: $0) }
    }
}

// MARK: - La story

/// Bilan en plein écran, page par page comme une story : toucher à droite = suivant, à gauche = précédent, appui long = pause.
struct V3Story: View {
    let ref: V3.RecapRef
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var progress = 0.0
    @State private var paused = false
    @State private var shareImage: UIImage?
    private let tick = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()
    private let length = 6.0

    var r: V3Store.Recap? { store.recap.flatMap { $0.kind == ref.kind && $0.y == ref.y && ($0.kind == "year" || $0.m == ref.m) ? $0 : nil } }

    enum Slide: Hashable { case intro, total, lift, fav, cardio, records, regular, months, profile, card }
    func slides(_ r: V3Store.Recap) -> [Slide] {
        var s: [Slide] = [.intro, .total]
        if r.total == 0 { return [.intro, .total, .card] }
        if r.vol > 0 { s.append(.lift) }
        if !r.fav.isEmpty { s.append(.fav) }
        if r.kmR + r.kmB > 0 { s.append(.cardio) }
        if r.prCount > 0 { s.append(.records) }
        s.append(.regular)
        if r.kind == "year" && r.months.filter({ $0 > 0 }).count > 1 { s.append(.months) }
        s += [.profile, .card]
        return s
    }

    var body: some View {
        ZStack {
            if let r {
                let ss = slides(r)
                StoryBackground(seed: page).ignoresSafeArea()
                slideView(ss[min(page, ss.count - 1)], r).id(page)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 1.04)), removal: .opacity))
                    .padding(.horizontal, 26).padding(.top, 70).padding(.bottom, 60)
                // zones de toucher
                HStack(spacing: 0) {
                    Color.clear.contentShape(Rectangle()).onTapGesture { go(-1, ss.count) }
                    Color.clear.contentShape(Rectangle()).onTapGesture { go(1, ss.count) }.frame(maxWidth: .infinity)
                }
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.25).onChanged { _ in paused = true }.onEnded { _ in paused = false })
                .allowsHitTesting(ss[min(page, ss.count - 1)] != .card)
                VStack {
                    HStack(spacing: 4) {
                        ForEach(0..<ss.count, id: \.self) { i in
                            GeometryReader { g in
                                Capsule().fill(.white.opacity(0.3))
                                    .overlay(alignment: .leading) { Capsule().fill(.white).frame(width: g.size.width * (i < page ? 1 : i == page ? min(1, max(0, progress)) : 0)) }
                            }.frame(height: 3)
                        }
                    }
                    HStack {
                        Text("Antares · " + (r.kind == "year" ? "\(r.y)" : r.label)).font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                        Spacer()
                        Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).padding(8) }
                    }
                    Spacer()
                }.padding(.horizontal, 14).padding(.top, 8)
                .onReceive(tick) { _ in
                    guard !paused, ss[min(page, ss.count - 1)] != .card else { return }
                    progress += 0.05 / length
                    if progress >= 1 { go(1, ss.count) }
                }
            } else {
                StoryBackground(seed: 0).ignoresSafeArea()
                ProgressView().tint(.white).controlSize(.large)
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .onAppear { ui.command("recap", "", extra: ["kind": ref.kind, "y": ref.y, "m": ref.m]) }
    }

    func go(_ step: Int, _ count: Int) {
        let n = page + step
        if n < 0 { progress = 0; return }
        if n >= count { dismiss(); return }
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.easeInOut(duration: 0.35)) { page = n }
        progress = 0
    }

    // MARK: pages

    @ViewBuilder func slideView(_ s: Slide, _ r: V3Store.Recap) -> some View {
        let year = r.kind == "year"
        switch s {
        case .intro:
            VStack(alignment: .leading, spacing: 14) {
                Spacer()
                Text(year ? "🎁" : "📅").font(.system(size: 80))
                Text(year ? "Ton année \(r.y)" : "Ton mois de " + r.label).font(.system(size: 44, weight: .black)).fixedSize(horizontal: false, vertical: true)
                Text(year ? "Douze mois de sueur, de fonte et de kilomètres. On regarde ça ensemble ?" : "Ce que tu as accompli ce mois-ci, en quelques pages.").font(.title3.weight(.medium)).opacity(0.9)
                Spacer(); Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .total:
            big(r.total == 0 ? "Pas encore de séance" : "Tu t'es entraîné", r.total, r.total > 1 ? "séances" : "séance",
                r.total == 0 ? "Ta prochaine période sera la bonne 💪" : "Soit \(r.hours) heures d'effort, sur \(r.actDays) jours actifs.")
        case .lift:
            let t = r.vol / 1000
            big("Tu as soulevé", t, "tonnes", t >= 6 ? "L'équivalent de \(Fmt.num(t / 6, 1)) éléphant\(t >= 12 ? "s" : "") d'Afrique 🐘" : "L'équivalent de \(Fmt.num(t / 1.4, 1)) voiture\(t >= 2.8 ? "s" : "") citadine\(t >= 2.8 ? "s" : "") 🚗", decimals: t < 100 ? 1 : 0)
        case .fav:
            VStack(alignment: .leading, spacing: 18) {
                Spacer()
                Text("Tes exercices préférés").font(.title2.weight(.bold)).opacity(0.9)
                ForEach(Array(r.fav.enumerated()), id: \.offset) { i, f in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text("\(i + 1)").font(.system(size: 44, weight: .black, design: .rounded)).frame(width: 40)
                        VStack(alignment: .leading, spacing: 2) { Text(f.n).font(.title3.weight(.bold)).fixedSize(horizontal: false, vertical: true); Text("\(f.sets) séries").font(.subheadline).opacity(0.8) }
                    }
                }
                if !r.topMuscle.isEmpty {
                    HStack(spacing: 14) {
                        BodyPair(muscles: [r.topMuscle], height: 90)
                        Text("Ton muscle le plus travaillé : **\(r.topMuscle)**").font(.headline)
                    }.padding(.top, 8)
                }
                Spacer(); Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .cardio:
            VStack(alignment: .leading, spacing: 16) {
                Spacer()
                Text("Et côté cardio").font(.title2.weight(.bold)).opacity(0.9)
                if r.kmR > 0 { line("🏃", Fmt.num(r.kmR, 0) + " km", "à pied" + (r.longRun > 0 ? ", dont \(Fmt.num(r.longRun)) km d'une traite" : "")) }
                if r.kmB > 0 { line("🚴", Fmt.num(r.kmB, 0) + " km", "à vélo" + (r.longBike > 0 ? ", plus longue sortie \(Fmt.num(r.longBike, 0)) km" : "")) }
                if r.elev > 0 { line("⛰️", Fmt.num(r.elev, 0) + " m", "de dénivelé, soit \(Fmt.num(r.elev / 330, 1)) fois la tour Eiffel") }
                Spacer(); Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .records:
            VStack(alignment: .leading, spacing: 14) {
                Spacer()
                Text("🏆").font(.system(size: 70))
                Text("\(r.prCount) record\(r.prCount > 1 ? "s" : "") battu\(r.prCount > 1 ? "s" : "")").font(.system(size: 42, weight: .black)).fixedSize(horizontal: false, vertical: true)
                ForEach(Array(r.prs.prefix(5).enumerated()), id: \.offset) { _, p in Text("• " + p).font(.headline).opacity(0.9) }
                Spacer(); Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .regular:
            VStack(alignment: .leading, spacing: 16) {
                Spacer()
                Text("Ta régularité").font(.title2.weight(.bold)).opacity(0.9)
                if r.streak > 0 { line("🔥", "\(r.streak) semaine\(r.streak > 1 ? "s" : "")", "d'affilée avec ton objectif tenu") }
                if !r.bestDay.isEmpty { line("📆", r.bestDay.capitalized, "ton jour préféré pour t'entraîner") }
                if !r.moment.isEmpty { line("⏰", r.moment.prefix(1).uppercased() + r.moment.dropFirst(), "ton moment de la journée") }
                Spacer(); Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .months:
            VStack(alignment: .leading, spacing: 16) {
                Spacer()
                Text("Ton mois le plus fort").font(.title2.weight(.bold)).opacity(0.9)
                Text(r.bestMonthName.capitalized).font(.system(size: 52, weight: .black))
                let mx = max(1, r.months.max() ?? 1)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(r.months.enumerated()), id: \.offset) { i, v in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 5).fill(i == r.bestMonth ? Color.white : Color.white.opacity(0.35)).frame(height: max(4, CGFloat(v) / CGFloat(mx) * 160))
                            Text(["J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"][i]).font(.caption2.weight(.bold)).opacity(0.8)
                        }
                    }
                }.frame(height: 190, alignment: .bottom)
                Spacer(); Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .profile:
            VStack(spacing: 16) {
                Spacer()
                Text("Ton profil \(year ? "de l'année" : "du mois")").font(.title3.weight(.bold)).opacity(0.9)
                Text(r.profile.e).font(.system(size: 110))
                Text(r.profile.t).font(.system(size: 40, weight: .black)).multilineTextAlignment(.center)
                Text(r.profile.d).font(.title3).opacity(0.9).multilineTextAlignment(.center)
                Spacer(); Spacer()
            }.frame(maxWidth: .infinity)
        case .card:
            VStack(spacing: 18) {
                Spacer()
                RecapCard(r: r).shadow(color: .black.opacity(0.35), radius: 24, y: 10)
                if let img = shareImage {
                    ShareLink(item: Image(uiImage: img), preview: SharePreview("Mon bilan Antares", image: Image(uiImage: img))) {
                        Label("Partager", systemImage: "square.and.arrow.up").font(.headline).foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 52).background(.white, in: Capsule())
                    }
                }
                Button { page = 0; progress = 0 } label: { Text("Revoir depuis le début").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.9)) }
                Spacer()
            }
            .onAppear {
                let rd = ImageRenderer(content: RecapCard(r: r).frame(width: 360)); rd.scale = 3
                shareImage = rd.uiImage
            }
        }
    }

    func big(_ top: String, _ value: Double, _ unit: String, _ bottom: String, decimals: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Spacer()
            Text(top).font(.title2.weight(.bold)).opacity(0.9)
            CountUp(value: value, decimals: decimals).font(.system(size: 96, weight: .black, design: .rounded)).minimumScaleFactor(0.5).lineLimit(1)
            Text(unit).font(.system(size: 34, weight: .heavy))
            Text(bottom).font(.title3.weight(.medium)).opacity(0.9).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            Spacer(); Spacer()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    func big(_ top: String, _ value: Int, _ unit: String, _ bottom: String) -> some View { big(top, Double(value), unit, bottom) }
    func line(_ e: String, _ v: String, _ l: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(e).font(.system(size: 38))
            VStack(alignment: .leading, spacing: 2) { Text(v).font(.system(size: 34, weight: .black, design: .rounded)); Text(l).font(.headline).opacity(0.85).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

/// Le chiffre qui défile jusqu'à sa valeur.
private struct CountUp: View {
    let value: Double
    var decimals = 0
    @State private var shown = 0.0
    var body: some View {
        Text(decimals > 0 ? Fmt.num(shown, decimals) : Fmt.num(shown, 0))
            .contentTransition(.numericText(value: shown))
            .onAppear {
                let steps = 24
                for i in 1...steps {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15 + Double(i) * 0.045) {
                        withAnimation(.snappy(duration: 0.12)) { shown = value * (1 - pow(1 - Double(i) / Double(steps), 3)) }
                    }
                }
            }
    }
}

/// Fond animé aux couleurs choisies, qui change à chaque page.
private struct StoryBackground: View {
    let seed: Int
    @State private var move = false
    var body: some View {
        let g = V3C.gradient
        let a = g[seed % g.count], b = g[(seed + 1) % g.count], c = g[(seed + 2) % g.count]
        ZStack {
            LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(c.opacity(0.7)).frame(width: 420).blur(radius: 90).offset(x: move ? 120 : -120, y: move ? -260 : -120)
            Circle().fill(Color.black.opacity(0.25)).frame(width: 380).blur(radius: 100).offset(x: move ? -100 : 140, y: move ? 300 : 200)
        }
        .animation(.easeInOut(duration: 6).repeatForever(autoreverses: true), value: move)
        .animation(.easeInOut(duration: 0.6), value: seed)
        .onAppear { move = true }
    }
}

/// La carte récapitulative à partager.
struct RecapCard: View {
    let r: V3Store.Recap
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("ANTARES").font(.system(size: 13, weight: .heavy)).tracking(2)
                Spacer()
                Text(r.kind == "year" ? "MON ANNÉE \(r.y)" : r.label.uppercased()).font(.system(size: 13, weight: .heavy))
            }.opacity(0.9)
            HStack(spacing: 10) { Text(r.profile.e).font(.system(size: 44)); VStack(alignment: .leading) { Text(r.profile.t).font(.title2.weight(.black)); Text(r.profile.d).font(.caption).opacity(0.85) } }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 12) {
                cell("\(r.total)", "séances")
                cell("\(r.hours) h", "d'effort")
                if r.vol > 0 { cell(Fmt.num(r.vol / 1000, 1) + " t", "soulevées") }
                if r.kmR + r.kmB > 0 { cell(Fmt.num(r.kmR + r.kmB, 0) + " km", "course et vélo") }
                if r.prCount > 0 { cell("\(r.prCount) 🏆", "records") }
                if r.streak > 0 { cell("\(r.streak) 🔥", "semaines d'affilée") }
            }
            if let f = r.fav.first { Text("Exercice préféré : **\(f.n)**").font(.footnote) }
        }
        .foregroundStyle(.white)
        .padding(22)
        .background(LinearGradient(colors: V3C.gradient, startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
    func cell(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(v).font(.system(size: 26, weight: .black, design: .rounded)); Text(l).font(.caption).opacity(0.85) }
    }
}
