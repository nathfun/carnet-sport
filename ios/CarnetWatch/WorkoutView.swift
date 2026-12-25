import SwiftUI
import WatchKit

// MARK: - Mode séance : l'exercice au centre, la charge à gauche, les répétitions à droite, tes séries en dessous

/// Image de chaque exercice (ta photo, sinon le mannequin), demandée une fois à l'iPhone puis gardée sur la montre.
final class WatchImages: ObservableObject {
    static let shared = WatchImages()
    struct Item { let image: UIImage; let photo: Bool }
    @Published private(set) var items: [String: Item] = [:]
    private var asked: [String: Date] = [:]
    private let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("exos", isDirectory: true)

    private func file(_ id: String, _ palette: String) -> URL {
        let safe = (id + "-" + palette).unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? String($0) : "_" }.joined()
        return dir.appendingPathComponent(safe)
    }
    func load(_ id: String) {
        guard !id.isEmpty else { return }
        let palette = WTheme.key, f = file(id, palette)
        if items[id] == nil {
            for (ext, photo) in [("jpg", true), ("png", false)] {
                if let d = try? Data(contentsOf: f.appendingPathExtension(ext)), let i = UIImage(data: d) { items[id] = Item(image: i, photo: photo); break }
            }
        }
        // une demande par exercice et par heure au plus : la photo a pu changer
        if let last = asked[id], Date().timeIntervalSince(last) < (items[id] == nil ? 20 : 3600) { return }
        asked[id] = Date()
        WatchModel.shared.askImage(id) { data, photo in
            guard let i = UIImage(data: data) else { return }
            try? FileManager.default.createDirectory(at: self.dir, withIntermediateDirectories: true)
            for ext in ["jpg", "png"] { try? FileManager.default.removeItem(at: f.appendingPathExtension(ext)) }
            try? data.write(to: f.appendingPathExtension(photo ? "jpg" : "png"))
            self.items[id] = Item(image: i, photo: photo)
        }
    }
    func reset() { items = [:]; asked = [:] }
}

private struct ExerciseImage: View {
    let id: String
    let height: CGFloat
    @ObservedObject private var store = WatchImages.shared
    var body: some View {
        Group {
            if ExoDemos.shared.has(id) { ExoDemo(id: id, fps: 20) } // le même dessin animé que sur l'iPhone, gardé dans la montre
            else if let i = store.items[id] {
                if i.photo {
                    Image(uiImage: i.image).resizable().scaledToFill().frame(width: height * 0.84, height: height * 0.92)
                        .clipShape(RoundedRectangle(cornerRadius: height * 0.2, style: .continuous))
                } else { Image(uiImage: i.image).resizable().scaledToFit().frame(height: height) }
            } else {
                Image(systemName: "dumbbell.fill").font(.system(size: height * 0.34, weight: .bold)).foregroundStyle(WTheme.accent)
            }
        }
        .frame(height: height).accessibilityHidden(true)
        .onAppear { if !ExoDemos.shared.has(id) { store.load(id) } }
        .onChange(of: id) { _, v in if !ExoDemos.shared.has(v) { store.load(v) } }
    }
}

struct WorkoutView: View {
    let s: WorkoutState
    let bpm: Double
    let send: (String) -> Void
    @State private var editing = false
    @State private var options = false
    @State private var ending = false
    @State private var discard = false

