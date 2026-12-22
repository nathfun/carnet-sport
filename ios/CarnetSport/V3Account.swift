import SwiftUI
import AuthenticationServices

/// Adresse du serveur de comptes (le serveur de test pour l'app de test).
/// Version « Proches » : tout est inclus, sans achat, avec un code d'invitation.
enum AppMode {
    #if CARNET_PROCHES
    static let proches = true
    #else
    static let proches = false
    #endif
    /// Le nom sous l'icône : le changer dans le projet suffit, tous les textes suivent.
    static let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Antares"
    /// Adresse de contact, ajoutée à la compilation et jamais écrite dans le dépôt public.
    static let contact: String = {
        let c = Bundle.main.object(forInfoDictionaryKey: "CarnetContact") as? String ?? ""
        return c.contains("@") ? c : "bouton « Signaler un problème » dans les Réglages"
    }()
}
enum AntaresServer {
    #if CARNET_PROCHES
    static let base = "https://carnet-sport-sync-proches.nathanbouvier45.workers.dev"
    #elseif CARNET_TEST
    static let base = "https://carnet-sport-sync-dev.nathanbouvier45.workers.dev"
    #else
    static let base = "https://carnet-sport-sync.nathanbouvier45.workers.dev"
    #endif
}

// MARK: - Connexion avec Google

final class GoogleSignIn: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GoogleSignIn()
    @Published var busy = false
    @Published var error = ""
    private var session: ASWebAuthenticationSession?

    func start() {
        guard !busy, let url = URL(string: AntaresServer.base + "/auth/google/start") else { return }
        error = ""; busy = true
        let s = ASWebAuthenticationSession(url: url, callbackURLScheme: "antares") { [weak self] cb, err in
            DispatchQueue.main.async {
                guard let self else { return }
                self.session = nil
                if let err = err as? ASWebAuthenticationSessionError, err.code == .canceledLogin { self.busy = false; return }
                guard let cb, let q = URLComponents(url: cb, resolvingAgainstBaseURL: false)?.queryItems else { self.fail("Connexion Google interrompue."); return }
                if let e = q.first(where: { $0.name == "error" })?.value { self.fail(e); return }
                guard let tok = q.first(where: { $0.name == "token" })?.value else { self.fail("Connexion Google refusée."); return }
                let isNew = q.first(where: { $0.name == "new" })?.value == "1"
                if isNew { UserDefaults.standard.set(true, forKey: "googleNew") }
                PhoneUI.shared.command("gtoken", tok, extra: ["isNew": isNew])
            }
        }
        s.presentationContextProvider = self
        s.prefersEphemeralWebBrowserSession = false
        session = s
        if !s.start() { fail("Impossible d'ouvrir la connexion Google.") }
    }
    func receive(_ body: [String: Any]) {
        busy = false
        if body["ok"] as? Bool != true { error = body["err"] as? String ?? "Connexion impossible." }
        else { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
    private func fail(_ m: String) { busy = false; error = m; UINotificationFeedbackGenerator().notificationOccurred(.error) }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
    }
}

