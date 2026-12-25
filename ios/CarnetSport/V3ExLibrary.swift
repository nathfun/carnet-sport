import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Quelle démonstration montrer : le dessin de l'app, sauf si la personne a choisi son propre GIF (ou sa photo) pour cet exercice.
final class V3DemoChoice: ObservableObject {
    static let shared = V3DemoChoice()
    @Published private(set) var mine = Set(UserDefaults.standard.stringArray(forKey: "demoMine") ?? [])
    func drawn(_ id: String) -> Bool { ExoDemos.shared.has(id) && !mine.contains(id) }
    func use(mine on: Bool, _ id: String) {
        if on { mine.insert(id) } else { mine.remove(id) }
        UserDefaults.standard.set(Array(mine), forKey: "demoMine")
    }
    func clear() { mine = []; UserDefaults.standard.removeObject(forKey: "demoMine") }
}

/// Démonstration d'un exercice : le dessin de l'app, sinon la vidéo, le GIF ou la photo ajoutés, sinon le mannequin.
struct V3ExMedia: View {
    let id: String
    let muscle: String
    var bodyHeight: CGFloat = 110
    @ObservedObject var store = V3Store.shared
    @ObservedObject var choice = V3DemoChoice.shared
    var body: some View {
        ZStack {
            LinearGradient(colors: V3C.mediaBG, startPoint: .top, endPoint: .bottom)
            if choice.drawn(id) { ExoDemo(id: id, light: V3C.light).padding(bodyHeight > 150 ? 12 : 4) }
            else if let url = store.videos[id] { LoopingVideo(url: url) }
            else if let img = store.media[id] { AnimatedImage(image: img, data: store.animData[id]) }
            else { BodyPair(muscles: muscle.isEmpty ? [] : [muscle], height: bodyHeight) }
        }
        .onAppear { if store.mediaIDs.contains(id), !choice.drawn(id) { store.ask(id) } }
        .onChange(of: store.mediaIDs) { _, ids in if ids.contains(id), !choice.drawn(id) { store.ask(id) } }
        .onChange(of: choice.mine) { if !choice.drawn(id) { store.ask(id) } }
    }
}

/// Carte d'un exercice dans la bibliothèque.
struct V3ExCard: View {
    let e: V3.LibEx
    @ObservedObject var store = V3Store.shared
    @ObservedObject var choice = V3DemoChoice.shared
    var hasDemo: Bool { choice.drawn(e.id) || store.media[e.id] != nil || store.videos[e.id] != nil }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            V3ExMedia(id: e.id, muscle: e.zone, bodyHeight: 92)
                .frame(height: 128).frame(maxWidth: .infinity).clipped()
                .overlay(alignment: .topLeading) {
                    if hasDemo { Image(systemName: "play.fill").font(.system(size: 9, weight: .bold)).foregroundStyle(.white).frame(width: 22, height: 22).background(.black.opacity(0.45), in: Circle()).padding(8) }
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(e.n).font(.subheadline.weight(.semibold)).foregroundStyle(V3C.ink).lineLimit(2).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
                Text([e.m, e.eq].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }.padding(10)
        }
        .background(V3C.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(V3C.ink.opacity(0.08), lineWidth: 0.5))
    }
}

