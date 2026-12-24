#!/bin/bash
# Sert le modèle e5 et des vecteurs de référence sur ce Mac, pour le test
# integration_test/modele_e5_test.dart. Usage : tool/ia/servir_e5.sh [dossier] [port]
set -euo pipefail
cd "$(dirname "$0")/../.."
M="${1:-$HOME/Library/Caches/unitrack-ia}/e5"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/site/onnx"
ln "$M/model_qint8_avx512_vnni.onnx" "$T/site/onnx/" 2>/dev/null || cp "$M/model_qint8_avx512_vnni.onnx" "$T/site/onnx/"
cp "$M/sentencepiece.bpe.model" "$T/site/"
dart run tool/ia/evaluer_recherche.dart --jetons "$T/j.json" --modele "$M/sentencepiece.bpe.model" --textes "$T/t.json"
uv run --quiet --with onnxruntime==1.23.2,numpy python3 tool/ia/vecteurs.py "$M" "$T/j.json" "$T/v.json"
python3 - "$T" <<'PY'
import json, sys
t = sys.argv[1]
textes, v = json.load(open(f'{t}/t.json')), json.load(open(f'{t}/v.json'))
json.dump([{'texte': x, 'question': k == 'questions', 'vecteur': y}
           for k in v for x, y in zip(textes[k], v[k])], open(f'{t}/site/reference.json', 'w'))
PY
echo "Prêt sur http://127.0.0.1:${2:-8099}/ (Ctrl+C pour arrêter)"
python3 -m http.server "${2:-8099}" --bind 127.0.0.1 --directory "$T/site"
