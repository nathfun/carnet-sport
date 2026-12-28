import SwiftUI

/// Adresse du serveur de comptes (le serveur de test pour l'app de test).
/// Version « Proches » : tout est inclus, sans achat.
enum AppMode {
    #if CARNET_PROCHES
    static let proches = true
    #else
    static let proches = false
    #endif
    /// « Braize Solo » : la même app et le même compte, sans la communauté.
    #if CARNET_SOLO
    static let solo = true
    #else
    static let solo = false
    #endif
    /// Tout est inclus, sans achat. Faux dans la version publique (CARNET_PUBLIC), où Premium se paie.
    #if CARNET_PUBLIC
    static let free = false
    #else
    static let free = proches
    #endif
    /// Le nom sous l'icône : le changer dans le projet suffit, tous les textes suivent.
    static let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Braize"
    /// Adresse de contact, ajoutée à la compilation et jamais écrite dans le dépôt public.
    static let contact: String = {
        let c = Bundle.main.object(forInfoDictionaryKey: "CarnetContact") as? String ?? ""
        return c.contains("@") ? c : "bouton « Signaler un problème » dans les Réglages"
    }()
}
enum AntaresServer {
    #if CARNET_PROCHES
    static let base = "https://api.braize.fr"
    #else
    /// Anciennes versions d'essai : l'adresse de leur serveur se donne à la compilation, elle n'est plus écrite dans le dépôt public.
    static let base = Bundle.main.object(forInfoDictionaryKey: "CarnetServer") as? String ?? "https://serveur.invalid"
    #endif
    /// Début de la connexion Google : iOS et Google montrent cette adresse à la personne, d'où braize.fr.
    #if CARNET_PROCHES
    static let google = "https://braize.fr/api/google/app"
    #else
    static let google = base + "/auth/google/start"
    #endif
}

// MARK: - Mes données : télécharger, supprimer le compte

