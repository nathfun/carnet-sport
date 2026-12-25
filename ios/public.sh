#!/bin/bash
# Prépare la version publique (Premium payant) et l'ouvre dans Xcode, avec le Team ID déjà enregistré par proches.sh.
cd "$(dirname "$0")" || exit 1
CARNET_SPEC=public.yml CARNET_PROJECT=BraizePublic ./proches.sh "$@"
