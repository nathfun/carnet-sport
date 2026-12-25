import SwiftUI
import PhotosUI

// MARK: - Photos partagées (fil d'actu et plats)

/// Photos des autres et les miennes, chargées à la demande puis gardées en mémoire.
@MainActor final class SPhotos: ObservableObject {
    static let shared = SPhotos()
    @Published private(set) var rev = 0
    private let cache: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.countLimit = 80; return c }()
    private var busy: Set<String> = []
    private var missing: Set<String> = []
    func image(_ u: String, _ id: String) -> UIImage? { cache.object(forKey: "\(u)/\(id)" as NSString) }
    func isMissing(_ u: String, _ id: String) -> Bool { missing.contains("\(u)/\(id)") }
    func put(_ u: String, _ id: String, _ img: UIImage) { cache.setObject(img, forKey: "\(u)/\(id)" as NSString); rev += 1 }
    func load(_ u: String, _ id: String, dish: String = "") {
        let k = "\(u)/\(id)"
        guard !id.isEmpty, cache.object(forKey: k as NSString) == nil, !missing.contains(k), busy.insert(k).inserted else { return }
        Task { @MainActor in
            defer { busy.remove(k) }
            struct P: Decodable { var img: String? }
            guard let p = try? await Social.shared.get(P.self, "/social/photo/\(u)/\(id)" + (dish.isEmpty ? "" : "?d=\(dish)")) else { return }
            if let s = p.img, let d = Data(base64Encoded: s), let raw = UIImage(data: d) {
                // Décodée à part, pour ne pas bloquer le défilement.
                let im = await raw.byPreparingForDisplay() ?? raw
                cache.setObject(im, forKey: k as NSString)
            } else { missing.insert(k) }
            rev += 1
        }
    }
    /// Envoie une photo et rend son identifiant. L'image est redessinée en 1080 px : la position GPS et les infos de l'appareil disparaissent.
    func upload(_ img: UIImage, as u: String) async throws -> String {
        let k = min(1, 1080 / max(img.size.width, img.size.height, 1)), size = CGSize(width: max(1, img.size.width * k), height: max(1, img.size.height * k))
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        let small = UIGraphicsImageRenderer(size: size, format: f).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        var q: CGFloat = 0.72, data = small.jpegData(compressionQuality: q)
        while let d = data, d.count > 500_000, q > 0.3 { q -= 0.14; data = small.jpegData(compressionQuality: q) }
        guard let d = data, d.count <= 500_000 else { throw Social.Err(msg: "Cette photo est trop lourde.") }
        struct R: Decodable { let id: String }
        let r = try await Social.shared.get(R.self, "/social/photo", "POST", ["img": d.base64EncodedString()])
        put(u, r.id, small); return r.id
    }
}

struct SPhotoView: View {
    let u: String
    let id: String
    var dish = ""
    @ObservedObject private var s = SPhotos.shared
    var body: some View {
        Color.clear
            .overlay {
                if let im = s.image(u, id) { Image(uiImage: im).resizable().scaledToFill().transition(.opacity) }
                else { ZStack { V3C.fill; if s.isMissing(u, id) || id.isEmpty { Image(systemName: "photo").font(.title2).foregroundStyle(.tertiary) } else { ProgressView() } } }
            }
            .clipped().contentShape(Rectangle())
            .onAppear { s.load(u, id, dish: dish) }
    }
}

/// Une à quatre photos d'une séance ; toucher pour voir en grand.
struct SPhotoStrip: View {
    let u: String
    let ids: [String]
    var tap = true
    @State private var big: IDBox?
    var body: some View {
        Group {
            if ids.count == 1 { cell(ids[0]).frame(height: 260) }
            else {
                ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(ids, id: \.self) { cell($0).frame(width: 220, height: 220) } } }.scrollIndicators(.hidden)
            }
        }
        .fullScreenCover(item: $big) { b in SPhotoFull(u: u, ids: ids, start: b.id) }
    }
    @ViewBuilder func cell(_ id: String) -> some View {
        let v = SPhotoView(u: u, id: id).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)).accessibilityLabel("Photo de la séance")
        if tap { v.onTapGesture { big = IDBox(id: id) }.accessibilityAddTraits(.isButton) } else { v }
    }
}

struct SPhotoFull: View {
    let u: String
    let ids: [String]
    let start: String
    @State private var cur = ""
    @ObservedObject private var s = SPhotos.shared
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            TabView(selection: $cur) {
                ForEach(ids, id: \.self) { id in
                    Group { if let im = s.image(u, id) { Image(uiImage: im).resizable().scaledToFit() } else { ProgressView().tint(.white) } }.tag(id).onAppear { s.load(u, id) }
                }
            }.tabViewStyle(.page(indexDisplayMode: ids.count > 1 ? .always : .never))
            Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).foregroundStyle(.white).frame(width: 44, height: 44).background(.white.opacity(0.18), in: Circle()) }
                .padding(16).accessibilityLabel("Fermer")
        }.onAppear { cur = start }
    }
}

// MARK: - Publier une séance : photos, titre et texte

