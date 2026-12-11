# HexFight sous Godot — étape 5 : mobile — plan d'implémentation

> **Pour les agents :** SOUS-COMPÉTENCE REQUISE : superpowers:executing-plans (exécution directe, choisie par le propriétaire pour les étapes 1 à 4). Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** HexFight jouable sur téléphone et tablette en **paysage** : un APK Android installable (émulateur et appareil), une interface utilisable au doigt (cibles assez grandes, zones sûres, écrans allongés), un cycle de vie correct (arrière-plan, retour, chrono), puis le préréglage et le script iOS prêts à lancer dès que les prérequis Apple existent.

**Architecture :** le même projet Godot (`apps/godot`) sert le web et le mobile. Un petit module `ui/platform.gd` (sans état global caché) dit si l'on est sur un écran tactile et fournit la zone sûre ; l'interface lit ce module pour agrandir les cibles et ajouter des marges. Les calculs de disposition restent testables sans nœud ni écran réel (on simule des tailles de fenêtre). Export Android par les modèles précompilés présents (`android_debug.apk`, `android_release.apk`), **sans** construction Gradle personnalisée.

**Pile :** Godot 4.7.2 (rendu `gl_compatibility`), JDK 21 (Temurin, déjà installé), `android-commandlinetools` (brew, déjà installé : manque `platform-tools`, une plateforme Android et l'image d'émulateur), `adb`, émulateur Android (arm64 sur Apple Silicon), Xcode pour iOS (**absent** : seul `CommandLineTools` est installé).

**Spec :** `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md` (§ Entrées, § Mobile, risques iOS/Android). Plans précédents : `2026-12-11-godot-{moteur,interface,visuel,web}.md`.

## État de départ constaté (2026-12-11)

- Présents : JDK 21, `sdkmanager` (`/opt/homebrew/share/android-commandlinetools` avec `cmdline-tools`, `build-tools`, `emulator`), modèles d'export 4.7.2 : **Android et Web seulement** (pas de `ios.zip`).
- Absents : `adb`, `platform-tools`, plateforme Android (`platforms;android-*`), image système, AVD, keystore de debug, réglages Godot (`export/android/*` dans `editor_settings`), Xcode.app, compte développeur Apple.
- Déjà en place côté jeu : un appui = un clic (émulation souris depuis le tactile), appui long = infobulle (`press_begin(touch)` détecte `DEVICE_ID_EMULATION`), orientation paysage (`window/handheld/orientation=0`), mise à l'échelle `canvas_items` / `keep`, interface 1280×720 testée jusqu'à 4 joueurs (hauteur minimale ≤ 720 px).

## Contraintes globales

