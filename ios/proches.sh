#!/bin/bash
# Prépare la version « Proches » et l'ouvre dans Xcode (solo.sh : la même chose pour Braize Solo).
# Le Team ID et l'e-mail de contact sont demandés une seule fois et restent sur ce Mac (fichier .proches.env, jamais envoyé sur GitHub).
cd "$(dirname "$0")" || exit 1
[ -f .proches.env ] && . ./.proches.env
if [ -z "$CARNET_TEAM" ] || [ -z "$CARNET_CONTACT" ] || [ "$1" = "changer" ]; then
  printf "Ton Team ID Apple (10 caractères) : "; read -r CARNET_TEAM
  CARNET_TEAM=$(printf '%s' "$CARNET_TEAM" | tr -d '[:space:]' | tr 'a-z' 'A-Z')
  if ! printf '%s' "$CARNET_TEAM" | grep -qE '^[A-Z0-9]{10}$'; then echo "Ce n'est pas un Team ID : il fait 10 lettres et chiffres."; exit 1; fi
  printf "E-mail de contact affiché dans l'app : "; read -r CARNET_CONTACT
  CARNET_CONTACT=$(printf '%s' "$CARNET_CONTACT" | tr -d '[:space:]')
  if ! printf '%s' "$CARNET_CONTACT" | grep -qE '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+$'; then echo "Cet e-mail n'a pas l'air valable."; exit 1; fi
  printf 'CARNET_TEAM="%s"\nCARNET_CONTACT="%s"\n' "$CARNET_TEAM" "$CARNET_CONTACT" > .proches.env
fi
# L'app parle à cette adresse : sans elle, personne ne pourrait se connecter.
if [ "$(curl -s -m 20 -o /dev/null -w '%{http_code}' https://api.braize.fr/auth/status)" != 200 ]; then
  echo "https://api.braize.fr ne répond pas encore. Dans Cloudflare : Workers, carnet-sport-sync-proches, Settings, Domains & Routes, Add, Custom domain, api.braize.fr."
  echo "Rien n'a été préparé. Relance ensuite la même commande."; exit 1
fi
CARNET_BUILD=$(date +%y%m%d.%H%M) # chaque préparation a son propre numéro pour TestFlight
export CARNET_TEAM CARNET_CONTACT CARNET_BUILD
xcodegen generate --spec "${CARNET_SPEC:-proches.yml}" && open "${CARNET_PROJECT:-AntaresProches}.xcodeproj"