/// Fiche complète d'un exercice, 100 % native.
struct V3ExerciseSheet: View {
    let e: V3.LibEx
    @ObservedObject var store = V3Store.shared
    @ObservedObject var ui = PhoneUI.shared
    @ObservedObject var choice = V3DemoChoice.shared
    @State private var item: PhotosPickerItem?
    @State private var note = ""
    @State private var noteLoaded = false
    @State private var busy = false
    @State private var error = ""
    @State private var other: V3.LibEx?
    @FocusState private var noteFocus: Bool
    @Environment(\.dismiss) private var dismiss
    var info: V3.ExInfo? { store.exinfo[e.id] }
    /// Un GIF, une photo ou une vidéo ajoutés par la personne.
    var hasDemo: Bool { store.media[e.id] != nil || store.videos[e.id] != nil || store.mediaIDs.contains(e.id) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    V3ExMedia(id: e.id, muscle: e.zone, bodyHeight: 220)
                        .frame(height: 300).frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .overlay(alignment: .bottomTrailing) { mediaMenu.padding(12) }
                        .overlay { if busy { ProgressView().controlSize(.large).padding(20).v3Glass(Circle()) } }
                    if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.red) }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(e.n).font(.title.weight(.heavy)).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            chip(e.m, V3C.accent)
                            if !e.eq.isEmpty { chip(e.eq, V3C.ink.opacity(0.5)) }
                            if let k = info?.kind, !k.isEmpty { chip(k, V3C.ink.opacity(0.5)) }
                        }
                    }
                    HStack(spacing: 10) {
                        V3Tile(emoji: "🔁", value: info?.scheme.isEmpty == false ? info!.scheme : "—", label: "séries conseillées")
                        V3Tile(emoji: "⏱️", value: (info?.rest ?? 0) > 0 ? restText(info!.rest) : "—", label: "de repos")
                    }
                    if let t = info?.tip, !t.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(symbol: "lightbulb.fill", "Le bon geste").font(.headline)
                            Text(t).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
                    }
                    noteCard
                    V3SalleAlts(id: e.id) { other = $0 }
                    stats
                    if let p = info?.inProgram, !p.isEmpty {
                        Text(symbol: "list.clipboard.fill", "Dans tes modèles : " + p.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
                    }
                    if let q = (info?.q ?? e.n).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let url = URL(string: "https://www.youtube.com/results?search_query=" + q) {
                        Link(destination: url) {
                            Label("Voir des démos sur YouTube", systemImage: "play.rectangle.fill").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 48)
                        }.foregroundStyle(V3C.ink).v3Glass(Capsule(), interactive: true)
                    }
                }.padding(.horizontal, 16).padding(.bottom, 40).padding(.top, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(V3Background())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("OK") { saveNote(); dismiss() }.fontWeight(.semibold) }
            }
        }
        .preferredColorScheme(V3C.scheme)
        .onAppear { if let g = info?.guide { note = g; noteLoaded = true }; ui.command("exinfo", e.id); ui.command("medialist"); store.ask(e.id) }
        .onChange(of: info?.guide) { _, g in if !noteLoaded, let g { note = g; noteLoaded = true } }
        .onChange(of: item) { _, it in if let it { load(it) } }
        .onDisappear { saveNote() }
        .sheet(item: $other) { o in V3ExerciseSheet(e: o).presentationDragIndicator(.visible) }
    }

    func chip(_ t: String, _ c: Color) -> some View {
        Text(t).font(.caption.weight(.semibold)).padding(.horizontal, 10).frame(height: 26).foregroundStyle(V3C.ink).background(c.opacity(0.22), in: Capsule())
    }
    func restText(_ s: Int) -> String { s >= 60 ? (s % 60 == 0 ? "\(s / 60) min" : "\(s / 60) min \(s % 60)") : "\(s) s" }

    var mediaMenu: some View {
        Menu {
            PhotosPicker(selection: $item, matching: .any(of: [.images, .videos])) {
                Label(hasDemo ? "Remplacer le GIF ou la photo" : "Ajouter un GIF, une photo ou une vidéo", systemImage: "photo.badge.plus")
            }
            if hasDemo, ExoDemos.shared.has(e.id) {
                Button { Haptic.select(); choice.use(mine: choice.drawn(e.id), e.id) } label: {
                    Label(choice.drawn(e.id) ? "Afficher mon GIF ou ma photo" : "Afficher le dessin de l'app", systemImage: choice.drawn(e.id) ? "photo" : "figure.strengthtraining.traditional")
                }
            }
            if hasDemo { Button(role: .destructive) { choice.use(mine: false, e.id); ui.command("delmedia", e.id) } label: { Label("Retirer mon GIF ou ma photo", systemImage: "trash") } }
        } label: {
            Image(systemName: hasDemo ? "ellipsis" : "photo.badge.plus").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 42, height: 42).v3Glass(Circle(), interactive: true)
        }
    }

    var noteCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(symbol: "square.and.pencil", "Ma note").font(.headline)
            TextField("Réglage de la machine, sensation, point à travailler…", text: $note, axis: .vertical)
                .lineLimit(2...6).focused($noteFocus).font(.subheadline)
                .onSubmit { saveNote() }
            if noteFocus { HStack { Spacer(); Button("Enregistrer") { saveNote(); noteFocus = false }.font(.subheadline.weight(.semibold)).foregroundStyle(V3C.accentSoft) } }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
    }
    func saveNote() {
        guard noteLoaded || !note.isEmpty else { return }
        let t = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if t != (info?.guide ?? "") { ui.command("setguide", e.id, extra: ["text": t]) }
    }

    @ViewBuilder var stats: some View {
        if let i = info, i.count > 0 {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(symbol: "chart.line.uptrend.xyaxis", "Mes chiffres").font(.headline)
                    Spacer()
                    Text("\(i.count) séance\(i.count > 1 ? "s" : "")").font(.footnote).foregroundStyle(.secondary)
                }
                if let r = i.rec {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) { Text(symbol: "trophy.fill", "Record").font(.caption).foregroundStyle(.secondary); Text("\(Fmt.num(r.kg)) kg × \(r.r)").v3Rounded(20, .bold) }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) { Text("1RM estimé").font(.caption).foregroundStyle(.secondary); Text("\(Fmt.num(r.e1)) kg").v3Rounded(20, .bold) }
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                if let l = i.last {
                    Text("La dernière fois · \(Fmt.shortDate(l.t))").font(.caption).foregroundStyle(.secondary)
                    V3Flow(spacing: 6) {
                        ForEach(Array(l.sets.enumerated()), id: \.offset) { _, x in
                            Text("\(Fmt.num(x.kg))×\(x.r)").v3Rounded(14, .medium).foregroundStyle(x.w ? .secondary : .primary)
                                .padding(.horizontal, 9).frame(height: 28).background(V3C.ink.opacity(x.w ? 0.05 : 0.1), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                if i.spark.count > 1 { V3Spark(values: i.spark).frame(height: 60) }
                NavigationLink { V3ExoPage(id: e.id).background(V3Background()) } label: {
                    HStack { Text("Voir toute la progression").font(.subheadline.weight(.semibold)); Spacer(); Image(systemName: "chevron.right").font(.footnote.weight(.bold)) }
                        .foregroundStyle(V3C.accentSoft)
                }
            }.padding(16).v3Card()
        } else if info != nil {
            Text("Tu n'as pas encore fait cet exercice : ton record, ton 1RM estimé et ta progression apparaîtront ici.").font(.footnote).foregroundStyle(.secondary)
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
        }
    }

    func load(_ it: PhotosPickerItem) {
        busy = true; error = ""
        Task {
            defer { Task { @MainActor in busy = false; item = nil } }
            guard let data = try? await it.loadTransferable(type: Data.self) else { await MainActor.run { error = "Impossible de lire ce fichier." }; return }
            guard data.count <= 40_000_000 else { await MainActor.run { error = "Fichier trop lourd (40 Mo max)." }; return }
            let t = it.supportedContentTypes.first
            let mime = t?.preferredMIMEType ?? (t?.conforms(to: .movie) == true ? "video/mp4" : "image/jpeg")
            let url = "data:\(mime);base64," + data.base64EncodedString()
            await MainActor.run {
                store.media[e.id] = nil; store.videos[e.id] = nil
                choice.use(mine: true, e.id)
                ui.command("addmedia", e.id, extra: ["data": url, "type": mime])
                Haptic.note(.success)
            }
        }
    }
}
