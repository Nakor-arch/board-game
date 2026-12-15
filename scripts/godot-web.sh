#!/usr/bin/env bash
# Exporte HexFight (Godot) pour le web, en version allégée dans apps/web/public/hexfight/ (dossier ignoré par git).
# L'export se fait dans un dossier temporaire : un export qui marchait n'est remplacé que si le nouveau est complet.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v godot >/dev/null 2>&1; then
  echo "Godot est introuvable : brew install --cask godot" >&2
  exit 1
fi
# « 4.7.2.stable.official.abc » -> « 4.7.2.stable » ; « 4.8.stable.official.abc » -> « 4.8.stable »
VERSION="$(godot --version | sed -E 's/\.(official|custom_build|mono).*//')"
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates"   # emplacement macOS
if [ ! -d "$TEMPLATES/$VERSION" ]; then
  echo "Modèles d'export Godot ${VERSION} absents de « $TEMPLATES » (Godot > Éditeur > Gérer les modèles d'export)." >&2
  exit 1
fi

OUT="apps/web/public/hexfight"
TMP="$(mktemp -d)"
PROJ="$(mktemp -d)"
trap 'rm -rf "$TMP" "$PROJ"' EXIT

# Version web allégée : on exporte une copie du projet dont les textures lourdes sont réduites (les sources restent intactes ;
# le client lourd, scripts/godot-desktop.sh, exporte les ressources en pleine qualité).
rsync -a --exclude .godot --exclude build --exclude test --exclude tools apps/godot/ "$PROJ/"
python3 scripts/lighten-assets.py "$PROJ"

if ! log="$(godot --headless --path "$PROJ" --import 2>&1)"; then
  echo "$log" >&2
  echo "Import des ressources en échec." >&2
  exit 1
fi
status=0
log="$(godot --headless --path "$PROJ" --export-release "Web" "$TMP/index.html" 2>&1)" || status=$?
missing=0
for f in index.html index.js index.wasm index.pck; do
  [ -s "$TMP/$f" ] || missing=1
done
if [ "$status" -ne 0 ] || [ "$missing" -ne 0 ]; then
  echo "$log" >&2
  echo "Export Web en échec (code $status) ; l'export précédent est conservé." >&2
  exit 1
fi
echo "$log" | grep -E "ERROR|WARNING" || true

rm -rf "$OUT"
mkdir -p "$(dirname "$OUT")"
cp -R "$TMP" "$OUT"
echo "Export Web : $OUT"
for f in index.wasm index.pck index.js index.html; do
  raw=$(wc -c < "$OUT/$f")
  gz=$(gzip -c "$OUT/$f" | wc -c)
  awk -v f="$f" -v r="$raw" -v g="$gz" 'BEGIN { printf "  %-12s %8.2f Mo  (gzip %6.2f Mo)\n", f, r / 1048576, g / 1048576 }'
done
