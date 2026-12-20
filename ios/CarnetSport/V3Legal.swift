import SwiftUI

/// Politique de confidentialité et mentions légales (même texte que privacy.html sur le site).
enum V3LegalText {
    static let updated = "20 décembre 2026"
    static let contact = "[ton e-mail de contact]"
    static let sections: [(String, String)] = [
        ("Qui sommes-nous", "Antares est une application de suivi sportif (musculation, course, vélo) éditée par Nathan Bouvier, à titre personnel. Contact : \(contact)."),
        ("Ce que l'app enregistre", "• Ton compte : prénom, pseudo, mot de passe (stocké chiffré, jamais lisible), et ton adresse e-mail si tu te connectes avec Google.\n• Tes entraînements : séances, exercices, séries, charges, records, courses et sorties vélo.\n• Tes mesures, si tu les saisis : année de naissance, sexe, taille, poids, mensurations, masse grasse. Ce sont des données de santé : elles ne servent qu'à tes calculs et ne sont jamais partagées.\n• Tes photos : photo de profil (visible par les autres membres) et photos de progrès (privées).\n• Le social : tes amis, abonnements, réactions, commentaires et ta salle si tu l'indiques.\n• Strava, si tu le connectes : tes activités et leurs données (distance, temps, tracé, fréquence cardiaque)."),
        ("Apple Santé", "Avec ton accord (demandé par iOS), l'app peut lire tes pesées et enregistrer tes séances de musculation. Ces données restent dans ton compte, ne servent jamais à la publicité et ne sont jamais vendues ni transmises à des tiers."),
        ("Pourquoi", "Uniquement pour faire fonctionner l'app : synchroniser tes appareils, calculer tes progrès, afficher ton fil et celui de tes amis. Pas de publicité, pas de revente de données, pas de profilage."),
        ("Qui voit quoi", "Tu choisis dans Confidentialité : tout le monde, tes amis ou personne. Tes mesures, tes photos de progrès et tes tracés GPS ne sont jamais visibles par les autres. Celui qui gère le serveur s'engage à ne pas consulter les comptes, sauf pour résoudre un problème technique que tu signales."),
        ("Où sont les données", "Sur les serveurs de Cloudflare, Inc. (hébergeur), protégés par une connexion chiffrée. Certains serveurs peuvent se trouver hors de l'Union européenne ; Cloudflare applique les clauses contractuelles types de la Commission européenne."),
        ("Combien de temps", "Tant que ton compte existe. Si tu le supprimes, tout est effacé du serveur immédiatement et définitivement."),
        ("Tes droits (RGPD)", "Tu peux à tout moment télécharger toutes tes données et supprimer ton compte depuis Réglages › Compte › Mes données. Tu peux aussi demander une correction en écrivant au contact ci-dessus. Si tu estimes que tes droits ne sont pas respectés, tu peux saisir la CNIL (cnil.fr)."),
        ("Âge minimum", "L'app est destinée aux personnes de 15 ans ou plus."),
        ("Marques", "Les noms de salles de sport (On Air, Basic-Fit, Fitness Park…) servent uniquement à indiquer où tu t'entraînes. Antares n'est affiliée à aucune de ces enseignes ; les marques citées appartiennent à leurs propriétaires. Strava et Apple Santé sont des marques de leurs propriétaires respectifs."),
    ]
}

struct V3LegalPage: View {
    var body: some View {
        V3Page(title: "Confidentialité") {
            Text("Politique de confidentialité et mentions légales · mise à jour le \(V3LegalText.updated)").font(.footnote).foregroundStyle(.secondary)
            ForEach(V3LegalText.sections, id: \.0) { s in
                VStack(alignment: .leading, spacing: 8) {
                    Text(s.0).font(.headline)
                    Text(s.1).font(.subheadline).foregroundStyle(V3C.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).v3Card()
            }
        }
    }
}

/// Ligne d'accord sous les boutons de création de compte.
struct V3ConsentLine: View {
    @State private var show = false
    var body: some View {
        Button { show = true } label: {
            (Text("En continuant, tu acceptes la ") + Text("politique de confidentialité").underline().foregroundColor(V3C.accentSoft) + Text(" d'Antares."))
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
        }.buttonStyle(.plain)
        .sheet(isPresented: $show) { NavigationStack { V3LegalPage().background(V3Background()).toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { show = false } } } }.presentationDragIndicator(.visible) }
    }
}
