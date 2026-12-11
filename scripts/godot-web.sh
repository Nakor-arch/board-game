#!/usr/bin/env bash
# Exporte HexFight (Godot) pour le web dans apps/web/public/hexfight/ (dossier ignoré par git).
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v godot >/dev/null 2>&1; then
  echo "Godot est introuvable : brew install --cask godot" >&2
  exit 1
fi
VERSION="$(godot --version | cut -d. -f1-3)"
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates"
if ! ls "$TEMPLATES" 2>/dev/null | grep -q "^${VERSION}\."; then
  echo "Modèles d'export Godot ${VERSION} absents (Godot > Éditeur > Gérer les modèles d'export)." >&2
  exit 1
fi

OUT="apps/web/public/hexfight"
rm -rf "$OUT"
mkdir -p "$OUT"
godot --headless --path apps/godot --import >/dev/null 2>&1 || true
godot --headless --path apps/godot --export-release "Web" "../web/public/hexfight/index.html" 2>&1 | grep -E "ERROR|SCRIPT|Erreur|erreur|WARNING" || true

for f in index.html index.js index.wasm index.pck; do
  if [ ! -s "$OUT/$f" ]; then
    echo "Export incomplet : $OUT/$f manquant." >&2
    exit 1
  fi
done
echo "Export Web : $OUT"
for f in index.wasm index.pck index.js index.html; do
  raw=$(wc -c < "$OUT/$f")
  gz=$(gzip -c "$OUT/$f" | wc -c)
  awk -v f="$f" -v r="$raw" -v g="$gz" 'BEGIN { printf "  %-12s %8.2f Mo  (gzip %6.2f Mo)\n", f, r / 1048576, g / 1048576 }' 
done
