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
[[ "${HEXFIGHT_IOS_TEAM_ID:-}" =~ ^[A-Z0-9]{10}$ ]] || need "HEXFIGHT_IOS_TEAM_ID valide (identifiant d'équipe Apple : 10 caractères, majuscules et chiffres)"
if [ "$fail" -ne 0 ]; then
  echo "Export iOS impossible tant que ces prérequis manquent." >&2
  exit 1
fi

PRESETS="apps/godot/export_presets.cfg"
if [ -e "$PRESETS.sauvegarde" ]; then
  echo "$PRESETS.sauvegarde existe : un export précédent a été interrompu. Vérifiez que $PRESETS ne contient pas d'identifiant d'équipe, puis supprimez la sauvegarde." >&2
  exit 1
fi
cp "$PRESETS" "$PRESETS.sauvegarde"
trap 'mv -f "$PRESETS.sauvegarde" "$PRESETS"' EXIT
sed -i '' "s|^application/app_store_team_id=.*|application/app_store_team_id=\"$HEXFIGHT_IOS_TEAM_ID\"|" "$PRESETS"

OUT="apps/godot/build/ios"
rm -rf "$OUT"
mkdir -p "$OUT"
if ! log="$(godot --headless --path apps/godot --import 2>&1)"; then echo "$log" >&2; echo "Import des ressources en échec." >&2; exit 1; fi
godot --headless --path apps/godot --export-release "iOS" "build/ios/HexFight.ipa"
[ -d "$OUT/HexFight.xcodeproj" ] || { echo "Export iOS en échec : projet Xcode absent." >&2; exit 1; }
echo "Projet Xcode : $OUT/HexFight.xcodeproj — l'ouvrir dans Xcode, choisir l'appareil, puis Run."