- **Paysage uniquement.** Jusqu'à 4 joueurs. Aucune nouvelle règle, aucune modification du moteur GDScript ni des références TypeScript (`godot:golden` ne doit rien changer).
- Le **web ne régresse pas** : sur ordinateur, rien ne change visuellement (le mode tactile n'est actif que sur appareil tactile ; test de non-régression : captures 1280×720 identiques avant/après, hors cas tactile). `npm run godot:test`, `npx vitest run`, `npm run build` restent verts.
- Cibles tactiles : **au moins 7 mm** à l'écran sur un téléphone de 6" (soit ≈ 70 unités de la vue 1280×720 sur un écran de 13 cm de large) ; en dessous, la cible est agrandie (zone de clic élargie sans changer le dessin quand c'est possible).
- Zone sûre : aucun texte ni bouton sous une encoche ou une barre de gestes ; fond et table peuvent déborder.
- Aucun secret dans le dépôt : le keystore de **debug** est généré localement (hors dépôt) ; un keystore de release et ses mots de passe ne sont jamais versionnés. `export_presets.cfg` ne contient ni mot de passe ni chemin de keystore (réglés dans les réglages de l'éditeur ou par variables d'environnement `GODOT_ANDROID_KEYSTORE_*`).
- Publication sur les stores : hors périmètre (spec). On produit des APK de debug installables et un APK de release signé en local.
- Commits : `<gitmoji> <message>` + `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Revue ciblée (ce que les tests ou essais exercent explicitement)

1. **Formats d'écran** : 16:9 (1280×720), 18:9, 19.5:9 et 20:9 (jusqu'à ≈ 2:1), 4:3 (tablette) : pas de contenu coupé, pas de bandes inutiles trop larges, hauteur minimale respectée à 4 joueurs, mains de 10 cartes lisibles.
2. **Zones sûres** : encoche à gauche (rotation à 90°) ou à droite (270°) ; barre de gestes en bas : aucun bouton masqué.
3. **Cibles tactiles** : serviteurs (64×70), médaillons, cartes de la main, boutons de dock et d'étape : taille physique mesurée à partir de la densité de l'écran, chevauchement des cartes de la main n'empêche pas de viser la bonne carte.
4. **Gestes** : appui court = action, appui long = infobulle sans déclencher l'action au relâchement, glisser sur la main n'active aucune carte par erreur, deux doigts ne produisent pas de double action, pas de survol « collé » après un appui.
5. **Cycle de vie** : application en arrière-plan pendant mon tour (le chrono de 15 s ne doit pas expirer pendant l'absence), retour à l'application, appel entrant / verrouillage de l'écran, **bouton Retour d'Android** (confirmer avant de quitter une partie, jamais de sortie directe sans confirmation), rotation (paysage seulement : pas de portrait), écran qui reste allumé en partie.
6. **Performance** : 4 joueurs avec ambiances ≥ 30 images/s sur un appareil milieu de gamme (mesure sur appareil réel ; l'émulateur ne sert qu'à la fonction, jamais à juger la fluidité), pas de saccade au chargement des textures, mémoire stable après 5 parties enchaînées.
7. **Poids et démarrage** : taille de l'APK mesurée et notée (cible : < 60 Mo), temps jusqu'à l'écran d'accueil noté.
8. **Clavier virtuel** : la saisie du nom ne masque pas son champ ; le champ garde le focus à la rotation.

## Structure des fichiers

- `apps/godot/ui/platform.gd` (nouveau) : `is_touch() -> bool`, `safe_margins() -> Dictionary {left, top, right, bottom}` (en unités de la vue), `min_target() -> float`, avec une surcharge pour les tests (`Platform.forced_touch`, `Platform.forced_safe`).
- `apps/godot/ui/{app,game_screen,setup_screen,draft_screen}.gd` (modifiés) : marges de zone sûre, mode tactile.
- `apps/godot/ui/{minion_view,card_view,hero_view}.gd` (modifiés si nécessaire) : zone de clic élargie.
- `apps/godot/ui/lifecycle.gd` (nouveau) : arrière-plan, retour, écran allumé.
- `apps/godot/test/suites/mobile_suite.gd` (nouveau) : formats d'écran, zones sûres, cibles, cycle de vie.
- `apps/godot/export_presets.cfg` (préréglages « Android », puis « iOS »), `scripts/godot-android.sh`, `scripts/godot-ios.sh`, `scripts/android-env.sh` (installation et vérification du SDK), `package.json` (`godot:android`, `godot:android:run`, `godot:ios`), `apps/godot/README.md`.
- `apps/godot/tools/shots.gd` : option de taille de fenêtre pour les captures de formats d'écran.

---

### Tâche 1 : chaîne Android (SDK, réglages, APK de debug sur émulateur)

**Fichiers :** créer `scripts/android-env.sh`, `scripts/godot-android.sh` ; modifier `apps/godot/export_presets.cfg`, `package.json`, `apps/godot/README.md`.

**Interfaces :**
- Produit : `npm run godot:android` → `apps/godot/build/hexfight-debug.apk` (dossier `build/` ignoré par git) ; `npm run godot:android:run` installe et lance sur l'appareil ou l'émulateur connecté (`adb install -r`, `adb shell monkey` ou `am start`). `scripts/android-env.sh` : vérifie ou installe (`sdkmanager`) `platform-tools`, la plateforme et les `build-tools` **exactement** demandés par Godot 4.7.2, l'image système arm64 de l'émulateur et un AVD « hexfight » (écran 2400×1080, paysage) ; écrit dans les réglages de l'éditeur (`~/Library/Application Support/Godot/editor_settings-4.7.tres`) `export/android/java_sdk_path`, `android_sdk_path`, `debug_keystore*` ; génère le keystore de debug (`keytool`, **hors dépôt**, dans `~/.android/`). Code de sortie non nul avec un message d'aide si un prérequis manque.

- [ ] **Étape 1 : versions exactes.** Lire dans la documentation de Godot 4.7 (et par un premier export raté) quelles versions de plateforme, `build-tools` et NDK sont exigées ; les noter dans le ledger. Ne pas deviner.
- [ ] **Étape 2 : `scripts/android-env.sh`** (idempotent : relancé, il ne refait rien). Accepter les licences (`sdkmanager --licenses`) **uniquement** si l'utilisateur lance le script lui-même (c'est un accord de licence : demander avant, ne pas passer `yes` à sa place).
- [ ] **Étape 3 : préréglage « Android »** : `gradle_build/use_gradle_build=false`, architecture `arm64-v8a` seule (taille), orientation paysage, `package/unique_name="com.hexfight.game"` (valeur provisoire, à confirmer par le propriétaire avant toute publication), `package/name="HexFight"`, `exclude_filter` identique au préréglage Web, `permissions` : aucune (le jeu est hors ligne), `screen/immersive_mode=true`.
- [ ] **Étape 4 : `scripts/godot-android.sh`** sur le modèle de `godot-web.sh` (export dans un dossier temporaire, contrôle du fichier, tailles, l'ancien APK est conservé en cas d'échec).
- [ ] **Étape 5 : essai réel** : démarrer l'AVD, `npm run godot:android:run`, capturer l'écran (`adb exec-out screencap -p`), examiner : écran d'accueil visible, appui sur « Lancer la partie » (`adb shell input tap`), draft, table. Relever dans le ledger : taille de l'APK, temps de démarrage, erreurs de `adb logcat -s godot`.
- [ ] **Étape 6 : commit** `🔧 Godot : export Android (SDK, préréglage, scripts)`.

---

### Tâche 2 : formats d'écran et zones sûres

**Fichiers :** créer `apps/godot/ui/platform.gd`, `apps/godot/test/suites/mobile_suite.gd` ; modifier `app.gd`, `game_screen.gd`, `setup_screen.gd`, `draft_screen.gd`, `project.godot`, `tools/shots.gd`.

**Interfaces :**
- Produit : `Platform.safe_margins() -> Dictionary` : valeurs en unités de la vue, issues de `DisplayServer.get_display_safe_area()` converti dans le repère de la fenêtre ; `{0,0,0,0}` sur ordinateur et dans le web. `Platform.forced_safe: Variant = null` : surcharge pour les tests.
- Consomme : les écrans lisent `Platform.safe_margins()` à la mise en place et à chaque `size_changed`.

- [ ] **Étape 1 : écrire les tests** (`mobile_suite`, fenêtre simulée par `get_window().size` ou `Window.content_scale_size` selon ce qui est testable en headless ; sinon test direct sur des `Control` de taille donnée) : pour 1280×720, 1440×720 (2:1), 1600×720 (20:9), 1024×768 (4:3), à 2, 3 et 4 joueurs : `content.get_combined_minimum_size()` tient dans la hauteur, rien ne sort du rectangle de la zone sûre (boutons, médaillons, main), la table ronde reste un cercle entier. Avec `forced_safe = {left: 100, ...}` : les boutons et médaillons restent dans la zone sûre. Lancer — attendu : échec.
- [ ] **Étape 2 : trancher le mode d'étirement.** Essayer `window/stretch/aspect="expand"` (les écrans allongés gagnent de la largeur, la hauteur 720 reste la référence) contre `keep` (bandes noires). Critère : à 20:9 la table et la main profitent de la largeur sans déformation ; sinon garder `keep`. Noter le choix en `Ruling`.
- [ ] **Étape 3 : implémenter** `platform.gd` et les marges (conteneurs `MarginContainer` existants : ajouter les marges de zone sûre à celles de base, le décor — salle et table — continue d'occuper tout l'écran).
- [ ] **Étape 4 : captures** à 1280×720, 1600×720, 1024×768 et 2400×1080 pour 2, 3 et 4 joueurs et pour chaque écran ; examiner une à une ; vérifier que les captures 1280×720 sont **identiques** à celles d'avant (comparaison de pixels) tant que `forced_safe` est nul.
- [ ] **Étape 5 : suite complète** puis commit `✨ Godot : écrans allongés et zones sûres`.

---

### Tâche 3 : interface au doigt

**Fichiers :** modifier `ui/platform.gd`, `minion_view.gd`, `card_view.gd`, `hero_view.gd`, `medallion.gd`, `game_screen.gd`, `seat_view.gd`, `tooltip.gd` ; compléter `mobile_suite.gd`.

**Interfaces :**
- Produit : `Platform.is_touch() -> bool` (vrai si `DisplayServer.is_touchscreen_available()` ou `forced_touch`), `Platform.min_target() -> float` (en unités de la vue : 70 × 1280 / largeur physique estimée de l'écran, calculée avec `DisplayServer.screen_get_dpi()` ; valeur par défaut 70 si le DPI est inconnu).
- Contrat : en mode tactile, toute zone interactive a une zone de clic d'au moins `min_target()` dans chaque dimension, **sans** modifier la disposition visible quand elle est déjà assez grande (zone de clic élargie par une marge transparente ou `Control` de capture), et sans que deux zones élargies voisines se recouvrent de façon ambiguë (la plus proche du doigt gagne).

- [ ] **Étape 1 : écrire les tests** : avec `forced_touch = true` et un DPI simulé, chaque serviteur, carte de main, médaillon, bouton de dock, bouton d'étape a une zone de clic ≥ `min_target()` ; les zones de deux serviteurs voisins ne se chevauchent pas de plus de la moitié ; un appui entre deux cartes de la main chevauchées choisit la carte dont la partie visible est la plus proche. Avec `forced_touch = false` : tailles et captures inchangées. Appui long : l'infobulle s'affiche et le relâchement ne déclenche pas l'action (tests existants étendus à un appui simulé par `InputEventScreenTouch`).
- [ ] **Étape 2 : implémenter** (agrandir les zones de clic ; en dernier recours, agrandir réellement les serviteurs en tactile si la place le permet : à 4 joueurs la hauteur minimale reste ≤ 720).
- [ ] **Étape 3 : gestes** : tester par événements `InputEventScreenTouch` / `InputEventScreenDrag` synthétiques : glisser sur la main n'active rien ; deux appuis simultanés = une seule action ; pas de survol collé (le survol visuel ne persiste pas après relâchement d'un doigt).
- [ ] **Étape 4 : essai réel** sur l'émulateur (`adb shell input tap` / `swipe` / appui long par `swipe` de même point), captures, examen.
- [ ] **Étape 5 : suite complète** puis commit `✨ Godot : cibles tactiles et gestes`.

---

### Tâche 4 : cycle de vie

**Fichiers :** créer `ui/lifecycle.gd` ; modifier `app.gd`, `game/session.gd` (si l'API de pause n'existe pas déjà), `test/suites/mobile_suite.gd`.

**Interfaces :**
- Produit : `Lifecycle` (nœud) : relaie `NOTIFICATION_APPLICATION_PAUSED` / `RESUMED` et `NOTIFICATION_WM_GO_BACK_REQUEST` (Retour Android) ; `Session.set_paused(p: bool)` : le chrono et le rythme d'animation s'arrêtent (`pump(delta)` n'avance plus) ; au retour, le chrono reprend là où il s'est arrêté (aucune expiration pendant l'absence). Bouton Retour : sur l'accueil → quitter ; en partie → fenêtre de confirmation « Quitter la partie ? » (Oui = retour à l'accueil, Non = reprise) ; la confirmation met aussi le chrono en pause. `DisplayServer.screen_set_keep_on(true)` pendant une partie, `false` ailleurs.

- [ ] **Étape 1 : écrire les tests** : `set_paused(true)` pendant 60 s simulées puis `false` : le chrono n'a pas bougé ; une expiration n'a pas lieu pendant la pause ; Retour en partie ouvre la confirmation sans quitter ; « Non » reprend ; « Oui » revient à l'accueil et libère la session (`dispose`) ; pause pendant une attaque animée : l'animation s'arrête et reprend (aucun nœud orphelin, `fx.clear()` sûr). Lancer — attendu : échec.
- [ ] **Étape 2 : implémenter.**
- [ ] **Étape 3 : essai réel** sur l'émulateur : `adb shell input keyevent KEYCODE_HOME` pendant mon tour, attendre 30 s, relancer l'application (`adb shell monkey`) : le chrono n'a pas perdu plus que la durée affichée à la sortie ; `KEYCODE_BACK` en partie : confirmation ; écran verrouillé (`KEYCODE_POWER`) puis déverrouillé.
- [ ] **Étape 4 : suite complète** puis commit `✨ Godot : arrière-plan, bouton Retour et écran allumé`.

---

### Tâche 5 : performance et densité des ambiances sur appareil

**Fichiers :** modifier `visual/settings.gd` (densité par défaut en tactile), `ui/ambient.gd` si nécessaire ; notes de mesure dans le README.

- [ ] **Étape 1 :** installer l'APK de debug sur un **appareil réel** (demander au propriétaire de brancher un téléphone Android avec le débogage USB activé ; **c'est un arrêt prévu** : sans appareil, cette tâche se limite aux mesures de l'émulateur, marquées « non représentatives »).
- [ ] **Étape 2 : mesurer** (compteur d'images affiché par une option de debug `--fps` ou `Engine.get_frames_per_second()` journalisé) : partie à 4 joueurs, ambiances à densité 1,0 puis 0,5 puis 0 ; chargement des textures ; mémoire après 5 parties (`adb shell dumpsys meminfo`).
- [ ] **Étape 3 :** si < 30 images/s à densité 1,0, descendre la densité par défaut en tactile (test : `Settings.AMBIENT_DENSITY` effectif en tactile ≤ la valeur retenue) et le noter ; sinon ne rien changer.
- [ ] **Étape 4 : commit** `⚡️ Godot : densité des ambiances adaptée aux appareils tactiles` (ou, sans changement, notes de mesure seules : `📝`).

---

### Tâche 6 : iOS (conditionnelle aux prérequis Apple)

**Prérequis, tous hors de portée de l'agent (arrêt prévu) :** Xcode installé depuis l'App Store (`xcode-select -s /Applications/Xcode.app`), modèles d'export iOS de Godot (`ios.zip` : absents de `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`, à installer par Godot > Éditeur > Gérer les modèles d'export), compte développeur Apple (identifiant d'équipe « Team ID »), appareil iOS ou simulateur.

- [ ] **Étape 1 : vérifier les prérequis** (`xcodebuild -version`, présence de `ios.zip`) ; s'il en manque un, **s'arrêter sur cette tâche**, l'écrire dans le ledger, créer quand même le préréglage et le script (étapes 2 et 3) sans les exécuter, et le dire au propriétaire.
- [ ] **Étape 2 : préréglage « iOS »** (`application/bundle_identifier`, `application/app_store_team_id` **à fournir par le propriétaire**, jamais écrit en dur dans le dépôt ; orientation paysage ; `exclude_filter` identique).
- [ ] **Étape 3 : `scripts/godot-ios.sh`** : exporte le projet Xcode dans `apps/godot/build/ios/` (ignoré par git) et affiche la marche à suivre pour l'ouvrir et l'installer.
- [ ] **Étape 4 (si prérequis réunis) :** compiler pour le simulateur, lancer, capturer (`xcrun simctl io booted screenshot`), vérifier zones sûres (encoche, barre d'accueil) et gestes comme aux tâches 2 à 4 ; essai sur appareil si possible.
- [ ] **Étape 5 : commit** `🔧 Godot : export iOS (préréglage et script)`.

---

### Tâche 7 : documentation et clôture

**Fichiers :** `README.md`, `apps/godot/README.md`, `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md` (statut, mesures, décisions), `.gitignore` (`apps/godot/build/`).

- [ ] **Étape 1 : documenter** : installer l'environnement Android (`scripts/android-env.sh`), générer et installer un APK, lancer sur émulateur et sur appareil, ce qui reste pour iOS, tailles et mesures relevées, limites connues (pas de sons, pas de portrait, pas de publication sur les stores, `unique_name` provisoire).
- [ ] **Étape 2 : statut du design** (étape 5 terminée, ou terminée pour Android et iOS en attente de prérequis).
- [ ] **Étape 3 : revue finale** par un relecteur indépendant (modèle le plus capable) avec la liste « Revue ciblée » ci-dessus ; corriger les constats importants avec un test qui échoue d'abord ; suite complète (`npm run godot:test`, `npx vitest run`, `npx tsc --noEmit -p apps/web`, `npm run build`, `npm run godot:golden` sans différence, export web inchangé) ; commit `📝 HexFight sous Godot : mobile et documentation`, puis push.

## Points à décider par le propriétaire (le plan avance avec la valeur proposée, à corriger si besoin)

1. **Identifiant d'application** : `com.hexfight.game` (provisoire).
2. **Appareil Android réel** : nécessaire à la tâche 5 ; sans lui, les mesures de fluidité restent non représentatives.
3. **Xcode et compte Apple** : nécessaires à la tâche 6 ; sinon livrée « prête, non exécutée ».
4. **Licences Android** : à accepter par vous (`sdkmanager --licenses`), pas par l'agent.
