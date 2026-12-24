#!/bin/bash
# Service local de l'assistant (Qwen3-1.7B), réservé au développement : il
# n'écoute que sur ce Mac et n'enregistre pas les questions.
# Usage : tool/ia/serveur.sh [dossier] [port]
set -euo pipefail
D="${1:-$HOME/Library/Caches/unitrack-ia}"
BIN=$(find "$D/llama" -name llama-server -type f | head -1)
[ -n "$BIN" ] || { echo "Lancez d'abord : tool/ia/telecharger.sh qwen"; exit 1; }
exec "$BIN" -m "$D/qwen/Qwen3-1.7B-Q8_0.gguf" --host 127.0.0.1 --port "${2:-8090}" \
  --ctx-size 6144 --parallel 1 --cache-ram 0 --n-gpu-layers 99 --jinja --log-disable
