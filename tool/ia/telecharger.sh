#!/bin/bash
# Télécharge et vérifie les modèles, hors du dépôt. Aucun compte requis.
# Usage : tool/ia/telecharger.sh [e5|qwen|tout] [dossier]
set -euo pipefail
QUOI="${1:-tout}"; D="${2:-$HOME/Library/Caches/unitrack-ia}"
prendre() { # dossier, adresse, empreinte
  local f="$D/$1/$(basename "$2")"
  mkdir -p "$D/$1"
  if [ -f "$f" ] && echo "$3  $f" | shasum -a 256 -c - >/dev/null 2>&1; then echo "Déjà là : $f"; return; fi
  curl -fL --retry 3 -A model-download -o "$f.part" "$2"
  echo "$3  $f.part" | shasum -a 256 -c - || { rm -f "$f.part"; exit 1; }
  mv "$f.part" "$f"
}
HF=https://huggingface.co
if [ "$QUOI" != qwen ]; then # MIT
  E=$HF/intfloat/multilingual-e5-small/resolve/614241f622f53c4eeff9890bdc4f31cfecc418b3
  prendre e5 $E/onnx/model_qint8_avx512_vnni.onnx dd476dd0c2514e9b9be83aeb3853fac0763e0bdf4a71645407587d77c48a2d88
  prendre e5 $E/sentencepiece.bpe.model cfc8146abe2a0488e9e2a0c56de7952f7c11ab059eca145a0a727afce0db2865
fi
if [ "$QUOI" != e5 ]; then # Apache-2.0 (modèle), MIT (llama.cpp)
  prendre qwen $HF/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf 061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a
  prendre llama https://github.com/ggml-org/llama.cpp/releases/download/b13681/llama-b13681-bin-macos-arm64.tar.gz 7394369cf68fb72757fe7308c6a0546b1f764e6f152010f68e0888e8ee02f1fd
  tar -xzf "$D/llama/llama-b13681-bin-macos-arm64.tar.gz" -C "$D/llama"
fi
echo "Modèles prêts dans $D"