struct ActPub: Decodable, Hashable { var txt: String; var ph: [String] }

struct SActEditor: View {
    let id: String
    let name: String
    let pub: ActPub
    let hide: Bool
    @ObservedObject private var soc = Social.shared
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var txt = ""
    @State private var ph: [String] = []
    @State private var hidden = false
    @State private var picks: [PhotosPickerItem] = []
    @State private var busy = false
    @State private var err = ""
    @State private var ready = false
    private var me: String { V3Store.shared.data?.user.handle ?? "" }
    private var who: String {
        if AppMode.solo { return hidden || soc.me?.privacy.vis == "private" ? "Toi seul la vois" : soc.me?.privacy.vis == "public" ? "Dans Braize, visible par tout le monde" : "Dans Braize, visible par tes amis" }
        switch soc.me?.privacy.vis { case "public": return "Visible par tout le monde"; case "private": return "Ton profil est privé : toi seul la vois"; default: return "Visible par tes amis" }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    photos
                    VStack(alignment: .leading, spacing: 0) {
                        TextField("Titre", text: $title).font(.title3.weight(.bold)).padding(16)
                        V3Divider()
                        TextField("Raconte ta séance : ressenti, contexte, avec qui…", text: $txt, axis: .vertical).lineLimit(4...10).padding(16)
                    }.v3Card()
                    HStack { Label(who, systemImage: hidden ? "eye.slash" : "eye"); Spacer(); Text("\(txt.count)/500").monospacedDigit().foregroundStyle(txt.count > 500 ? Color.red : Color.secondary) }.font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4)
                    V3Group {
                        Toggle(isOn: $hidden) { VStack(alignment: .leading, spacing: 1) { Text(AppMode.solo ? "Garder pour moi" : "Masquer du fil").font(.callout.weight(.semibold)); Text("La séance reste dans ton historique").font(.footnote).foregroundStyle(.secondary) } }.tint(V3C.accent).padding(.horizontal, 16).padding(.vertical, 10)
                    }
                    Text("La position GPS de tes photos est retirée avant l'envoi. Ta note privée de séance n'est jamais publiée.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                    if !err.isEmpty { Text(err).font(.footnote).foregroundStyle(.red) }
                }.padding(16)
            }
            .scrollDismissesKeyboard(.interactively).background(V3Background())
            .navigationTitle(AppMode.solo ? "Photos et texte" : "Ma publication").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { cancel() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { save() }.bold().disabled(busy || txt.count > 500) }
            }
        }
        .preferredColorScheme(V3C.scheme).interactiveDismissDisabled(busy)
        .onAppear { guard !ready else { return }; ready = true; title = name; txt = pub.txt; ph = pub.ph; hidden = hide; if soc.me == nil { Task { await soc.reloadMe() } } }
        .onChange(of: picks) { _, v in if !v.isEmpty { add(v) } }
    }
    var photos: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(ph, id: \.self) { p in
                    SPhotoView(u: me, id: p).frame(width: 150, height: 190).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(alignment: .topTrailing) { Button { withAnimation { ph.removeAll { $0 == p } } } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white).frame(width: 32, height: 32).background(.black.opacity(0.55), in: Circle()) }.padding(8).accessibilityLabel("Retirer cette photo") }
                }
                if ph.count < 4 {
                    PhotosPicker(selection: $picks, maxSelectionCount: 4 - ph.count, matching: .images) {
                        VStack(spacing: 8) { if busy { ProgressView() } else { Image(systemName: "camera.fill").font(.system(size: 24)) }; Text(ph.isEmpty ? "Ajouter des photos" : "Ajouter").font(.subheadline.weight(.semibold)) }
                            .foregroundStyle(V3C.accentSoft).frame(width: 150, height: 190).background(V3C.fill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }.disabled(busy)
                }
            }
        }.scrollIndicators(.hidden)
    }
    func add(_ v: [PhotosPickerItem]) {
        busy = true; err = ""
        Task { @MainActor in
            for it in v.prefix(max(0, 4 - ph.count)) {
                do {
                    guard let d = try await it.loadTransferable(type: Data.self), let im = UIImage(data: d) else { throw Social.Err(msg: "Impossible de lire une des photos.") }
                    let p = try await SPhotos.shared.upload(im, as: me); withAnimation { ph.append(p) }
                } catch { err = error.localizedDescription }
            }
            picks = []; busy = false
        }
    }
    /// Efface du serveur les photos qui ne servent plus.
    func drop(_ L: [String]) { for p in L { Task { _ = try? await Social.shared.call("/social/photodel", "POST", ["id": p]) } } }
    func cancel() { drop(ph.filter { !pub.ph.contains($0) }); dismiss() }
    func save() {
        PhoneUI.shared.command("actpub", id, extra: ["txt": txt, "ph": ph, "name": title, "hide": hidden])
        drop(pub.ph.filter { !ph.contains($0) })
        Haptic.note(.success)
        // le temps que la synchro parte, puis le fil se recharge
        Task { try? await Task.sleep(nanoseconds: 3_000_000_000); if !AppMode.solo { await Social.shared.refresh() } }
        dismiss()
    }
}
