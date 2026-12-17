# Carnet · bilan de la version de test

La version de travail se trouve sur la branche locale `v2/watch`. Le site, le serveur en ligne et les applications installées ont été laissés en place. [Guide d’essai](ios/PARCOURS.md).

## Ce qui a été traité

| Chantier | Dans cette version | Ce qui reste à confirmer ou à développer |
| --- | --- | --- |
| 1 · Navigation | Cinq entrées, lancement ou reprise et choix d’un autre modèle, glissement entre exercices. | Valider l’ergonomie en salle et le retour entre les écrans classiques et natifs. |
| 2 · Identité | Trois palettes pour l’accueil et la séance, flamme, grands chiffres, cartes et retour haptique. Comparaison de volume et accès à la story depuis le bilan. | Choisir le style final et harmoniser les écrans classiques, les illustrations et les médailles. |
| 3 · Montre | Programmes hors ligne, séries et repos partagés, couronne, calories, zones, courbe, cardio par exercice, tapis et vélo en salle. | Tester une longue déconnexion, les vibrations et l’écran verrouillé. Les données Santé dépendent des capteurs et permissions. |
| 4 · Imports | Santé sur 30 jours, poids, course, vélo, tracés facultatifs, rapprochement Strava. Les fichiers GPX, TCX et FIT restent accessibles. | Vérifier sur des sorties réelles Apple et Garmin. Tester la fusion avec le serveur avant déploiement. |
| 5 · Nutrition | Objectif au choix, portions favorites, compteur et rappel d’eau, suggestions et module nutrition existant. | Personnaliser les repas selon les goûts et contraintes, et approfondir les explications. |
| 6 · SwiftUI | Accueil, choix de séance, mode salle, correction d’une série, réglages Apple et assistant de semaine. | Le moteur de séance reste en JavaScript. Le journal complet, les plans et les options avancées restent des écrans web intégrés. |
| 7 · Hors ligne et services | Ressources embarquées dans Carnet Test, calendrier, raccourci de séance, bibliothèque musicale, accès Spotify, widgets et complication. | Lier les services réels. Spotify ouvre l’app ou le site. Son SDK et l’autorisation du fournisseur ne sont pas configurés. Les chiffres des widgets nécessitent App Groups. |
| 8 · Progrès | Profil séparé, bilan du mois, poids et mensurations, comparaison de deux dates, aide à la pose, export vidéo local sur moteur compatible, rappels. | Tester capture, export et droits d’accès sur iPhone. Les copies distantes antérieures restent à vérifier par le titulaire. |

## Comment le code s’enchaîne

1. **Démarrage.** `ios/CarnetSport/CarnetSportApp.swift` crée la fenêtre et active les communications. `NativeBridge.swift` charge les fichiers embarqués en test. `index.html` assemble les modules JavaScript. `style.css` habille les écrans classiques.
2. **Interface.** `Dashboard.swift` dessine l’accueil et la séance. Un appui envoie une commande à `native.js`. Celui-ci vérifie le numéro de séance, l’exercice et la série. `app.js` applique les règles, enregistre le brouillon ou la séance et recalcule les records.
3. **Montre.** `PhoneWatchLink.swift` transmet l’état à `WatchModel.swift`. `Offline.swift` permet de continuer sans téléphone. Un événement reste en attente jusqu’à confirmation. `WorkoutKeeper.swift` collecte le cardio et l’énergie.
4. **Données.** Le stockage web contient le journal et les réglages. IndexedDB conserve les médias. `sync.js` échange les données d’un compte connecté avec `worker/index.js`. Les fonctions Santé sont dans `HealthImport.swift`. Les analyses passent par `journal.js`, `desk.js` et `act.js`.
5. **Maintenance.** La prochaine simplification technique serait d’extraire les opérations de séance qui dépendent encore de clics simulés en fonctions testables, puis de partager un même moteur Swift entre iPhone et montre. Avant cette migration, comparer les résultats sur des séances avec échauffement, paliers, supersets et interruptions.

## Avant toute diffusion publique

**Nom.** Plusieurs fiches de suivi sportif utilisent déjà [Pump](https://apps.apple.com/us/app/pump-gym-workout-tracker/id6751585722), [Iron](https://apps.apple.com/us/app/iron-workout-tracker/id1479893244) ou [Sets](https://apps.apple.com/ae/app/sets-gym-tracker/id6762140699). Ce premier repérage ne tranche pas la disponibilité juridique. Carnet reste le nom de travail. Restent les recherches sur les marques proches, les registres INPI et EUIPO et les domaines.

**Données et contenu.** Documenter la provenance et les droits des médias de démonstration. Distinguer photos privées et médias d’exercices. Préparer l’information sur les données, tester export et suppression du compte, retrait des autorisations, suppression des médias distants et isolation entre profils. Ne pas utiliser les données personnelles du compte principal pour les essais publics.

**Distribution.** Préparer des identifiants développeur dédiés, une configuration de test du serveur et les autorisations partenaires. Mesurer les coûts de stockage et les délais de synchronisation. Valider les profils de signature, la bêta TestFlight et le modèle économique avant une publication. Aucune inscription, dépense ou mise en ligne n’a été effectuée.

**Idées de plus long terme.** Le bilan de séance exploite les règles locales de progression déjà présentes. Il n’y a pas d’appel à Claude, d’analyse automatique du sommeil ou de modification de la charge en fonction de la fatigue. Le tournage des vidéos personnelles et la sélection du nom restent ouverts.
