# Carnet Test · reprise du développement

La branche `v2/watch` contient la V2. La V1 du site est restée sur `main` au moment de ce bilan. Le changement de branche ne restaure ni les données du compte ni les séances déjà synchronisées. Pour retrouver un état antérieur du code, créer une branche depuis le commit voulu dans l’historique GitHub.

## Compiler sur Mac

Depuis la racine du dépôt, avec Xcode et XcodeGen installés, générer le projet si nécessaire.

```sh
cd ios
xcodegen generate --spec preview.yml
open CarnetTest.xcodeproj
```

Le projet généré est ignoré par Git. Vérifier la signature des quatre cibles dans Xcode après génération. Lancer CarnetSport sur iPhone puis CarnetWatch sur la Watch jumelée. Voir [le parcours de test](ios/PARCOURS.md). La version embarquée demande une nouvelle compilation après modification des ressources web.

## État de la V2

- Le style B associe fond sombre, cartes discrètes et action principale orange. Garder les palettes alternatives et tous les contrôles du mode salle.
- Dashboard.swift affiche l’accueil, les trois prochains créneaux de musculation après aujourd’hui sur les deux semaines chargées, et la barre commune des cinq onglets. Chaque créneau ouvre son détail dans le calendrier. Les fenêtres web, le mode salle et les pages secondaires gèrent leur propre navigation.
- native.js transmet l’état des onglets et les commandes. La liste des modèles, leur éditeur et le journal ont une interface SwiftUI. Les écrans illustrés, les analyses détaillées et les médias restent dans WebKit. Le tableau SwiftUI et le mode simplifié sont facultatifs.
- Le serveur de comptes est partagé avec le site. CarnetTest démarre en local. La connexion passe par CarnetAPI dans NativeBridge.swift. Utiliser des données fictives pour les essais.
- Avant de modifier le mode par défaut, intégrer les médias au tableau natif et tester la parité sur appareil. Vérifier les paliers, supersets, médias, historique, corrections et choix de fin. Tester la montre seule puis la reconnexion, ainsi que l’import Santé et la connexion réelle sur appareil.

Le [bilan initial](FEUILLE-DE-ROUTE.md) décrit les huit chantiers. Depuis ce bilan, la DA B a été choisie et la navigation, les écrans secondaires et la Watch ont évolué.
