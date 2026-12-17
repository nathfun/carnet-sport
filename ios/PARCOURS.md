# Carnet Test · guide de la nouvelle version

## Sur le Mac

Ouvre **CarnetTest.xcodeproj**. Choisis le schéma **CarnetSport** et ton iPhone dans la barre du haut, puis lance avec **⌘ R**. Recommence avec **CarnetWatch** et la montre jumelée. Vérifie que le nom affiché est **Carnet Test**. Garde les identifiants de test pour conserver la séparation avec la V1. La compilation locale n’installe rien sur tes appareils.

Carnet Test contient les fichiers de l’interface dans l’application. Les cinq modèles de départ sont disponibles sans connexion. Ouvre l’app sur les deux appareils au moins une fois pour les transférer. Pour les essais fictifs, reste en mode local. Si tu connectes ton compte habituel, les données peuvent être fusionnées avec son historique. Les entraînements de cette version de test ne sont pas ajoutés dans Forme.

## Où aller

| Écran | Utilisation |
| --- | --- |
| Accueil | Lancer ou reprendre la séance, choisir un autre modèle, consulter la semaine et les derniers entraînements. |
| Réglages en haut à droite | Configurer les jours et l’heure, choisir l’objectif nutrition et l’ambiance, ouvrir les connexions Apple. |
| Séances | Retrouver la semaine, le mois, les modèles et les exercices. |
| Mode salle | Balayer entre les exercices. Toucher une série déjà cochée pour la corriger. Les commandes avancées donnent accès à la V1, notamment aux paliers et démonstrations. |
| Progrès | Journal, bilan du mois, mesures et photos, records et badges. |
| Outils | Nutrition, calculatrices et outils existants. |
| Moi | Profil, progrès, apparence et réglages du compte. |

L’assistant de semaine répartit les modèles dans leur ordre actuel. Il laisse les autres rendez-vous en place. Vérifie le planning avant l’export dans Calendrier. Les événements exportés durent une heure. Une modification ultérieure dans Carnet ne déplace pas les événements déjà ajoutés.

Les trois palettes de l’accueil et du mode salle sont **Braise** (orange), **Lagune** (menthe) et **Graphite** (jaune sur noir). Les anciens thèmes restent sélectionnables dans Moi pour les écrans classiques.

## Essai recommandé

1. **Sans réseau.** Passe en mode avion, réactive le Bluetooth. Ouvre la séance de ton choix sur l’iPhone. Valide une série de 8 à 40 kg. Vérifie le chrono et la série suivante au poignet. Sur l’iPhone, corrige la première série à 9 répétitions. Vérifie que le chrono ne repart pas.
2. **Écran verrouillé.** Teste le bouton +15 s et le passage du repos depuis la Live Activity. Sur la montre, touche Modifier kg / reps, tourne la couronne et bascule entre les deux valeurs. Vérifie les vibrations et la fréquence cardiaque.
3. **Montre seule.** Choisis une séance préchargée, éloigne-toi de l’iPhone, valide les séries et termine. Rouvre les deux apps ensemble pour vider la file d’attente. Contrôle le volume, la durée et l’absence de doublon. Une séance de 8 × 40 kg doit compter pour 320 kg hors échauffement.
4. **Tapis ou vélo.** Depuis la liste sur la montre, descends jusqu’à Cardio en salle. Renseigne la distance de la machine en kilomètres avec la couronne sur l’appareil qui terminera la sortie. La durée est chronométrée. Pour une sortie extérieure, utilise Exercice ou Garmin.
5. **Santé.** Seulement si tu veux importer tes données réelles, active les options voulues puis autorise la lecture. L’import lit les 30 derniers jours. Les données Garmin doivent être déjà visibles dans Santé. Les cartes et temps intermédiaires dépendent des points GPS disponibles. Le rapprochement avec Strava repose sur le sport et un départ à moins de deux minutes. Un nouvel import ne complète pas un tracé déjà importé sans GPS.
6. **Photos.** Dans Progrès puis Corps et photos, compare deux dates. La prise guidée et la vidéo nécessitent les fonctions caméra et enregistrement du moteur web. Les nouvelles photos corporelles sont exclues des envois au serveur. Les éventuelles copies déjà synchronisées ne sont pas supprimées.
7. **Raccourcis.** Cherche Lancer ma séance dans Raccourcis. Si aucune séance n’est planifiée aujourd’hui, l’action ouvre l’accueil. Les playlists Apple Music proviennent de la bibliothèque de l’appareil.

## Limites à connaître

- Démarre une seule séance pour les deux appareils. En cas de coupure, poursuis sur un seul appareil. Une même série validée simultanément conserve la première version enregistrée sur le téléphone. La correction reste possible. Les séries reçues après la fin sont rapprochées par exercice et numéro si elles sont horodatées avant la fin. Les records et le récapitulatif déjà affiché peuvent alors différer du journal final.
- Les relevés cardio sont espacés d’au moins cinq secondes. Les zones sont des estimations. Les pauses comptent pour l’exercice affiché. Les calories nécessitent des mesures d’énergie et de pouls transmises par la montre.
- L’import Santé est facultatif. Sa mise à jour automatique se fait lors de l’ouverture au premier plan. Les sorties importées sont marquées privées. Le poids et les activités importés peuvent être synchronisés avec le compte connecté.
- **CarnetTest** contient les widgets en accès rapide. La variante **CarnetWidgets** demande le groupe partagé group.com.nathfun.carnettest pour afficher les chiffres et le planning. Utilise-la uniquement si la signature de ton équipe autorise ce groupe pour les quatre cibles. Elle utilise les identifiants de Carnet Test.
- Le projet **CarnetSport** standard charge toujours le site distant. Ne l’installe pas pour cet essai. La publication coordonnée de sa partie web et de son serveur reste à faire.