    private var complete: Bool { s.exDone == true || (s.setCount ?? 0) == 0 }
    private var identity: String { "\(s.workoutID ?? "")-\(s.exIndex ?? 0)-\(s.setIndex ?? 0)-\(s.done ?? 0)" }
    private var here: Int { max(0, (s.exIndex ?? 1) - 1) }
    private var ex: WristExercise? { s.current.flatMap { $0.ex.indices.contains(here) ? $0.ex[here] : nil } }
    /// Prochain exercice qui a encore des séries à faire.
    private var nextIndex: Int? {
        guard let L = s.current?.ex else { return nil }
        let order = Array(L.indices.dropFirst(here + 1)) + Array(L.indices.prefix(here))
        return order.first { !L[$0].skipped && L[$0].sets.contains { !$0.ok } }
    }
    private var nextEx: WristExercise? { nextIndex.flatMap { s.current?.ex[$0] } }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let k = min(1.06, max(0.8, geo.size.width / 196))
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    ScrollView { page(k, now: ctx.date).frame(maxWidth: .infinity) }
                }
            }
            .navigationTitle { Text(complete && nextEx == nil ? "Séance finie" : s.exercise ?? "Séance").foregroundStyle(WTheme.accent) }
            .navigationBarTitleDisplayMode(.inline)
            .containerBackground(for: .navigation) { RadialGradient(colors: [WTheme.glow, .black], center: .top, startRadius: 0, endRadius: 230) }
        }
        .monospacedDigit()
        .sheet(isPresented: $editing) { CrownEditor(s: s, last: ex?.last ?? "") }
        .sheet(isPresented: $options) { optionsSheet }
        .onChange(of: identity) { editing = false }
    }

    @ViewBuilder private func page(_ k: CGFloat, now: Date) -> some View {
        let resting = (s.restEndDate ?? .distantPast) > now
        VStack(spacing: 7 * k) {
            if resting, let end = s.restEndDate { rest(k, end: end, now: now) }
            else if complete { finished(k) }
            else { working(k) }
            log(k)
        }.padding(.horizontal, 2).padding(.bottom, 8)
    }

    // MARK: une série

    @ViewBuilder private func working(_ k: CGFloat) -> some View {
        Button { editing = true } label: {
            HStack(spacing: 0) {
                value(kg(s.kg), "kg", k).frame(maxWidth: .infinity)
                ExerciseImage(id: ex?.id ?? "", height: 88 * k)
                value(s.reps ?? "–", "rép.", k).frame(maxWidth: .infinity)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore).accessibilityLabel("Charge \(kg(s.kg)) kilos, \(s.reps ?? "") répétitions").accessibilityHint("Modifier avec la couronne").accessibilityAddTraits(.isButton)
        status(k)
        HStack(spacing: 6) {
            progress(k).frame(width: 66 * k)
            Button { send("validate") } label: { Label("Valider", systemImage: "checkmark") }.buttonStyle(PrimaryAction()).pinch()
        }
    }
    /// L'avancement de chaque exercice, pour la barre.
    private var loads: [Double] { (s.current?.ex ?? []).map { e in e.sets.isEmpty ? 0 : Double(e.sets.filter(\.ok).count) / Double(e.sets.count) } }
    private func kg(_ v: String?) -> String { let x = (v ?? "").replacingOccurrences(of: ".", with: ","); return x.isEmpty ? "–" : x }
    private func value(_ v: String, _ unit: String, _ k: CGFloat) -> some View {
        VStack(spacing: 3) {
            Text(v).font(.system(size: 28 * k, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText())
            Capsule().fill(Color.white.opacity(0.28)).frame(width: 32 * k, height: 2)
            Text(unit).font(.system(size: max(11, 11 * k), weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
        }
    }
    /// Cardio à gauche, une pastille par série au centre.
    private func status(_ k: CGFloat) -> some View {
        let n = min(s.setCount ?? 0, 8), cur = (s.setIndex ?? 1) - 1
        return ZStack {
            HStack(spacing: 4) {
                ForEach(0..<max(n, 0), id: \.self) { i in
                    Capsule().fill(i < cur || (complete && i <= cur) ? WTheme.accent : i == cur ? Color.white : Color.white.opacity(0.2))
                        .frame(width: i == cur && !complete ? 16 * k : (n > 5 ? 6 : 8) * k, height: 4.5)
                }
            }
            HStack { if bpm > 0 { Pulse(bpm: bpm).font(.system(size: 11 * k, weight: .bold, design: .rounded)) }; Spacer() }.padding(.leading, 4)
        }.frame(height: 14 * k)
    }
    /// « 2/4 » : se remplit à chaque série. Ouvre les exercices et la fin de séance.
    private func progress(_ k: CGFloat) -> some View {
        let n = max(1, s.setCount ?? 1), d = complete ? n : max(0, (s.setIndex ?? 1) - 1)
        return Button { options = true } label: {
            Text("\(d)/\(n)").font(.system(.headline, design: .rounded).weight(.bold)).frame(maxWidth: .infinity, minHeight: 48)
                .background(alignment: .leading) {
                    GeometryReader { g in Rectangle().fill(WTheme.accent.opacity(0.55)).frame(width: g.size.width * CGFloat(d) / CGFloat(n)) }
                }
                .background(Color.white.opacity(0.14)).clipShape(Capsule())
                .animation(.spring(response: 0.4), value: d)
        }.buttonStyle(.plain).accessibilityLabel("\(d) séries sur \(n)").accessibilityHint("Exercices et fin de séance")
    }

    // MARK: repos

    @ViewBuilder private func rest(_ k: CGFloat, end: Date, now: Date) -> some View {
        let left = max(0, end.timeIntervalSince(now)), total = max(1, s.restTotal ?? 1)
        // après la dernière série, on montre déjà la charge de l'exercice suivant
        let first = complete ? nextEx?.sets.first { !$0.ok } : nil
        HStack(spacing: 0) {
            value(kg(first?.kg ?? s.kg), "kg", k).frame(maxWidth: .infinity)
            ZStack {
                Circle().stroke(Color.white.opacity(0.13), lineWidth: 7 * k)
                Circle().trim(from: 0, to: min(1, left / total))
                    .stroke(LinearGradient(colors: [WTheme.gradient[0], WTheme.gradient[1]], startPoint: .top, endPoint: .bottom), style: StrokeStyle(lineWidth: 7 * k, lineCap: .round))
                    .rotationEffect(.degrees(-90)).animation(.linear(duration: 1), value: left)
                VStack(spacing: -1) {
                    Text("Repos").font(.system(size: 11, weight: .bold)).foregroundStyle(left <= 10 ? WTheme.accent : .secondary)
                    Text(timerInterval: now...max(end, now), countsDown: true).font(.system(size: 22 * k, weight: .heavy, design: .rounded)).multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.6)
                }.padding(.horizontal, 9 * k)
            }.frame(width: 80 * k, height: 80 * k).padding(4 * k).scaleEffect(left <= 3 ? 1.05 : 1).animation(.easeInOut(duration: 0.4), value: left <= 3)
            value(first?.r ?? s.reps ?? "–", "rép.", k).frame(maxWidth: .infinity)
        }
        if complete, let n = nextEx { Text("Ensuite · \(n.n)").font(.system(size: 12 * k, weight: .semibold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1) } else { status(k) }
        HStack(spacing: 6) {
            Button("+15 s") { send("plus15") }.buttonStyle(SecondaryAction()).accessibilityLabel("Ajouter quinze secondes")
            Button("Passer") { send("skipRest") }.buttonStyle(SecondaryAction())
        }
    }

    // MARK: exercice terminé

    @ViewBuilder private func finished(_ k: CGFloat) -> some View {
        if let i = nextIndex, let n = nextEx {
            HStack(spacing: 9 * k) {
                ExerciseImage(id: n.id, height: 80 * k)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ensuite, \(i + 1) sur \(s.current?.ex.count ?? 1)").font(.system(size: max(11, 11 * k), weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                    Text(n.n).font(.system(size: 17 * k, weight: .heavy, design: .rounded)).lineLimit(3).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                    Text(plan(n)).font(.system(size: 12 * k, weight: .semibold, design: .rounded)).foregroundStyle(WTheme.accent)
                }
                Spacer(minLength: 0)
            }
            Button("C'est parti") { WatchModel.shared.go(to: i) }.buttonStyle(PrimaryAction()).pinch()
            WristBar(loads: loads, height: 22 * k)
        } else {
            WristBar(loads: loads, height: 34 * k).padding(.vertical, 6)
            Text("Toutes tes séries sont faites").font(.system(size: 14 * k, weight: .bold, design: .rounded)).multilineTextAlignment(.center)
            Button("Terminer la séance") { options = true }.buttonStyle(PrimaryAction())
        }
        HStack {
            if bpm > 0 { Pulse(bpm: bpm) }
            Spacer()
            if let t = s.start { Text(Date(timeIntervalSince1970: t / 1000), style: .timer).multilineTextAlignment(.center).frame(maxWidth: 70) }
            Spacer()
            Text("\(s.done ?? 0)/\(s.total ?? 0) séries").foregroundStyle(.secondary)
        }.font(.system(size: 12 * k, weight: .semibold, design: .rounded)).lineLimit(1).padding(.horizontal, 4)
    }
    private func plan(_ e: WristExercise) -> String {
        let f = e.sets.first { !$0.ok && $0.t != "e" } ?? e.sets.first
        let base = "\(e.sets.count) × \(f?.r ?? e.reps)"
        return (f?.kg ?? "").isEmpty ? base : base + " · \(kg(f?.kg)) kg"
    }

    // MARK: séries faites

    @ViewBuilder private func log(_ k: CGFloat) -> some View {
        let L = Array((ex?.sets ?? []).enumerated()).filter { $0.element.ok }.reversed()
        VStack(spacing: 4 * k) {
            ForEach(Array(L), id: \.offset) { i, r in
                HStack(spacing: 7) {
                    Text(r.t == "e" ? "É" : "\(i + 1)").foregroundStyle(WTheme.accent).frame(width: 14, alignment: .leading)
                    Text(r.kg.isEmpty || r.kg == "0" ? "\(r.r) rép." : "\(kg(r.kg)) kg × \(r.r)")
                    Spacer(minLength: 2)
                    if let t = r.at, t > 0 { Text(Date(timeIntervalSince1970: t / 1000), format: .dateTime.hour().minute()).foregroundStyle(.secondary) }
                }.accessibilityElement(children: .combine)
            }
        }.font(.system(size: 12.5 * k, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 6).padding(.top, 2)
    }

    // MARK: options

    private var optionsSheet: some View {
        ScrollView {
            VStack(spacing: 9) {
                Text(s.session ?? "Séance").font(.system(.title3, design: .rounded).bold()).foregroundStyle(WTheme.accent)
                HStack(spacing: 6) {
                    VStack(spacing: 0) {
                        if let start = s.start { Text(Date(timeIntervalSince1970: start / 1000), style: .timer).font(.system(.headline, design: .rounded).bold()).monospacedDigit().multilineTextAlignment(.center) }
                        Text("durée").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, minHeight: 48).glass()
                    VStack(spacing: 0) {
                        Text("\(s.done ?? 0)/\(s.total ?? 0)").font(.system(.headline, design: .rounded).bold()).monospacedDigit()
                        Text("séries").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, minHeight: 48).glass()
                }
                if let fuel = s.fuel?.on(Date()) {
                    // Ferme d'abord cette fenêtre : la montre n'en présente qu'une à la fois.
                    Button { options = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { WatchModel.shared.open = .water } } label: {
                        Label("Boire · \(WristFuel.liters(fuel.n)) L", systemImage: "waterbottle.fill")
                    }.buttonStyle(SecondaryAction())
                }
                ForEach(Array((s.current?.ex ?? []).enumerated()), id: \.offset) { i, e in
                    let d = e.sets.filter(\.ok).count
                    Button { options = false; WatchModel.shared.go(to: i) } label: {
                        HStack(spacing: 6) {
                            Text(e.n).lineLimit(2).multilineTextAlignment(.leading)
                            Spacer(minLength: 2)
                            if d == e.sets.count && d > 0 { Image(systemName: "checkmark").foregroundStyle(WTheme.accent) } else { Text("\(d)/\(e.sets.count)").foregroundStyle(.secondary) }
                        }.font(.system(size: 14, weight: .semibold, design: .rounded)).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 42).glass(hot: i == here, radius: 15)
                    }.buttonStyle(.plain)
                }
                Button("Terminer la séance") { ending = true }.buttonStyle(SecondaryAction())
                    .confirmationDialog("Terminer la séance ?", isPresented: $ending) {
                        if (s.done ?? 0) > 0 { Button("Enregistrer") { options = false; send("finish") } }
                        Button("Abandonner", role: .destructive) { discard = true }
                        Button("Continuer", role: .cancel) {}
                    }
                    .alert("Abandonner sans enregistrer ?", isPresented: $discard) {
                        Button("Annuler", role: .cancel) {}
                        Button("Abandonner", role: .destructive) { options = false; send("discard") }
                    }
            }
        }
    }
}

// MARK: - Réglage à la couronne

struct CrownEditor: View {
    let s: WorkoutState
    let last: String
    @State private var onReps = false
    @State private var load: Double
    @State private var count: Double
    @AppStorage("kgStep") private var step = 2.5
    init(s: WorkoutState, last: String) {
        self.s = s; self.last = last
        _load = State(initialValue: Double((s.kg ?? "").replacingOccurrences(of: ",", with: ".")) ?? 0)
        _count = State(initialValue: Double(s.reps ?? "") ?? 10)
    }
    private func kg(_ v: Double) -> String { v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }
    /// Le chiffre qu'on règle est énorme, l'autre s'efface.
    private func value(_ v: String, _ unit: String, _ on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            VStack(spacing: 3) {
                Text(v).font(.system(size: on ? 44 : 26, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(on ? AnyShapeStyle(WTheme.gradient[0]) : AnyShapeStyle(.white))
                Capsule().fill(on ? WTheme.accent : Color.white.opacity(0.28)).frame(width: on ? 48 : 30, height: 2.5)
                Text(unit).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, minHeight: 72).opacity(on ? 1 : 0.6).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func move(_ d: Double) { if onReps { count = min(50, max(1, count + d)) } else { load = min(400, max(0, load + d * step)) } }
    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    value(kg(load), "kg", !onReps) { onReps = false }
                    value("\(Int(count))", "rép.", onReps) { onReps = true }
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: onReps)
                .focusable()
                .digitalCrownRotation(onReps ? $count : $load, from: onReps ? 1 : 0, through: onReps ? 50 : 400, by: onReps ? 1 : step, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
                if !last.isEmpty { Text("Dernière fois \(last)").font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8) }
                HStack(spacing: 6) {
                    Button { move(-1) } label: { Image(systemName: "minus") }.buttonStyle(SecondaryAction()).accessibilityLabel("Moins")
                    Button { move(1) } label: { Image(systemName: "plus") }.buttonStyle(SecondaryAction()).accessibilityLabel("Plus")
                }
                Button {
                    let now = WatchModel.shared.state
                    guard let id = now.workoutID, id == s.workoutID, now.exIndex == s.exIndex, now.setIndex == s.setIndex else { return }
                    WatchModel.shared.send("validate", kg: String(load), reps: String(Int(count)))
                } label: { Label("Valider", systemImage: "checkmark") }.buttonStyle(PrimaryAction())
                if !onReps { Button(step == 2.5 ? "Pas : 2,5 kg" : step == 5 ? "Pas : 5 kg" : "Pas : 1 kg") { step = step == 2.5 ? 5 : step == 5 ? 1 : 2.5 }.font(.caption2).buttonStyle(.plain).foregroundStyle(.secondary).padding(.top, 2) }
            }
        }.monospacedDigit()
    }
}