struct V3DataSection: View {
    let admin: Bool
    @State private var exporting = false
    @State private var file: URL?
    @State private var err = ""
    @State private var askDelete = false
    @State private var typed = ""
    @State private var deleting = false
    @State private var mail = ""
    @State private var mailEdit = false
    @State private var mailNew = ""
    @State private var mailPass = ""
    /// Faux : l'adresse attend encore que la personne ouvre le lien reçu.
    @State private var mailOK = true
    @State private var mailInfo = ""
    @State private var mailBusy = false
    @State private var askMedia = false
    @ObservedObject private var store = V3Store.shared
    var body: some View {
        V3Header("Mes données")
        V3Group {
            Button { mailNew = mail; mailPass = ""; mailEdit = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "envelope").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(mail.isEmpty ? "Ajouter mon e-mail" : "E-mail du compte").font(.body).foregroundStyle(V3C.ink)
                        Text(mail.isEmpty ? "Pour récupérer ton mot de passe si tu l'oublies" : mail).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }.padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle())
            if !mail.isEmpty, !mailOK {
                V3Divider(inset: 58)
                Button { resendMail() } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "envelope.badge").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Confirmer mon e-mail").font(.body).foregroundStyle(V3C.ink)
                            Text("Touche ici pour recevoir un nouveau lien").font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if mailBusy { ProgressView() }
                    }.padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle()).disabled(mailBusy)
            }
            V3Divider(inset: 58)
            Button { export() } label: {
                HStack(spacing: 14) {
                    Image(systemName: "arrow.down.doc").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Télécharger mes données").font(.body).foregroundStyle(V3C.ink)
                        Text("Tout ton compte dans un fichier").font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if exporting { ProgressView() }
                }.padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle()).disabled(exporting)
            // Seulement dans la version Proches : les GIF de l'app solo ne sont jamais concernés.
            if AppMode.proches, !store.mediaIDs.isEmpty {
                V3Divider(inset: 58)
                Button { askMedia = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "photo.on.rectangle.angled").font(.system(size: 18, weight: .medium)).foregroundStyle(.red).frame(width: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Supprimer mes GIF et photos d'exercices").font(.body).foregroundStyle(.red)
                            Text(store.mediaIDs.count > 1 ? "\(store.mediaIDs.count) exercices concernés" : "1 exercice concerné").font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
                }.buttonStyle(V3PressStyle())
                .confirmationDialog("Supprimer tous tes GIF et photos d'exercices ?", isPresented: $askMedia, titleVisibility: .visible) {
                    Button("Tout supprimer", role: .destructive) { V3DemoChoice.shared.clear(); PhoneUI.shared.command("delallmedia"); Haptic.note(.success) }
                    Button("Annuler", role: .cancel) {}
                } message: { Text("C'est définitif, sur ce téléphone et sur le serveur. Les dessins de l'app et tes photos du corps restent.") }
            }
            V3Divider(inset: 58)
            Button { typed = ""; askDelete = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "trash").font(.system(size: 18, weight: .medium)).foregroundStyle(.red).frame(width: 28)
                    Text("Supprimer mon compte").font(.body).foregroundStyle(.red)
                    Spacer()
                    if deleting { ProgressView() }
                }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle()).disabled(deleting)
        }
        if !mailInfo.isEmpty { Text(mailInfo).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16) }
        if !err.isEmpty { Text(err).font(.footnote).foregroundStyle(.red).padding(.horizontal, 16) }
        NavigationLink(value: V3Route.legal) {
            HStack { Image(systemName: "hand.raised").foregroundStyle(V3C.accentSoft).frame(width: 28); Text("Confidentialité et conditions").foregroundStyle(V3C.ink); Spacer(); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
                .padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle()).v3Card()
        NSourceButton(title: "Sources des calculs et des aliments")
        Text(AppMode.solo ? "Ce compte est le même que dans Braize : ce que tu changes ici change aussi là-bas." : "La suppression efface définitivement ton compte, tes séances, tes photos, tes amis et tes commentaires du serveur.\(AppMode.free ? "" : " Elle n'annule pas un abonnement Premium : annule-le d'abord dans les réglages de ton compte Apple.")").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16)
            .sheet(item: Binding(get: { file.map { IDBox(id: $0.path) } }, set: { if $0 == nil { file = nil } })) { b in ActivitySheet(url: URL(fileURLWithPath: b.id)) }
            .onAppear { PhoneUI.shared.command("medialist") }
            .task { await loadMail() }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in if !mailOK || !mailInfo.isEmpty { Task { await loadMail() } } }
            .alert("E-mail du compte", isPresented: $mailEdit) {
                TextField("toi@exemple.fr", text: $mailNew).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField("Ton mot de passe", text: $mailPass).textContentType(.password)
                Button("Annuler", role: .cancel) {}
                Button("Recevoir le lien") { saveMail() }
            } message: { Text("Il sert à récupérer ton compte et n'est jamais montré aux autres. Pour le changer, ouvre ensuite le lien reçu sur la nouvelle adresse. Compte créé avec Apple ou Google : choisis d'abord un mot de passe avec « Mot de passe oublié ? ».") }
            .alert("Supprimer ton compte ?", isPresented: $askDelete) {
                TextField("SUPPRIMER", text: $typed).textInputAutocapitalization(.characters)
                Button("Annuler", role: .cancel) {}
                Button("Supprimer définitivement", role: .destructive) { delete() }
            } message: { Text(admin ? "Le compte administrateur ne peut pas être supprimé depuis l'app." : "C'est définitif : rien ne pourra être récupéré. Pense à télécharger tes données avant. Écris SUPPRIMER pour confirmer.") }
    }
    private struct Mail: Decodable { var email: String?; var mailok: Bool?; var sent: String? }
    func loadMail() async {
        guard let m = try? await Social.shared.get(Mail.self, "/me") else { return }
        withAnimation(V3Motion.touch) {
            if (m.email ?? "") != mail || m.mailok == true { mailInfo = "" }
            mail = m.email ?? ""; mailOK = m.mailok ?? true
        }
    }
    func saveMail() {
        let e = mailNew.trimmingCharacters(in: .whitespaces).lowercased(), p = mailPass; mailPass = ""
        guard e != mail else { return }
        sendMail("/me", ["email": e, "old": p])
    }
    func resendMail() { sendMail("/me/mail", [:]) }
    /// L'adresse ne change qu'une fois le lien ouvert : on dit seulement où il est parti.
    private func sendMail(_ path: String, _ body: [String: Any]) {
        mailBusy = true
        Task { @MainActor in
            do {
                let m = try await Social.shared.get(Mail.self, path, "POST", body)
                withAnimation(V3Motion.touch) { mailBusy = false; err = ""; mailInfo = m.sent.map { "Lien envoyé à \($0). Ouvre-le dans les 24 heures (regarde aussi les indésirables)." } ?? "" }
                Haptic.note(.success)
                if m.sent == nil { await loadMail() }
            } catch { withAnimation(V3Motion.touch) { mailBusy = false; err = error.localizedDescription } }
        }
    }
    func export() {
        exporting = true; err = ""
        Task { @MainActor in
            do {
                let data = try await Social.shared.call("/me/export")
                let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("braize-mes-donnees-\(f.string(from: Date())).json")
                let pretty = (try? JSONSerialization.data(withJSONObject: JSONSerialization.jsonObject(with: data), options: [.prettyPrinted, .sortedKeys])) ?? data
                try pretty.write(to: url)
                file = url
            } catch { err = error.localizedDescription }
            exporting = false
        }
    }
    func delete() {
        guard typed.trimmingCharacters(in: .whitespaces).uppercased() == "SUPPRIMER" else { err = "Écris SUPPRIMER pour confirmer."; return }
        deleting = true; err = ""
        Task { @MainActor in
            do {
                _ = try await Social.shared.call("/me/delete", "POST", ["confirm": "SUPPRIMER"])
                ProfilePhoto.shared.remove(); AccountSwitch.erase()
                for k in ["socGymAsked", "tourDone", "welcomePending", "avatarSent", "signupYear", "signupSex", "introSeen"] { UserDefaults.standard.removeObject(forKey: k) }
                Social.shared.reset()
                PhoneUI.shared.command("wipeall")
                Haptic.note(.success)
            } catch { err = error.localizedDescription }
            deleting = false
        }
    }
}
