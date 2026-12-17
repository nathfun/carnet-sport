# Carnet Test · guide de la nouvelle version

## Sur le Mac

Ouvre **CarnetTest.xcodeproj**. Choisis le schéma **CarnetSport** et ton iPhone dans la barre du haut, puis lance avec **⌘ R**. Recommence avec **CarnetWatch** et la montre jumelée. Vérifie que le nom affiché est **Carnet Test**. Garde les identifiants de test pour conserver la séparation avec la V1. La compilation locale n’installe rien sur tes appareils.

Carnet Test contient les fichiers de l’interface dans l’application. Les cinq modèles de départ sont disponibles sans connexion. Ouvre l’app sur les deux appareils au moins une fois pour les transférer. Pour les essais fictifs, reste en mode local. Si tu connectes ton compte habituel, les données peuvent être fusionnées avec son historique. Les entraînements de cette version de test ne sont pas ajoutés dans Forme.

## Où aller

| Écran | Utilisation |
| --- | --- |
| Accueil | Lancer ou reprendre la séance, choisir un autre modèle, consulter la semaine et les derniers entraînements. |
| Réglages en haut à droite | Configurer les jours et l’heure, choisir l’objectif nutrition et l’ambiance, ouvrir les connexions Apple. |
| Séances | Mes modèles en premier. Depuis chaque fiche, modifier, planifier ou lancer une séance. Calendrier et Exercices restent accessibles. |
| Mode salle | Tableau SwiftUI par défaut si aucune préférence enregistrée. Modifier directement les charges et les répétitions. Balayer pour changer d’exercice. Fin ouvre un choix entre enregistrer, reprendre plus tard, abandonner ou continuer. Le mode simplifié reste disponible dans les réglages iPhone. |
| Progrès | Journal, Performances et Corps. Historique donne accès à toutes les séances avec recherche, modification et suppression confirmée. |
| Outils | Les six outils sont classés dans Entraînement, Alimentation et Accompagnement. |
| Moi | Profil, progrès, apparence et réglages du compte. |

L’assistant de semaine répartit les modèles dans leur ordre actuel. Il laisse les autres rendez-vous en place. Vérifie le planning avant l’export dans Calendrier. Les événements exportés durent une heure. Une modification ultérieure dans Carnet ne déplace pas les événements déjà ajoutés.

Les trois palettes de l’accueil et du mode salle sont **Braise** (orange), **Lagune** (menthe) et **Graphite** (jaune sur noir). Les anciens thèmes restent sélectionnables dans Moi pour les écrans classiques.

## Essai recommandé

1. **Sans réseau.** Passe en mode avion, réactive le Bluetooth. Ouvre la séance de ton choix sur l’iPhone. Valide une série de 8 à 40 kg. Vérifie le chrono et la série suivante au poignet. Sur l’iPhone, corrige la première série à 9 répétitions. Vérifie que le chrono ne repart pas.
2. **Écran verrouillé.** Teste le bouton +15 s et le passage du repos depuis la Live Activity. Sur la montre, touche la ligne de charge et répétitions, tourne la couronne puis bascule entre les valeurs. Le bouton ••• ouvre les exercices, le résumé et les choix de fin de séance. Vérifie les vibrations et la fréquence cardiaque.
3. **Montre seule.** Choisis une séance préchargée, éloigne-toi de l’iPhone, valide les séries et termine. Rouvre les deux apps ensemble pour vider la file d’attente. Contrôle le volume, la durée et l’absence de doublon. Une séance de 8 × 40 kg doit compter pour 320 kg hors échauffement.
4. **Tapis ou vélo.** Depuis la liste sur la montre, descends jusqu’à Cardio en salle. Renseigne la distance de la machine en kilomètres avec la couronne sur l’appareil qui terminera la sortie. La durée est chronométrée. Pour une sortie extérieure, utilise Exercice ou Garmin.
5. **Santé.** Seulement si tu veux importer tes données réelles, active les options voulues puis autorise la lecture. L’import lit les 30 derniers jours. Les données Garmin doivent être déjà visibles dans Santé. Les cartes et temps intermédiaires dépendent des points GPS disponibles. Le rapprochement avec Strava repose sur le sport et un départ à moins de deux minutes. Un nouvel import ne complète pas un tracé déjà importé sans GPS.
6. **Photos.** Dans Progrès puis Corps et photos, compare deux dates. La prise guidée et la vidéo nécessitent les fonctions caméra et enregistrement du moteur web. Les nouvelles photos corporelles sont exclues des envois au serveur. Les éventuelles copies déjà synchronisées ne sont pas supprimées.
7. **Raccourcis.** Cherche Lancer ma séance dans Raccourcis. Si aucune séance n’est planifiée aujourd’hui, l’action ouvre l’accueil. Les playlists Apple Music proviennent de la bibliothèque de l’appareil.

