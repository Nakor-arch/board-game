#!/usr/bin/env bash
# Vérifie l'environnement Android pour l'export de HexFight et règle Godot (réglages de l'éditeur).
# Ne touche à rien d'autre : l'installation de composants manquants et l'acceptation des licences restent à l'utilisateur.
set -euo pipefail

SDK="${ANDROID_SDK_ROOT:-/opt/homebrew/share/android-commandlinetools}"
JDK="${JAVA_HOME:-$(/usr/libexec/java_home 2>/dev/null || true)}"
SETTINGS="$HOME/Library/Application Support/Godot/editor_settings-4.7.tres"
KEYSTORE="$HOME/Library/Application Support/Godot/keystores/debug.keystore"
fail=0
need() { echo "  manquant : $1" >&2; fail=1; }

[ -n "$JDK" ] && [ -x "$JDK/bin/keytool" ] || need "JDK (brew install --cask temurin)"
[ -x "$SDK/platform-tools/adb" ] || need "platform-tools (sdkmanager \"platform-tools\")"
ls "$SDK"/platforms/android-* >/dev/null 2>&1 || need "plateforme Android (sdkmanager \"platforms;android-35\")"
ls "$SDK"/build-tools/* >/dev/null 2>&1 || need "build-tools (sdkmanager \"build-tools;35.0.1\")"
[ -f "$SETTINGS" ] || need "réglages de Godot (lancer l'éditeur une fois)"
if [ "$fail" -ne 0 ]; then
  echo "Environnement Android incomplet. Les licences s'acceptent avec : sdkmanager --licenses" >&2
  exit 1
fi

if [ ! -f "$KEYSTORE" ]; then
  mkdir -p "$(dirname "$KEYSTORE")"
  "$JDK/bin/keytool" -genkeypair -v -keystore "$KEYSTORE" -storepass android -alias androiddebugkey -keypass android \
    -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
  echo "Keystore de debug créé : $KEYSTORE (hors dépôt)"
fi

# Réglages de l'éditeur : sauvegarde unique, puis remplacement des valeurs.
# Si l'éditeur Godot est ouvert, il réécrira ses réglages en quittant : fermez-le avant d'exporter.
if pgrep -x Godot >/dev/null 2>&1; then
  echo "Attention : l'éditeur Godot est ouvert ; il écrasera ces réglages en quittant." >&2
fi
case "$JDK" in
  *17*|*21*) ;;
  *) echo "Attention : JDK $JDK (Godot 4 attend un JDK 17 ou 21)." >&2 ;;
esac
[ -f "$SETTINGS.avant-hexfight" ] || cp "$SETTINGS" "$SETTINGS.avant-hexfight"
python3 - "$SETTINGS" "$SDK" "$JDK" "$KEYSTORE" <<'PY'
import re, sys
path, sdk, jdk, ks = sys.argv[1:5]
s = open(path).read()
for key, val in [("android_sdk_path", sdk), ("java_sdk_path", jdk), ("debug_keystore", ks), ("debug_keystore_user", "androiddebugkey"), ("debug_keystore_pass", "android")]:
    line = f'export/android/{key} = "{val}"'
    pat = re.compile(rf'^export/android/{key} = .*$', re.M)
    if pat.search(s):
        s = pat.sub(lambda _m: line, s)   # lambda : un « \\ » dans un chemin ne doit pas être interprété
    elif "[resource]\n" in s:
        s = s.replace("[resource]\n", "[resource]\n" + line + "\n", 1)
    else:
        sys.exit("Réglages de Godot inattendus : section [resource] absente dans " + path)
open(path, "w").write(s)
PY
echo "Environnement Android prêt : SDK $SDK, JDK $JDK"
