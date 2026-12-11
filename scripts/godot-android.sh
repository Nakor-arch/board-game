#!/usr/bin/env bash
# Exporte HexFight (Godot) en APK de debug : apps/godot/build/hexfight-debug.apk (dossier ignoré par git).
# Avec « run » : installe et lance sur l'appareil ou l'émulateur connecté.
set -euo pipefail
cd "$(dirname "$0")/.."

command -v godot >/dev/null 2>&1 || { echo "Godot est introuvable : brew install --cask godot" >&2; exit 1; }
bash scripts/android-env.sh >/dev/null
SDK="${ANDROID_SDK_ROOT:-/opt/homebrew/share/android-commandlinetools}"
ADB="$SDK/platform-tools/adb"

OUT="apps/godot/build"
APK="$OUT/hexfight-debug.apk"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if ! log="$(godot --headless --path apps/godot --import 2>&1)"; then echo "$log" >&2; echo "Import des ressources en échec." >&2; exit 1; fi
status=0
log="$(godot --headless --path apps/godot --export-debug "Android" "$TMP/hexfight-debug.apk" 2>&1)" || status=$?
if [ "$status" -ne 0 ] || [ ! -s "$TMP/hexfight-debug.apk" ]; then
  echo "$log" >&2
  echo "Export Android en échec (code $status) ; l'APK précédent est conservé." >&2
  exit 1
fi
echo "$log" | grep -E "ERROR|WARNING" || true
mkdir -p "$OUT"
cp "$TMP/hexfight-debug.apk" "$APK"
awk -v r="$(wc -c < "$APK")" 'BEGIN { printf "APK : %s (%.1f Mo)\n", "'"$APK"'", r / 1048576 }'

if [ "${1:-}" = "run" ]; then
  "$ADB" start-server >/dev/null 2>&1 || true
  # plusieurs appareils : choisir avec ANDROID_SERIAL=<numéro de série de « adb devices »>
  count="$("$ADB" devices | awk 'NR>1 && $2=="device"' | wc -l | tr -d ' ')"
  if [ -z "${ANDROID_SERIAL:-}" ] && [ "$count" -gt 1 ]; then
    echo "Plusieurs appareils connectés : choisissez avec ANDROID_SERIAL=<série> (adb devices)." >&2
    exit 1
  fi
  for _ in $(seq 1 30); do   # le périphérique apparaît « offline » un instant après le démarrage du démon adb
    [ "$("$ADB" get-state 2>/dev/null || true)" = "device" ] && break
    sleep 1
  done
  [ "$("$ADB" get-state 2>/dev/null || true)" = "device" ] || { echo "Aucun appareil ou émulateur Android prêt (adb devices)." >&2; exit 1; }
  "$ADB" install -r "$APK"
  "$ADB" shell am start -n com.hexfight.game/com.godot.game.GodotAppLauncher >/dev/null
  echo "Lancé sur l'appareil."
fi
