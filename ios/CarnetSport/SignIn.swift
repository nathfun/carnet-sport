import SwiftUI
import AuthenticationServices
import CryptoKit

/// Connexion et création de compte : e-mail, Apple et Google.
/// Le serveur répond par une clé de session, que le moteur web utilise pour ouvrir le compte et récupérer les données.
@MainActor final class SignIn: NSObject, ObservableObject {
    static let shared = SignIn()
    /// Ce qu'il manque après Apple ou Google.
    enum Need: Equatable { case pseudo(ticket: String, name: String), password(ticket: String, email: String) }
    @Published var busy = false
    @Published var error = ""
    @Published var need: Need?
    /// Le serveur a dit oui, le compte s'ouvre.
    @Published var opening = false
    /// Ce que le serveur propose. Un bouton ne s'affiche que s'il marche.
    @Published var google = false
    @Published var apple = false
    private var web: ASWebAuthenticationSession?
    private var nonce = ""

    private struct Reply: Decodable { var token, ticket, need, name, email, error: String?; var google, apple, ok: Bool? }
    private struct Failure: LocalizedError { let text: String; var errorDescription: String? { text } }

    private func call(_ path: String, _ body: [String: String]? = nil) async throws -> Reply {
        guard let url = URL(string: AntaresServer.base + path) else { throw Failure(text: "Adresse invalide.") }
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        if let body {
            r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let data: Data, res: URLResponse
        do { (data, res) = try await URLSession.shared.data(for: r) }
        catch { throw Failure(text: "Pas de connexion internet. La première connexion a besoin du réseau.") }
        let j = (try? JSONDecoder().decode(Reply.self, from: data)) ?? Reply()
        guard let h = res as? HTTPURLResponse, (200..<300).contains(h.statusCode) else { throw Failure(text: j.error ?? "Le serveur ne répond pas. Réessaie dans un instant.") }
        return j
    }

    func start() {
        busy = false; opening = false; error = ""; need = nil
        Task { @MainActor in
            for wait in [0, 4, 15] {
                if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait) * 1_000_000_000) }
                if let j = try? await call("/auth/status") { google = j.google == true; apple = j.apple == true; return }
            }
        }
    }
    private func run(_ path: String, _ body: [String: String]) {
        guard !busy else { return }
        busy = true; error = ""
        Task { @MainActor in
            do { handle(try await call(path, body)) } catch { fail(error.localizedDescription) }
        }
    }
    private func handle(_ j: Reply) {
        if let t = j.token { open(t); return }
        if let t = j.ticket {
            busy = false
            need = j.need == "pass" ? .password(ticket: t, email: j.email ?? "") : .pseudo(ticket: t, name: j.name ?? "")
            return
        }
        fail("Connexion refusée. Réessaie.")
    }
    /// Le moteur web ouvre le compte, puis répond avec « gres ».
    private func open(_ token: String) {
        need = nil; opening = true
        PhoneUI.shared.command("gtoken", token)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            if busy { fail("C'est plus long que prévu. Vérifie ton réseau et réessaie.") }
        }
    }
    func receive(_ body: [String: Any]) {
        busy = false; opening = false
        if body["ok"] as? Bool == true { Haptic.note(.success) } else { fail(body["err"] as? String ?? "Connexion impossible.") }
    }
    private func fail(_ m: String) { busy = false; opening = false; error = m; Haptic.note(.error) }

    // MARK: e-mail

    func login(_ who: String, _ pass: String) { run("/auth/login", ["u": who, "pass": pass]) }
    func register(pseudo: String, name: String, email: String, pass: String) { run("/auth/register", ["u": pseudo, "name": name, "email": email, "pass": pass]) }
    func finish(ticket: String, pseudo: String, name: String) { run("/auth/finish", ["ticket": ticket, "u": pseudo, "name": name]) }
    func link(ticket: String, pass: String) { run("/auth/link", ["ticket": ticket, "pass": pass]) }
    func forgot(_ email: String) async -> Bool {
        guard !busy else { return false }
        busy = true; error = ""; defer { busy = false }
        do { _ = try await call("/auth/forgot", ["email": email]); return true } catch { self.error = error.localizedDescription; return false }
    }

    // MARK: Google

    func withGoogle() {
        guard !busy else { return }
        // Le serveur ne reçoit que l'empreinte de ce secret. Sans le secret, le code rendu à la fin ne sert à rien à une autre app.
        let secret = SymmetricKey(size: .bits256).withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() }
        let mark = SHA256.hash(data: Data(secret.utf8)).map { String(format: "%02x", $0) }.joined()
        guard let url = URL(string: AntaresServer.google + "?app=" + mark) else { return }
        error = ""; busy = true
        let s = ASWebAuthenticationSession(url: url, callbackURLScheme: "antares") { [weak self] back, err in
            Task { @MainActor in
                guard let self else { return }
                self.web = nil
                if let e = err as? ASWebAuthenticationSessionError, e.code == .canceledLogin { self.busy = false; return }
                guard let back, let q = URLComponents(url: back, resolvingAgainstBaseURL: false)?.queryItems else { self.fail("Connexion avec Google interrompue."); return }
                func v(_ n: String) -> String? { q.first { $0.name == n }?.value }
                if let e = v("error") { self.fail(e); return }
                if let code = v("c") { self.busy = false; self.run("/auth/web", ["c": code, "n": secret]); return }
                self.handle(Reply(token: v("token"), ticket: v("ticket"), need: v("need"), name: v("name"), email: v("email")))
            }
        }
        s.presentationContextProvider = self
        web = s
        if !s.start() { fail("Impossible d'ouvrir la connexion avec Google.") }
    }

    // MARK: Apple

    func withApple() {
        guard !busy else { return }
        error = ""; busy = true
        // Apple signe l'empreinte de ce nombre à usage unique ; le serveur vérifie qu'elle correspond.
        nonce = SymmetricKey(size: .bits256).withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() }
        let r = ASAuthorizationAppleIDProvider().createRequest()
        r.requestedScopes = [.fullName, .email]
        r.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
        let c = ASAuthorizationController(authorizationRequests: [r])
        c.delegate = self; c.presentationContextProvider = self
        c.performRequests()
    }
    private var window: ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
    }
}

extension SignIn: ASWebAuthenticationPresentationContextProviding, ASAuthorizationControllerPresentationContextProviding, ASAuthorizationControllerDelegate {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { window }
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor { window }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        busy = false
        guard let c = authorization.credential as? ASAuthorizationAppleIDCredential, let t = c.identityToken, let token = String(data: t, encoding: .utf8) else { fail("Apple n'a pas répondu. Réessaie."); return }
        // Apple ne donne le prénom que la toute première fois.
        let code = c.authorizationCode.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        run("/auth/apple", ["token": token, "nonce": nonce, "code": code, "name": c.fullName?.givenName ?? ""])
    }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        if (error as? ASAuthorizationError)?.code == .canceled { busy = false; return }
        fail("La connexion avec Apple n'a pas marché. Vérifie que ton iPhone est connecté à ton compte Apple.")
    }
}
