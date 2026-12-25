# Carnet — app iPhone + Apple Watch

L'app iPhone affiche la même app que le site (nathfun.github.io/carnet-sport) et ajoute ce que le site ne peut pas faire :

- **Fin de repos** : notification locale, même sans réseau à la salle et même avec l'app fermée.
- **Rappels de séances prévues** (1 h avant) et **flamme en danger** (samedi 10 h) : ils arrivent même si tu n'ouvres pas l'app.
- **Live Activity** : chrono de repos sur l'écran verrouillé et dans la Dynamic Island, avec les boutons ✓ série, +15 s et Passer.
- **App Apple Watch** : exercice, série, chrono de repos, cardio, boutons ✓ série validée / +15 s / Passer, vibrations 10 s avant et à la fin du repos. Elle s'ouvre toute seule quand tu lances une séance sur l'iPhone. La séance est enregistrée dans l'app Forme (Musculation).

Le site web reste le même pour l'ordi. Quand tu modifies l'app web (push sur GitHub), l'app iPhone se met à jour toute seule : pas besoin de repasser par Xcode.

## Installation (une fois)

1. **Installer XcodeGen** (il crée le projet Xcode à partir de `project.yml`). Dans le Terminal du Mac :
   ```
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"   # si tu n'as pas Homebrew
   brew install xcodegen
   ```
2. **Récupérer le dépôt et générer le projet** :
   ```
   git clone https://github.com/nathfun/carnet-sport.git   # ou git pull si tu l'as déjà
   cd carnet-sport/ios
   xcodegen
   open CarnetSport.xcodeproj
   ```
3. **Ton compte Apple dans Xcode** : Xcode → Settings → Accounts → + → ton identifiant Apple (gratuit).
4. **Signature** : clique sur le projet en haut à gauche → pour chacune des 3 cibles (CarnetSport, CarnetWidget, CarnetWatch) → onglet *Signing & Capabilities* → *Team* = ton nom (Personal Team).
   Astuce : copie ton Team ID dans `DEVELOPMENT_TEAM` de `project.yml`, comme ça tu n'auras plus à le refaire après un `xcodegen`.
5. **Mode développeur** :
   - iPhone : Réglages → Confidentialité et sécurité → Mode développeur → activer (l'iPhone redémarre).
   - Montre : Réglages → Confidentialité et sécurité → Mode développeur (après avoir branché l'iPhone une fois).
6. Branche l'iPhone au Mac, choisis le schéma **CarnetSport** et ton iPhone en haut, puis **▶︎**.
   La première fois : Réglages de l'iPhone → Général → VPN et gestion de l'appareil → ton identifiant → *Faire confiance*.
7. **Montre** : choisis le schéma **CarnetWatch** et ta montre, puis ▶︎ (la montre doit être déverrouillée, sur son chargeur à côté de l'iPhone, c'est long la première fois).
8. Ouvre l'app sur l'iPhone, **connecte-toi à ton compte** (l'app a son propre stockage : tes données reviennent par la synchro), accepte les notifications et les Live Activities.

## Tous les 7 jours

Avec un compte Apple gratuit, l'app expire au bout de 7 jours (elle ne s'ouvre plus, tes données ne sont pas perdues). Il suffit de rebrancher l'iPhone et de refaire ▶︎ (et pareil pour la montre).
Avec le compte développeur payant (99 €/an), elle tient 1 an.

## Si Xcode affiche des erreurs

- « Bundle identifier is not available » : remplace `com.nathfun` par autre chose (par ex. `com.nathanbouvier`) partout dans `project.yml`, puis `xcodegen` à nouveau.
- Erreur de compilation : ouvre Claude Code dans le dossier `carnet-sport/ios` sur le Mac et colle-lui l'erreur, il corrigera directement.

## Comment ça marche

- `CarnetSport/` : l'app iPhone (vue web + pont natif `NativeBridge`, notifications `Notifier`, Live Activity `LiveSession`, lien montre `PhoneWatchLink`).
- `CarnetWidget/` : l'affichage de la Live Activity (écran verrouillé, Dynamic Island).
- `CarnetWatch/` : l'app montre (SwiftUI).
- `Shared/` : l'état de séance échangé entre l'app web, l'iPhone et la montre.
- `Shared/ExoDemo.swift` et `Shared/Demos/demos.bin` : les démonstrations dessinées des exercices, les mêmes sur l'iPhone et la montre. Les dessins sont dans `tools/demos/` ; après une modification, lance `python3 tools/demos/demos.py`.
- Côté site, `native.js` envoie l'état de la séance à l'iPhone et reçoit les boutons de la montre. Sur l'ordi ou dans Safari, il ne fait rien.