## Corriger une séance passée

Dans **Progrès → Historique**, recherche une date, un nom ou un exercice. Touche **Modifier**. Les modifications restent dans le formulaire tant que tu ne les enregistres pas. Tu peux modifier le nom, les notes et les séries, ajouter un exercice ou corriger les paliers. Les horaires et les mesures des sorties importées restent liés à leur source. La suppression demande une confirmation et concerne le journal Carnet, sans supprimer le modèle ni l’activité d’origine dans Santé ou Strava. Les statistiques de charge et de volume sont recalculées. Les badges déjà obtenus sont conservés.

## Limites à connaître

- Démarre une seule séance pour les deux appareils. En cas de coupure, poursuis sur un seul appareil. Une même série validée simultanément conserve la première version enregistrée sur le téléphone. La correction reste possible. Les séries reçues après la fin sont rapprochées par exercice et numéro si elles sont horodatées avant la fin. Les records et le récapitulatif déjà affiché peuvent alors différer du journal final.
- Les relevés cardio sont espacés d’au moins cinq secondes. Les zones sont des estimations. Les pauses comptent pour l’exercice affiché. Les calories nécessitent des mesures d’énergie et de pouls transmises par la montre.
- L’import Santé est facultatif. Sa mise à jour automatique se fait lors de l’ouverture au premier plan. Les sorties importées sont marquées privées. Le poids et les activités importés peuvent être synchronisés avec le compte connecté.
- **CarnetTest** contient les widgets en accès rapide. La variante **CarnetWidgets** demande le groupe partagé group.com.nathfun.carnettest pour afficher les chiffres et le planning. Utilise-la uniquement si la signature de ton équipe autorise ce groupe pour les quatre cibles. Elle utilise les identifiants de Carnet Test.
- Le projet **CarnetSport** standard charge toujours le site distant. Ne l’installe pas pour cet essai. La publication coordonnée de sa partie web et de son serveur reste à faire.

## Nouveaux écrans SwiftUI

- Dans Séances, rechercher un modèle ou un muscle, ouvrir Modifier, déplier un exercice, modifier son repos et utiliser le bouton d’édition pour déplacer ou retirer des exercices. OK enregistre le brouillon. Annuler le laisse de côté. Le bouton de duplication crée une copie avec les modifications. Les illustrations, médias et options avancées restent dans la liste illustrée.
- Dans les réglages de l’accueil, désactiver Mode salle simplifié puis vérifier que Tableau SwiftUI est actif. La coche valide la ligne, le bouton d’enregistrement corrige une série validée. Saisir une charge et changer d’exercice sans valider. Au retour, vérifier la charge dans le brouillon et l’absence de repos automatique. Le numéro de série ouvre le menu du type, de l’annulation ou de la suppression. Les médias et l’aide aux charges utilisent encore le mode complet. Pour retrouver le tableau natif, réduire la séance et la reprendre.
- Dans Progrès, choisir 4, 8 ou 12 semaines calendaires, semaine actuelle incluse. Le total des séances inclut les sorties. Le lien Historique permet les corrections et suppressions. Journal détaillé ouvre les autres analyses.
- Le bilan affiche le travail enregistré des 72 dernières heures par groupe musculaire principal. Les délais proviennent du journal et ne mesurent pas la récupération physiologique. Les propositions de hausse sont locales. Elles sont suspendues après une séance difficile ou épuisante, en décharge ou avec des séries de travail incomplètes, spéciales ou à charges différentes. Aucun appel à un service d’IA.

## Modèles et bibliothèque illustrés

Mes modèles affiche les muscles sollicités de face et de dos. Dans Modifier, le résumé des muscles et des séries suit le brouillon. Une miniature de la première image locale disponible remplace la silhouette de l’exercice. Les GIF sont fixes dans la grille. Les médias originaux restent accessibles dans la fiche complète.

Dans Séances → Exercices, filtrer par silhouette, matériel ou texte et toucher une carte pour ouvrir la fiche. Vue complète donne accès à la bibliothèque historique. Dans l’éditeur, Ajouter un exercice utilise la même grille, chaque appui ajoute une occurrence au brouillon. Revenir au modèle pour enregistrer ou annuler.

## Parcours secondaires

Tester le calendrier à la semaine et au mois, un créneau, une fiche d’exercice, le profil et les six outils. Dans Progrès, ajouter une mesure puis corriger une séance fictive via Historique. Vérifier la confirmation de suppression et le choix de fin de séance sur appareil. La commande Vue complète conserve l’accès aux pages web, notamment aux médias, aux cartes GPS et aux formulaires avancés.
