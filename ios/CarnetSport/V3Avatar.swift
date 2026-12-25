import SwiftUI
import PhotosUI

/// Photo de profil : gardée sur l'iPhone (un fichier par compte), et une petite copie envoyée au serveur pour tes amis.
final class ProfilePhoto: ObservableObject {
    static let shared = ProfilePhoto()
    @Published private(set) var image: UIImage?
    private var user = ""
    private let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var url: URL { dir.appendingPathComponent(user.isEmpty ? "profil.jpg" : "profil-\(user).jpg") }
    /// Montre la photo de ce compte. Sans photo sur cet iPhone, on reprend celle envoyée au serveur.
    @MainActor func use(_ u: String) {
        guard !u.isEmpty, u != user else { return }
        user = u
        AccountSwitch.adopt(dir.appendingPathComponent("profil.jpg"), url)
        image = UIImage(contentsOfFile: url.path)
        guard image == nil else { return }
        Task { @MainActor in
            struct A: Decodable { var img: String? }
            guard let a = try? await Social.shared.get(A.self, "/social/avatar/\(u)"), let s = a.img, let d = Data(base64Encoded: s), let img = UIImage(data: d),
                  user == u, image == nil else { return }
            try? d.write(to: url); image = img
            UserDefaults.standard.set(true, forKey: "avatarSent")
        }
    }
    func set(_ data: Data) {
        guard let img = UIImage(data: data) else { return }
        // carré centré, 600 px : léger et net partout
        let side = min(img.size.width, img.size.height), s: CGFloat = 600
        let r = UIGraphicsImageRenderer(size: CGSize(width: s, height: s))
        let out = r.image { _ in img.draw(in: CGRect(x: -(img.size.width - side) / 2 * s / side, y: -(img.size.height - side) / 2 * s / side, width: img.size.width * s / side, height: img.size.height * s / side)) }
        try? out.jpegData(compressionQuality: 0.85)?.write(to: url)
        image = out
        Task { @MainActor in await Social.shared.uploadAvatar(out) }
    }
    func remove() {
        try? FileManager.default.removeItem(at: url); image = nil
        Task { @MainActor in await Social.shared.uploadAvatar(nil) }
    }
}

/// Rond avec la photo, ou l'initiale sur un dégradé.
struct V3Avatar: View {
    let name: String
    var size: CGFloat = 54
    var ring: Color? = nil
    var gold: Bool? = nil
    @ObservedObject private var pro = Premium.shared
    @ObservedObject private var photo = ProfilePhoto.shared
    var body: some View {
        ZStack {
            if let img = photo.image {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [V3C.gradient[0], V3C.gradient[2]], startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(String(name.prefix(1)).uppercased()).font(.system(size: size * 0.44, weight: .bold)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size).clipShape(Circle())
        .overlay { if let ring { Circle().stroke(ring, lineWidth: 3) } }
        .v3Ring(gold ?? ((pro.active || pro.granted) && ring == nil), size: size)
    }
}

/// Avatar modifiable : choisir une photo, la prendre, ou la retirer.
struct V3AvatarEditor: View {
    let name: String
    var size: CGFloat = 96
    @ObservedObject private var photo = ProfilePhoto.shared
    @State private var item: PhotosPickerItem?
    @State private var picker = false
    @State private var camera = false
    var body: some View {
        Menu {
            Button { picker = true } label: { Label("Choisir une photo", systemImage: "photo.on.rectangle") }
            if UIImagePickerController.isSourceTypeAvailable(.camera) { Button { camera = true } label: { Label("Prendre une photo", systemImage: "camera") } }
            if photo.image != nil { Button(role: .destructive) { photo.remove() } label: { Label("Retirer la photo", systemImage: "trash") } }
        } label: {
            V3Avatar(name: name, size: size)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "camera.fill").font(.system(size: size * 0.14, weight: .bold)).foregroundStyle(.white)
                        .frame(width: size * 0.32, height: size * 0.32).background(V3C.accent, in: Circle())
                        .overlay(Circle().stroke(Color(red: 0.05, green: 0.05, blue: 0.06), lineWidth: 2))
                }
        }
        .photosPicker(isPresented: $picker, selection: $item, matching: .images)
        .onChange(of: item) { _, it in
            guard let it else { return }
            Task { if let d = try? await it.loadTransferable(type: Data.self) { await MainActor.run { photo.set(d); Haptic.note(.success) } }; await MainActor.run { item = nil } }
        }
        .fullScreenCover(isPresented: $camera) { CameraView { img in camera = false; if let d = img?.jpegData(compressionQuality: 0.9) { photo.set(d) } }.ignoresSafeArea() }
        .accessibilityLabel("Modifier ma photo de profil")
    }
}
