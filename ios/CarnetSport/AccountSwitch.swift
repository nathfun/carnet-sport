import Foundation

/// Un autre compte s'ouvre sur cet iPhone : ce qui appartient au compte d'avant ne doit pas le suivre.
/// Les données du compte sont déjà vidées par la page (sync.js, wipe). Ici : la photo de profil, les photos de recettes,
/// ce qui reste en mémoire, et les choix personnels (Apple Santé, partage des sorties, couleur et fond de l'app), rangés séparément pour chaque compte.
@MainActor enum AccountSwitch {
    private static let last = "accountHandle"
    /// Retrouvés quand la personne se reconnecte.
    private static let kept = ["healthOwner", "healthAuto", "healthShare", "healthAsked", "avatarSent", "socGymAsked", "recapSeen",
                               "v3Accent", "v3Light", "finishStyle", "kgStep", "libMine"]

    /// Appelé à chaque nouvel état, avant qu'il s'affiche.
    static func check(_ u: String) {
        guard !u.isEmpty else { return }
        let d = UserDefaults.standard, old = d.string(forKey: last)
        if old != u {
            // Première ouverture après la mise à jour : les réglages en place sont ceux du compte connecté.
            if let old {
                for k in kept {
                    if let v = d.object(forKey: k) { d.set(v, forKey: k + "@" + old) } else { d.removeObject(forKey: k + "@" + old) }
                    if let v = d.object(forKey: k + "@" + u) { d.set(v, forKey: k) } else { d.removeObject(forKey: k) }
                }
                d.removeObject(forKey: "fuelQueue")
                Social.shared.reset(); CoachAI.shared.reset(); V3Store.shared.forget()
            }
            d.set(u, forKey: last)
        }
        ProfilePhoto.shared.use(u)
        DishPhotos.shared.use(u)
    }
    /// Compte supprimé : ses choix ne restent pas sur l'iPhone.
    static func erase() {
        let d = UserDefaults.standard
        if d.string(forKey: "healthHolder") == d.string(forKey: last) { d.removeObject(forKey: "healthHolder") }
        for k in kept { d.removeObject(forKey: k); if let u = d.string(forKey: last) { d.removeObject(forKey: k + "@" + u) } }
        DishPhotos.shared.erase()
    }
    /// Range un fichier d'avant la séparation des comptes au nom du compte connecté.
    static func adopt(_ legacy: URL, _ mine: URL) {
        let f = FileManager.default
        if f.fileExists(atPath: legacy.path), !f.fileExists(atPath: mine.path) { try? f.moveItem(at: legacy, to: mine) }
    }
}