struct GoogleButton: View {
    @ObservedObject private var g = GoogleSignIn.shared
    var body: some View {
        VStack(spacing: 8) {
            Button { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); g.start() } label: {
                HStack(spacing: 10) {
                    if g.busy { ProgressView().tint(.black) } else {
                        Text("G").font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(LinearGradient(colors: [Color(red: 0.26, green: 0.52, blue: 0.96), Color(red: 0.92, green: 0.26, blue: 0.21), Color(red: 0.98, green: 0.74, blue: 0.02), Color(red: 0.2, green: 0.66, blue: 0.33)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
                    Text("Continuer avec Google").font(.system(size: 17, weight: .semibold))
                }
                .foregroundStyle(.black).frame(maxWidth: .infinity).frame(height: 54)
                .background(Color.white, in: Capsule())
                .overlay(Capsule().stroke(Color.black.opacity(0.08), lineWidth: 1))
            }.buttonStyle(V3PressStyle()).disabled(g.busy)
            if !g.error.isEmpty { Text(g.error).font(.footnote).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading) }
            HStack { Rectangle().fill(V3C.line).frame(height: 0.5); Text("ou").font(.footnote).foregroundStyle(.secondary); Rectangle().fill(V3C.line).frame(height: 0.5) }.padding(.vertical, 4)
        }
    }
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
    var body: some View {
        V3Header("Mes données")
        V3Group {
            Button { mailNew = mail; mailEdit = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "envelope").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(mail.isEmpty ? "Ajouter mon e-mail" : "E-mail du compte").font(.system(size: 17)).foregroundStyle(V3C.ink)
                        Text(mail.isEmpty ? "Pour récupérer ton mot de passe si tu l'oublies" : mail).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }.padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle())
            V3Divider(inset: 58)
            Button { export() } label: {
                HStack(spacing: 14) {
                    Image(systemName: "arrow.down.doc").font(.system(size: 18, weight: .medium)).foregroundStyle(V3C.accentSoft).frame(width: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Télécharger mes données").font(.system(size: 17)).foregroundStyle(V3C.ink)
                        Text("Tout ton compte dans un fichier").font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if exporting { ProgressView() }
                }.padding(.horizontal, 16).frame(minHeight: 58).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle()).disabled(exporting)
            V3Divider(inset: 58)
            Button { typed = ""; askDelete = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "trash").font(.system(size: 18, weight: .medium)).foregroundStyle(.red).frame(width: 28)
                    Text("Supprimer mon compte").font(.system(size: 17)).foregroundStyle(.red)
                    Spacer()
                    if deleting { ProgressView() }
                }.padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
            }.buttonStyle(V3PressStyle()).disabled(deleting)
        }
        if !err.isEmpty { Text(err).font(.footnote).foregroundStyle(.red).padding(.horizontal, 16) }
        NavigationLink(value: V3Route.legal) {
            HStack { Image(systemName: "hand.raised").foregroundStyle(V3C.accentSoft).frame(width: 28); Text("Confidentialité et conditions").foregroundStyle(V3C.ink); Spacer(); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
                .padding(.horizontal, 16).frame(minHeight: 50).contentShape(Rectangle())
        }.buttonStyle(V3PressStyle()).v3Card()
        NSourceButton(title: "Sources des calculs et des aliments")
        Text("La suppression efface définitivement ton compte, tes séances, tes photos, tes amis et tes commentaires du serveur.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 16)
            .sheet(item: Binding(get: { file.map { IDBox(id: $0.path) } }, set: { if $0 == nil { file = nil } })) { b in ActivitySheet(url: URL(fileURLWithPath: b.id)) }
            .task { struct M: Decodable { var email: String? }; if let m = try? await Social.shared.get(M.self, "/me") { mail = m.email ?? "" } }
            .alert("E-mail du compte", isPresented: $mailEdit) {
                TextField("toi@exemple.fr", text: $mailNew).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Annuler", role: .cancel) {}
                Button("Enregistrer") { saveMail() }
            } message: { Text("Il sert à recevoir un lien si tu oublies ton mot de passe. Il n'est jamais montré aux autres.") }
            .alert("Supprimer ton compte ?", isPresented: $askDelete) {
                TextField("SUPPRIMER", text: $typed).textInputAutocapitalization(.characters)
                Button("Annuler", role: .cancel) {}
                Button("Supprimer définitivement", role: .destructive) { delete() }
            } message: { Text(admin ? "Le compte administrateur ne peut pas être supprimé depuis l'app." : "C'est définitif : rien ne pourra être récupéré. Pense à télécharger tes données avant. Écris SUPPRIMER pour confirmer.") }
    }
    func saveMail() {
        let e = mailNew.trimmingCharacters(in: .whitespaces).lowercased(); guard e != mail else { return }
        Task { @MainActor in
            do { _ = try await Social.shared.call("/me", "POST", ["email": e]); mail = e; err = ""; UINotificationFeedbackGenerator().notificationOccurred(.success) }
            catch { err = error.localizedDescription }
        }
    }
    func export() {
        exporting = true; err = ""
        Task { @MainActor in
            do {
                let data = try await Social.shared.call("/me/export")
                let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("antares-mes-donnees-\(f.string(from: Date())).json")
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
                ProfilePhoto.shared.remove()
                for k in ["socGymAsked", "tourDone", "welcomePending", "googleNew", "avatarSent"] { UserDefaults.standard.removeObject(forKey: k) }
                Social.shared.reset()
                PhoneUI.shared.command("wipeall")
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch { err = error.localizedDescription }
            deleting = false
        }
    }
}
