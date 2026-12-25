#!/bin/bash
# Prépare « Braize Solo » et l'ouvre dans Xcode, avec le Team ID déjà enregistré par proches.sh.
cd "$(dirname "$0")" || exit 1
CARNET_SPEC=solo.yml CARNET_PROJECT=BraizeSolo ./proches.sh "$@"
