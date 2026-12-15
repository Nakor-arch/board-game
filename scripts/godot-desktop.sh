#!/usr/bin/env bash
# Exporte le client lourd de HexFight (Godot, ressources en pleine qualité) dans apps/godot/build/desktop/ (dossier ignoré par git).
# Usage : bash scripts/godot-desktop.sh [mac|windows|all]   (par défaut : all)
set -euo pipefail
cd "$(dirname "$0")/.."

TARGET="${1:-all}"
if ! command -v godot >/dev/null 2>&1; then
  echo "Godot est introuvable : brew install --cask godot" >&2
  exit 1
fi
VERSION="$(godot --version | sed -E 's/\.(official|custom_build|mono).*//')"
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/$VERSION"
if [ ! -f "$TEMPLATES/macos.zip" ] || [ ! -f "$TEMPLATES/windows_release_x86_64.exe" ]; then
  echo "Modèles d'export macOS / Windows de Godot ${VERSION} absents de « $TEMPLATES » (Godot > Éditeur > Gérer les modèles d'export)." >&2
  exit 1
fi
mkdir -p apps/godot/build/desktop
if ! log="$(godot --headless --path apps/godot --import 2>&1)"; then
  echo "$log" >&2
  echo "Import des ressources en échec." >&2
  exit 1
fi

export_one() {   # nom du preset, fichier produit
  local out="apps/godot/build/desktop/$2"
  mkdir -p "$(dirname "$out")"
  rm -f "$out"
  local status=0
  log="$(godot --headless --path apps/godot --export-release "$1" "$(cd apps/godot && pwd)/build/desktop/$2" 2>&1)" || status=$?
  if [ "$status" -ne 0 ] || [ ! -s "$out" ]; then
    echo "$log" >&2
    echo "Export « $1 » en échec (code $status)." >&2
    exit 1
  fi
  echo "$log" | grep -E "ERROR" || true
  awk -v f="$out" -v r="$(wc -c < "$out")" 'BEGIN { printf "  %s  %.1f Mo\n", f, r / 1048576 }'
}

case "$TARGET" in
  mac | all) export_one "macOS" "HexFight-macOS.zip" ;;
esac
case "$TARGET" in
  windows | all) export_one "Windows" "HexFight-windows/HexFight.exe" ;;
esac
