#!/bin/bash
# Compare recherche par mots et recherche hybride. Usage : tool/ia/evaluer.sh [dossier des modèles]
# JEU=rejet mesure le rejet des questions sans réponse, sur un jeu distinct.
set -euo pipefail
cd "$(dirname "$0")/../.."
M="${1:-$HOME/Library/Caches/unitrack-ia}/e5"
JEU="${JEU:-ia}"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
dart run tool/ia/evaluer_recherche.dart --jeu "$JEU" --jetons "$T/j.json" --modele "$M/sentencepiece.bpe.model"
uv run --quiet --with onnxruntime==1.23.2,numpy python3 tool/ia/vecteurs.py "$M" "$T/j.json" "$T/v.json"
dart run tool/ia/evaluer_recherche.dart --jeu "$JEU" --vecteurs "$T/v.json" "${@:2}"
