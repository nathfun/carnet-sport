import SwiftUI
import AuthenticationServices

/// L'autorisation de Strava, dans une fenêtre de l'iPhone. L'app suit la réponse du serveur, ferme la fenêtre et dit ce qu'il en est.
@MainActor final class StravaLink: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    struct Last: Decodable, Equatable { let id, n: String }
    private struct Answer: Decodable { let connected, write: Bool; var last: Last? }
    private struct Address: Decodable { let url: String }

    /// Ce que l'app est en train de faire, écrit sur le bouton.
    @Published private(set) var busy: String?
    @Published private(set) var problem: String?
    @Published private(set) var done = false
    @Published private(set) var last: Last?
    private var web: ASWebAuthenticationSession?
    private var closed = false

    func start(write: Bool) {
        guard busy == nil else { return }
        Haptic.hit(.light)
        withAnimation(V3Motion.touch) { busy = "Ouverture de Strava…"; problem = nil }
        Task { await run(write) }
    }
    /// La dernière séance de muscu, pour montrer si elle est sur Strava.
    func look() async { if let s = await state(), s.write { withAnimation(V3Motion.pass) { last = s.last } } }

    private func state() async -> Answer? { await Nut.shared.get(Answer.self, "stravaetat") }
    private func run(_ write: Bool) async {
        let url: URL
        do {
            let a = try await Nut.shared.call(Address.self, "stravalien", ["write": write], wait: 20)
            guard let u = URL(string: a.url) else { return end("L'adresse de Strava est illisible. Réessaie dans un moment.") }
            url = u
        } catch { return end(error.localizedDescription) }

        closed = false
        let s = ASWebAuthenticationSession(url: url, callbackURLScheme: "antares") { [weak self] _, _ in Task { @MainActor in self?.closed = true } }
        s.presentationContextProvider = self
        web = s
        guard s.start() else { return end("La fenêtre de Strava ne s'ouvre pas. Réessaie.") }
        withAnimation(V3Motion.touch) { busy = "En attente de Strava…" }

        // Fenêtre ouverte : dès que le serveur a l'accord, on laisse lire « Strava connecté », puis on la referme.
        while !closed {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if !closed, let r = await state(), r.write == true || (!write && r.connected) {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                web?.cancel()
                return await win(r)
            }
        }
        // Fenêtre fermée à la main : la réponse a pu arriver juste avant.
        withAnimation(V3Motion.touch) { busy = "Vérification…" }
        var seen: Answer?
        for wait in [0, 2, 4] {
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait) * 1_000_000_000) }
            seen = await state()
            if let r = seen, r.write || (!write && r.connected) { return await win(r) }
        }
        end(seen == nil ? "Le serveur ne répond pas. Vérifie ton réseau, puis réessaie."
                        : "Strava n'a pas donné l'autorisation. Réessaie, et laisse toutes les cases cochées avant de toucher « Autoriser ».")
    }
    private func win(_ r: Answer) async {
        web = nil
        if r.write { await Nut.shared.act("stravaauto", ["on": true]) }
        PhoneUI.shared.command("acct")
        Haptic.note(.success)
        withAnimation(V3Motion.pass) { busy = nil; done = r.write; last = r.last }
    }
    private func end(_ m: String) {
        web = nil
        PhoneUI.shared.command("acct")
        Haptic.note(.error)
        withAnimation(V3Motion.pass) { busy = nil; problem = m }
    }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
    }
}
