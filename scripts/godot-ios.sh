#!/usr/bin/env bash
# Exporte HexFight (Godot) en projet Xcode : apps/godot/build/ios/ (dossier ignoré par git).
# Prérequis (non installables par ce script) : Xcode, modèles d'export iOS de Godot 4.7.2, identifiant d'équipe Apple.
#   HEXFIGHT_IOS_TEAM_ID=ABCDE12345 npm run godot:ios
# L'identifiant d'équipe n'est jamais versionné : il est écrit dans export_presets.cfg le temps de l'export, puis retiré.
set -euo pipefail
cd "$(dirname "$0")/.."

fail=0
need() { echo "  manquant : $1" >&2; fail=1; }
command -v godot >/dev/null 2>&1 || need "Godot (brew install --cask godot)"
xcodebuild -version >/dev/null 2>&1 || need "Xcode (App Store), puis : sudo xcode-select -s /Applications/Xcode.app"
VERSION="$(godot --version 2>/dev/null | sed -E 's/\.(official|custom_build|mono).*//')"
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/$VERSION"
[ -e "$TEMPLATES/ios.zip" ] || need "modèles d'export iOS de Godot $VERSION (Godot > Éditeur > Gérer les modèles d'export)"
[ -n "${HEXFIGHT_IOS_TEAM_ID:-}" ] || need "HEXFIGHT_IOS_TEAM_ID (identifiant d'équipe Apple, 10 caractères)"
if [ "$fail" -ne 0 ]; then
  echo "Export iOS impossible tant que ces prérequis manquent." >&2
  exit 1
fi

PRESETS="apps/godot/export_presets.cfg"
cp "$PRESETS" "$PRESETS.sauvegarde"
trap 'mv -f "$PRESETS.sauvegarde" "$PRESETS"' EXIT
sed -i '' "s|^application/app_store_team_id=.*|application/app_store_team_id=\"$HEXFIGHT_IOS_TEAM_ID\"|" "$PRESETS"

OUT="apps/godot/build/ios"
rm -rf "$OUT"
mkdir -p "$OUT"
godot --headless --path apps/godot --import >/dev/null 2>&1 || true
godot --headless --path apps/godot --export-release "iOS" "build/ios/HexFight.ipa"
[ -d "$OUT/HexFight.xcodeproj" ] || { echo "Export iOS en échec : projet Xcode absent." >&2; exit 1; }
echo "Projet Xcode : $OUT/HexFight.xcodeproj — l'ouvrir dans Xcode, choisir l'appareil, puis Run."
