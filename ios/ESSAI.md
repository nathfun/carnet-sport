> Pour la nouvelle version, voir [le guide de prise en main](PARCOURS.md).

# Carnet Test · séance Apple Watch

Cette version utilise un identifiant distinct sur chaque appareil et embarque l’interface web modifiée. Les programmes de départ sont ceux du dépôt. L’historique de la V1 reste séparé. Pour l’essai, reste en mode local, sans connecter de compte. Les entraînements de test ne sont pas sauvegardés dans Forme.

## Installation depuis le Mac

1. Ouvre **CarnetTest.xcodeproj**. Pour le régénérer depuis le dossier ios, utilise `xcodegen generate --spec preview.yml`.
2. Dans **Signing & Capabilities**, sélectionne ton équipe Apple pour CarnetSport, CarnetWidget et CarnetWatch. Garde les identifiants com.nathfun.carnettest et leurs suffixes.
3. Lance le schéma CarnetSport sur ton iPhone, puis CarnetWatch sur ta montre jumelée. Autorise le cardio si tu veux le mesurer.
4. Ouvre Carnet Test sur les deux appareils. Attends que la liste des programmes apparaisse sur la montre avant de t’éloigner du téléphone.

## Essai à deux appareils

- Lance une séance sur l’iPhone. Vérifie que le même exercice apparaît au poignet.
- Sur la montre, saisis 40 kg et 8 répétitions puis valide. Vérifie la série sur le téléphone. Ajoute 15 secondes sur un appareil et passe le repos sur l’autre.
- Valide la deuxième série sur l’iPhone. Vérifie le numéro de série suivant sur la montre.
- Termine et vérifie le journal. Le cardio apparaît si la montre a fourni des mesures. Les relevés incluent le repos pendant lequel l’exercice reste affiché.

## Essai sans téléphone

- Une fois les programmes reçus, éloigne-toi de l’iPhone et lance un programme au poignet.
- Valide des séries, change d’exercice, puis touche **Terminer** et **Enregistrer**.
- Au retour, ouvre les deux apps et laisse-les actives jusqu’à la disparition du message d’attente. Vérifie qu’une seule séance a été ajoutée au journal, avec les charges et l’heure de fin d’origine.

## Limites de cette première version

La montre utilise les programmes préchargés. Les modifications complexes, dont les paliers dégressifs, restent sur iPhone. Pour une séance commune, démarre sur un seul appareil. En cas de coupure, poursuis sur un seul appareil jusqu’à la reconnexion. Si une autre séance est déjà ouverte sur l’iPhone, termine-la avant l’import. Des changements concurrents de la même série ou une fin sur iPhone avant réception des séries hors ligne peuvent faire perdre ces changements. La file d’attente se vide par lots de 40 événements. Pour une longue séance, garde les applications ouvertes pendant le rattrapage.

Le projet CarnetSport standard charge toujours le site distant. Il suppose la mise en ligne coordonnée des fichiers web modifiés et des nouvelles applications. Utilise uniquement CarnetTest pour cet essai.
