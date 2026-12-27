import SwiftUI

/// Politique de confidentialité et mentions légales (même texte que privacy.html sur le site).
enum V3LegalText {
    static let updated = "27 décembre 2026"
    static let contact = AppMode.contact
    static let app = AppMode.name
    static let sections: [(String, String)] = [
        ("Qui sommes-nous", "\(app) est une application de suivi sportif (musculation, course, vélo) éditée par Nathan Bouvier, à titre personnel. Contact : \(contact)."),
        ("Ce que l'app enregistre", "• Ton compte : prénom, pseudo, mot de passe (stocké sous forme d'empreinte, illisible même pour nous), ton adresse e-mail (pour te connecter et récupérer ton mot de passe, jamais montrée aux autres) et, si tu te connectes avec Apple ou Google, l'identifiant et l'adresse qu'ils nous transmettent.\n• Si tu acceptes les notifications : l'identifiant de notification de ton iPhone, pour te prévenir d'une demande d'ami. Il est effacé avec ton compte.\n• Tes entraînements : séances, exercices, séries, charges, records, courses et sorties vélo.\n• Tes mesures, si tu l'acceptes et les saisis : année de naissance, sexe, taille, poids, mensurations, masse grasse. Ce sont des données de santé : elles ne servent qu'à tes calculs et ne sont partagées avec personne, sauf si tu l'autorises toi-même pour ton coach (voir « Coach et intelligence artificielle »).\n• Tes photos : photo de profil (visible par les autres membres) et photos de progrès (privées).\n• Le social : tes amis, abonnements, réactions, commentaires et ta salle si tu l'indiques.\n• Tes sorties course et vélo, si tu autorises Apple Santé : distance, temps, tracé et fréquence cardiaque."),
        ("Apple Santé", "Avec ton accord (demandé par iOS), l'app peut importer tes courses et sorties vélo (avec le tracé, la fréquence cardiaque, la cadence et la puissance), lire tes pesées et enregistrer tes séances de musculation. Ces données restent dans ton compte, ne servent jamais à la publicité et ne sont jamais vendues. Tes amis ne voient tes sorties que si tu l'acceptes : la distance, la durée et le dénivelé, jamais le tracé ni ton cardio. Rien d'autre n'est transmis, sauf ton poids et ta fréquence cardiaque moyenne si tu l'autorises toi-même pour ton coach."),
        ("Pourquoi", "Uniquement pour faire fonctionner l'app : synchroniser tes appareils, calculer tes progrès, afficher ton fil et celui de tes amis. Pas de publicité, pas de revente de données, pas de profilage."),
        ("Qui voit quoi", "Tu choisis dans Confidentialité : tout le monde, tes amis ou personne. Tes mesures, tes photos de progrès et tes tracés GPS ne sont jamais visibles par les autres. Celui qui gère le serveur s'engage à ne pas consulter les comptes, sauf pour résoudre un problème technique que tu signales."),
        ("Nutrition et produits scannés", "Tes repas, ton objectif, tes goûts (régime, ingrédients évités) et ta base d'aliments sont enregistrés avec ton compte et ne sont visibles que par toi. Quand tu scannes ou cherches un produit de marque, ton iPhone interroge directement la base publique Open Food Facts : elle reçoit le code-barres ou les mots cherchés et ton adresse IP, jamais ton compte ni tes repas."),
        ("Coach et intelligence artificielle", "La discussion, les analyses et les bilans écrits par ton coach utilisent Claude, l'intelligence artificielle de la société Anthropic (États-Unis). Rien ne lui est envoyé sans ton accord, demandé avant la première utilisation. Sont envoyés : tes séances (charges, répétitions, ressenti, notes, records), la distance et la durée de tes courses, ton programme, ton objectif, ta salle et ton matériel, ton point sensible, tes préférences et ce que tu écris au coach. En option, que tu coches toi-même : ton âge, ta taille, ton sexe et tes mensurations, ton poids et ta fréquence cardiaque moyenne, tes apports en protéines. Ton nom, ton e-mail, ton pseudo, ton mot de passe, tes photos et tes tracés GPS ne sont jamais envoyés, alors évite de les écrire dans la discussion. Selon ses conditions pour les applications, Anthropic n'utilise pas ces échanges pour entraîner ses modèles sans autorisation et les supprime en général sous 30 jours, sauf obligation légale ou abus. La discussion est enregistrée dans ton compte et visible par toi seul, sauf une réponse du coach que tu choisis de signaler : son texte et ton pseudo sont alors envoyés à l'éditeur. Avant de commencer, tu indiques si tu as 15 à 17 ans ou 18 ans et plus. Entre 15 et 17 ans, ton poids, ta fréquence cardiaque et tes repas ne sont jamais envoyés, et le coach suit des règles plus prudentes. Tu peux retirer ton accord et tout effacer à tout moment dans Mon coach."),
        ("Photos et plats que tu publies", "Les photos et le texte que tu ajoutes à une séance sont visibles par les personnes choisies dans Confidentialité. Un plat est visible par toi, tes amis ou tous les membres, selon ton choix, avec ton pseudo et ton prénom. La position GPS et les informations de l'appareil sont retirées des photos avant l'envoi. Tu peux modifier ou supprimer chaque publication à tout moment. Les signalements que tu envoies sont lus par l'éditeur, jamais par la personne signalée."),
        ("Signaler un problème", "Ton message, ton pseudo, ton prénom, la version de l'app et le modèle de ton iPhone sont envoyés à l'éditeur pour qu'il puisse corriger. Ils sont effacés au bout de 180 jours, ou avec ton compte."),
        ("Où sont les données", "Sur les serveurs de Cloudflare, Inc. (hébergeur), protégés par une connexion chiffrée. Certains serveurs peuvent se trouver hors de l'Union européenne ; Cloudflare applique les clauses contractuelles types de la Commission européenne."),
        ("Combien de temps", "Tant que ton compte existe. Si tu le supprimes, tout est effacé du serveur immédiatement et définitivement."),
        ("Tes droits (RGPD)", "Tu peux à tout moment télécharger toutes tes données et supprimer ton compte depuis Réglages › Compte › Mes données. Tu peux aussi demander une correction en écrivant au contact ci-dessus. Si tu estimes que tes droits ne sont pas respectés, tu peux saisir la CNIL (cnil.fr)."),
        ("Âge minimum", "L'app est destinée aux personnes de 15 ans ou plus."),
        ("Marques", "Les noms de salles de sport (On Air, Basic-Fit, Fitness Park…) servent uniquement à indiquer où tu t'entraînes. \(app) n'est affiliée à aucune de ces enseignes ; les marques citées appartiennent à leurs propriétaires. Apple Santé et Apple Watch sont des marques d'Apple Inc."),
    ]
    static let terms: [(String, String)] = [
        ("L'app", "\(app) t'aide à suivre tes entraînements. En créant un compte, tu acceptes ces conditions. Il faut avoir 15 ans ou plus, donner de vraies informations et garder ton mot de passe pour toi."),
        ("Ta santé d'abord", "\(app) donne des repères, pas un avis médical. Demande l'avis d'un médecin avant de commencer ou de reprendre le sport, et arrête si tu as mal. Tu t'entraînes sous ta propre responsabilité."),
        ("Ton coach", "Les textes du coach sont écrits par une intelligence artificielle : elle peut se tromper. Vérifie ce qui te paraît bizarre, et n'applique jamais un conseil qui te fait mal. Elle ne remplace ni un médecin, ni un kiné, ni un coach diplômé. L'usage est illimité dans une limite raisonnable : au-delà, les réponses deviennent plus courtes, puis les analyses sont calculées par l'app et la discussion est limitée à quelques messages par jour jusqu'au mois suivant."),
        ("Ce que tu publies", "Publie seulement des photos et des textes à toi, ou que tu as le droit d'utiliser : une photo trouvée sur internet appartient en général à son auteur. Tes séances, plats, photos et commentaires restent à toi. Tu nous autorises seulement à les stocker et à les montrer aux personnes que tu as choisies, le temps que ton compte existe."),
        ("Ce qui est interdit", "Tolérance zéro pour les insultes, le harcèlement, la haine, les contenus sexuels ou violents, l'usurpation d'identité, le spam et tout ce qui est illégal. Il est aussi interdit d'essayer de pirater l'app ou d'accéder aux données des autres."),
        ("Signaler et bloquer", "Tu peux signaler un profil, une séance, un plat ou un commentaire, et bloquer quelqu'un, depuis le menu ⋯. Les signalements sont examinés sous 24 heures. Un contenu signalé par trois personnes est masqué automatiquement en attendant cet examen. Un contenu interdit est supprimé, son auteur en est informé avec le motif, et il peut perdre le droit de publier, l'accès au social ou son compte. Les auteurs ou photographes qui reconnaissent leur œuvre peuvent demander son retrait au contact indiqué dans la politique de confidentialité. Pour contester une décision, écris au contact indiqué dans la politique de confidentialité."),
        ("Abonnement Premium", "Premium est facultatif et se paie avec ton compte Apple, au prix affiché avant l'achat. Il se renouvelle automatiquement, sauf si tu l'annules au moins 24 heures avant la fin de la période, dans les réglages de ton compte App Store. Après l'annulation, tu gardes Premium jusqu'à la fin de la période payée. Les remboursements se demandent à Apple. Le reste de l'app reste gratuit."),
        ("Disponibilité", "On fait au mieux pour que l'app marche tout le temps, sans pouvoir le garantir. Pense à télécharger tes données de temps en temps."),
        ("Fin", "Tu peux supprimer ton compte à tout moment dans Réglages › Compte. Ces conditions suivent le droit français. Si elles changent de façon importante, tu seras prévenu dans l'app."),
    ]
}

struct V3LegalPage: View {
    @State private var tab = 0
    var body: some View {
        V3Page(title: "Infos légales") {
            Text("Mise à jour le \(V3LegalText.updated)").font(.footnote).foregroundStyle(.secondary)
            V3Segment(options: ["Confidentialité", "Conditions"], selected: $tab)
            ForEach(tab == 0 ? V3LegalText.sections : V3LegalText.terms, id: \.0) { s in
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
            (Text("En continuant, tu acceptes les ") + Text("conditions d'utilisation et la politique de confidentialité").underline().foregroundColor(V3C.accentSoft) + Text(" de l'app."))
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
        }.buttonStyle(.plain)
        .sheet(isPresented: $show) { NavigationStack { V3LegalPage().background(V3Background()).toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { show = false } } } }.foregroundStyle(V3C.ink).preferredColorScheme(V3C.scheme).presentationDragIndicator(.visible) }
    }
}
