# HexFight sous Godot — étape 3 : parité visuelle — plan d'implémentation

> **Pour les agents :** SOUS-COMPÉTENCE REQUISE : utiliser superpowers:executing-plans (exécution directe, choisie par le propriétaire pour les étapes 1 et 2) ou superpowers:subagent-driven-development. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** l'interface Godot (sobre à l'étape 2) retrouve le rendu de l'interface web actuelle : table ronde en bois avec secteurs de peuple, médaillon du héros, bas d'écran en trois colonnes, lecture lente avec matérialisation des cartes, déplacement des créatures à l'attaque, secousse de l'écran, nombres flottants, ambiances par peuple en particules. À la fin, l'ancienne interface web de HexFight n'a plus rien de plus que la version Godot (condition posée par le design pour la supprimer, étape 4).

**Architecture :** la logique visuelle **pure** (secteurs de la table, particules, différences entre deux vues, intensité de secousse) est portée en GDScript sans nœuds et **comparée au TypeScript** par des références générées. Les nœuds (`ui/table_view.gd`, `ui/fx_layer.gd`, `ui/ambient.gd`, `ui/medallion.gd`) ne contiennent que du dessin et des `Tween`, pilotés par les signaux de la session (`frame_started`, `frame_shown`). Les valeurs de rythme restent dans `game/pace.gd`.

**Pile :** Godot 4.7.2 (`gl_compatibility`, donc `CPUParticles2D` et shaders canvas simples pour tourner aussi en export Web et mobile), moteur et session des étapes 1 et 2.

**Spec :** `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md` (§7 Rendu, étape 3). Plans précédents : `2026-12-11-godot-moteur.md`, `2026-12-11-godot-interface.md` (terminés). Référence visuelle : `apps/web/src/games/hexfight/{tableLayout,ambient,anim,playback,hud}.ts` et `apps/web/src/style.css` (classes `hf-*`).

## Contraintes globales

- Le comportement de jeu ne change pas : aucune modification de `engine/`, de `game/controller.gd`, de `interaction.gd`. `session.gd` gagne seulement un signal (tâche 3). `npm run godot:test` reste vert à chaque tâche.
- Rythme inchangé (`Pace` : élan 0,38 s, retour 0,26 s, attaque 1,1 s, serviteur 1,3 s, sort 1,3 s, pouvoir 0,9 s, étape 0,8 s, draft 0,45 s, secousse 0,46 s, ×0,55 pour le joueur humain). Les animations **ne rallongent jamais** un délai : elles tiennent dans la durée de leur frame.
- Table : toile 2048 px, bord extérieur r = 978, dessus r = 900 (`TABLE_ART`). Diamètre affiché = `min(largeur − 16, 1,12 × hauteur de la zone de table) × 1,0469` (même formule que `.hf-disc`), centré dans la zone de table. Les éléments de jeu (sièges, plateaux, main) restent des **nœuds d'interface par-dessus** la table, comme à l'étape 2.
- Secteurs (degrés, 0° = haut, sens horaire), identiques à `sectorsFor` : 2 joueurs → moi {90, 180}, haut {270, 180} ; 3 → moi {120, 120}, gauche {240, 120}, droite {0, 120} ; 4 → moi {135, 90}, gauche {225, 90}, haut {315, 90}, droite {45, 90}. Placement des adversaires inchangé (étape 2, aligné sur le web).
- Ambiances : 16 particules par secteur de 120° à densité 1 (proportionnel à la largeur), `AMBIENT_DENSITY = 1.0` en constante unique ; mouvements par peuple repris de `AMBIENT` dans `ambient.ts` ; positions déterministes (graine = hachage de `peuple:position`) ; toutes dans le disque du dessus (r ≤ 0,92 × 900 px).
- Texture de peuple `tables/<id>.webp` : **optionnelle** (n'existe pas encore). Sans elle, le secteur est teinté par la couleur du peuple (`Peoples.IDENTITY[id].color`) en mode multiplication, opacité 0,62, comme `--zone-bg` du web.
- Images : copiées (pas déplacées) de `apps/web/public/art/table/` vers `apps/godot/assets/art/table/` (`surface`, `rim`, `shadow`, `room`) ; l'ancien emplacement est supprimé à l'étape 4. Les images sont importées par Godot : `npm run godot:test` doit lancer `godot --headless --path apps/godot --import` d'abord (script `godot:import` ajouté).
- Mouvement réduit : un réglage `Settings.reduced_motion` (faux par défaut, lu aussi depuis la variable d'environnement `HEXFIGHT_REDUCED_MOTION` pour les tests) coupe secousse, élan et particules, comme `prefers-reduced-motion` côté web.
- Commits : `<gitmoji> <message>` + `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Revue ciblée (ce que les tests exercent explicitement)

1. **Animations jamais bloquantes** : session détruite ou « Rejouer » en pleine animation → aucun nœud ni `Tween` orphelin, aucune erreur ; une frame suivante ne démarre pas sur un nœud supprimé.
2. **Cibles disparues** : une attaque dont l'attaquant ou la cible n'a pas de nœud (mort, plateau reconstruit) ne plante pas et n'anime rien.
3. **Secousse** : le plateau revient exactement à sa position d'origine (décalage nul à la fin, même si deux secousses se chevauchent).
4. **Parité des calculs visuels** avec le TS : secteurs (1 à 4 joueurs), particules de chaque peuple dans chaque secteur, différences de vues sur une partie entière.
5. **2, 3, 4 joueurs et 6 peuples** : la table et les secteurs s'affichent sans débordement ; un peuple sans texture de secteur ni portrait a un substitut lisible.
6. **Rejeu rapide** : plusieurs frames enchaînées (4 joueurs, nombreuses attaques) laissent l'interface cohérente avec la vue finale (mêmes nœuds, mêmes valeurs) une fois le rejeu fini.

## Structure des fichiers

- `apps/godot/visual/` (logique pure) : `sectors.gd`, `particles.gd`, `diff.gd` (`diff_views`, `shake_intensity`), `settings.gd`.
- `apps/godot/ui/` : `table_view.gd` (salle, ombre, dessus, secteurs, bord), `sector_shader.gdshader`, `ambient.gd`, `medallion.gd`, `fx_layer.gd` (flottants, secousse, élan, matérialisation, carte lancée), modifications de `game_screen.gd`, `hero_view.gd`, `minion_view.gd`, `card_view.gd`, `art.gd`.
- `apps/godot/game/session.gd` : signal `frame_started`.
- `apps/godot/test/suites/visual_suite.gd`, `fx_suite.gd`, ajouts à `ui_suite.gd`.
- `scripts/golden.ts` : `visual.json` (références TS). `package.json` : `godot:import`.

---

### Tâche 1 : calculs visuels purs et leurs références TypeScript

**Fichiers :**
- Créer : `apps/godot/visual/{sectors,particles,diff,settings}.gd`, `apps/godot/test/suites/visual_suite.gd`
- Modifier : `scripts/golden.ts` (ajout de `visual.json`), `packages/hexfight/test/golden.test.ts`, `package.json`

**Interfaces :**
- Consomme : `Rng.next_random(seed) -> [valeur, graine]` (étape 1), `Peoples`, vues (`View.view_for`).
- Produit :
  - `Sectors.for_players(n: int) -> Array` de `{pos, start, width}` ; `Sectors.TABLE := {canvas: 2048, rim_outer: 978, surface: 900}`.
  - `Particles.AMBIENT` (mouvement par peuple), `Particles.for_sector(people: String, sec: Dictionary, density: float = 1.0) -> Array` de `{left, top, size, dx, dy, rot, durMs, offsetMs}` (left/top en % de la toile).
  - `Diff.diff_views(prev: Dictionary, next: Dictionary) -> Dictionary` `{changes: [{target, delta, dead}], newMinions: [uid]}` ; `Diff.shake_intensity(changes: Array) -> float` et `Diff.shake_frames(intensity: float) -> Array` (portés de `anim.ts`).
  - `Settings.reduced_motion() -> bool`.
- `visual.json` : `{sectors: {"1".."4": …}, particles: {"<peuple>:<pos>": […]}, diffs: [{game, step, changes, newMinions, intensity}]}` — particules pour chaque peuple × chaque position de chaque nombre de joueurs (densité 1) ; différences pour **tous les pas** de 3 parties de référence (2, 3 et 4 joueurs, graine 2), vues du joueur « p0 » entre deux pas consécutifs.

- [ ] **Étape 1 : écrire le générateur et son test TS** (`golden.test.ts` : déterminisme, 6 peuples × positions couvertes, au moins un changement `dead: true` et un `delta > 0` dans les différences) ; lancer — attendu : échec (fonctions d'export absentes), puis ajouter les exports nécessaires dans `apps/web/src/games/hexfight/{tableLayout,ambient,anim}.ts` **sans changer leur comportement** (sortir les fonctions pures si elles ne le sont pas).
- [ ] **Étape 2 : régénérer** (`npm run godot:golden`) ; vérifier que les 50 parties et les autres références sont inchangées (`git diff --stat`), et que la taille totale reste < 8 Mo.
- [ ] **Étape 3 : écrire `visual_suite.gd`** : secteurs, particules (comparaison exacte à 1e-9 près pour les flottants, entiers exacts), différences, intensité de secousse, `shake_frames` (mêmes décalages que `shakeFrames`) ; lancer — attendu : échec.
- [ ] **Étape 4 : porter** `sectors.gd`, `particles.gd` (hachage `imul` 32 bits comme `ambient.ts`), `diff.gd`, `settings.gd`.
- [ ] **Étape 5 : toutes les suites** — attendu : tout passe. Commit `✨ Godot : calculs visuels purs et références TypeScript`.

---

### Tâche 2 : table ronde et secteurs de peuple

**Fichiers :**
- Créer : `apps/godot/assets/art/table/{surface,rim,shadow,room}.webp` (copies), `apps/godot/ui/table_view.gd`, `apps/godot/ui/sector_shader.gdshader`
- Modifier : `apps/godot/ui/game_screen.gd`, `apps/godot/ui/art.gd`, `package.json` (`godot:import`, appelé par `godot:test`), `apps/godot/test/suites/ui_suite.gd`

**Interfaces :**
- Consomme : `Sectors.for_players`, `Art.texture("table", id)`, `Art.texture("tables", people)`, `Peoples.IDENTITY`.
- Produit : `TableView` (`Control`, `mouse_filter = IGNORE`) : `set_layout(area: Vector2)` calcule le diamètre ; `update(view: Dictionary)` met à jour les secteurs (peuple de chaque joueur dans sa position, dans l'ordre des sièges de l'étape 2) ; enfants dans l'ordre : salle (parquet en mosaïque 1024 px sur fond #17110c), ombre, dessus, un secteur par joueur, bord. Le shader de secteur découpe un disque en part angulaire (`angle_start`, `angle_width` en degrés), applique texture ou teinte, `blend_mul`, `opacity 0.62`. `GameScreen.table_view` est le premier enfant visuel derrière sièges, plateaux et main.

- [ ] **Étape 1 : tests** (`ui_suite.gd`) : pour 2, 3, 4 joueurs, `TableView` a autant de secteurs que de joueurs avec les bons angles et le bon peuple ; le diamètre vaut `min(w − 16, 1,12 × h) × 1,0469` ; sans texture de peuple le secteur utilise la couleur du peuple ; `Art.texture("table", "surface")` n'est pas nul (après import) ; la table ne reçoit aucun clic (les cartes et serviteurs restent cliquables par-dessus).
- [ ] **Étape 2 : lancer** — attendu : échec. **Étape 3 : implémenter** (shader canvas : `shader_type canvas_item; render_mode blend_mul;`). **Étape 4 : captures** (`tools/shots.gd`) à 2, 3, 4 joueurs et pour chacun des six peuples ; comparer à l'interface web dans Chrome à 1280 × 720 (même état) : disque, bord, ombre, secteurs, lisibilité du texte sur le bois ; corriger les écarts de proportion.
- [ ] **Étape 5 : toutes les suites**, commit `✨ Godot : table ronde en bois et secteurs de peuple`.

---

### Tâche 3 : médaillon, bas d'écran et sièges

**Fichiers :**
- Créer : `apps/godot/ui/medallion.gd`
- Modifier : `apps/godot/ui/{hero_view,seat_view,game_screen,card_view,minion_view}.gd`, `apps/godot/test/suites/ui_suite.gd`

**Interfaces :**
- Produit : `Medallion` (`Control` 96–120 px, rond) : portrait `Art.texture("peoples", id)` ou substitut (disque couleur du peuple + initiale), cadre selon l'état (tour en cours : doré ; cible : rouge ; éliminé : grisé avec « éliminé »), pastilles de **vie**, **armure** (si > 0) et **mana** (`mana/maxMana`), identifiant de joueur en métadonnée ; signal `clicked(player_id)`. `HeroView` devient un `Medallion` + nom ; `SeatView` = médaillon + éventail de dos de cartes (nombre = `handSize`, pivoté de ±90° sur les côtés) + deck. Bas d'écran : colonne gauche = médaillon + nom + peuple + deck ; centre = barre de phases (Jeu / Combat, chrono, aide) puis main en éventail léger (cartes chevauchées quand > 5) ; droite = pouvoir, étape, annuler. Serviteurs et cartes reprennent les couleurs du peuple (bordure) et un fond de carte arrondi.

- [ ] **Étape 1 : tests** : le médaillon affiche vie / armure / mana, change de cadre selon l'état, émet `clicked` ; l'éventail adverse compte `handSize` dos ; 7 cartes et 5 serviteurs à 4 joueurs tiennent dans 720 px (test de hauteur minimale de l'étape 2 conservé) ; les infobulles et surbrillances de l'étape 2 fonctionnent toujours (suite UI existante verte).
- [ ] **Étape 2 : lancer** — échec. **Étape 3 : implémenter.** **Étape 4 : captures** et comparaison avec le web (bas d'écran, sièges, cartes) ; corriger.
- [ ] **Étape 5 : toutes les suites**, commit `💄 Godot : médaillon, bas d'écran et sièges`.

---

### Tâche 4 : lecture animée — élan, secousse, nombres flottants, matérialisation

**Fichiers :**
- Créer : `apps/godot/ui/fx_layer.gd`, `apps/godot/test/suites/fx_suite.gd`
- Modifier : `apps/godot/game/session.gd` (signal `frame_started(frame, view)` émis au **début** du délai de l'élan d'une attaque), `apps/godot/ui/game_screen.gd`, `apps/godot/ui/{minion_view,card_view}.gd`, `apps/godot/test/suites/session_suite.gd`

**Interfaces :**
- Consomme : `Session.frame_started` / `frame_shown(frame, previous_view, view)`, `Diff.diff_views`, `Diff.shake_intensity`, `Diff.shake_frames`, `Pace`.
- Produit : `FxLayer` (`Control` plein écran par-dessus, `mouse_filter = IGNORE`) : `bind(game_screen)`, et sur les signaux :
  - **Élan** (`frame_started` d'une attaque) : le nœud du serviteur attaquant file vers le centre de sa cible en `Pace.LUNGE` (agrandi ×1,25) ; à `frame_shown`, retour en `Pace.BACK` (`settleBack`). Si l'un des deux nœuds manque : rien.
  - **Secousse** (`frame_shown`) : décalage du nœud racine du plateau selon `shake_frames(intensité)` pendant `Pace.SHAKE`, retour exact à (0, 0) ; une nouvelle secousse annule la précédente proprement.
  - **Nombres flottants** : `+n` vert / `−n` rouge à la position de la cible (position **avant** la frame pour un serviteur détruit), `💥` pour une mort (sinon texte « ✖ » si la police n'a pas le glyphe), montent et s'effacent en ~0,9 s puis sont libérés.
  - **Matérialisation** : un serviteur nouveau (uid inconnu avant la frame) apparaît par fondu + échelle 0,6 → 1 en ~0,5 s ; un sort lancé affiche brièvement la carte (`frame.cardId`) au centre (échelle + fondu, ~0,9 s) puis la retire.
  - `FxLayer.clear()` arrête tous les `Tween`, supprime les nœuds temporaires (appelé à `dispose` de la session et à « Rejouer »). Aucun effet quand `Settings.reduced_motion()` (secousse, élan, particules) ; flottants et matérialisation raccourcis à un fondu.
- `session.gd` : l'ordre des signaux est testé (`frame_started` avant `frame_shown` pour une attaque, jamais pour les autres actions).

- [ ] **Étape 1 : tests** (`fx_suite.gd`, avec `process_frame` et avancement des `Tween` par `Engine`/`SceneTree`) : attaque → l'attaquant a un décalage non nul pendant l'élan puis nul après le retour ; secousse → position du plateau à (0, 0) à la fin, y compris deux secousses rapprochées ; flottants créés avec le bon texte et bonne couleur, puis tous libérés ; mort de serviteur → burst ; sort → carte affichée puis retirée ; serviteur nouveau → échelle 0,6 puis 1 ; `clear()` pendant une animation → plus aucun enfant temporaire ni `Tween` actif ; attaque dont un nœud manque → aucune erreur ; `reduced_motion` → aucun décalage ; plusieurs frames enchaînées → vue finale identique à celle sans animation.
- [ ] **Étape 2 : lancer** — échec. **Étape 3 : implémenter.** **Étape 4 : vérification en fenêtre** : enregistrer une courte séquence d'images (captures à intervalles réguliers pendant une attaque et un sort sur états fabriqués) et les inspecter ; comparer au web (vidéo CDP ou captures) pour le sens, la durée et l'amplitude.
- [ ] **Étape 5 : toutes les suites**, commit `✨ Godot : lecture animée (élan, secousse, nombres flottants, matérialisation)`.

---

### Tâche 5 : ambiances en particules et clôture

**Fichiers :**
- Créer : `apps/godot/ui/ambient.gd`
- Modifier : `apps/godot/ui/table_view.gd`, `apps/godot/test/suites/visual_suite.gd`, `apps/godot/test/suites/ui_suite.gd`, `apps/godot/README.md`, `README.md`, `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md`, `docs/art-guide.md`

**Interfaces :**
- Produit : `Ambient` (un par secteur, `CPUParticles2D` ou petits `Sprite2D` animés par `Tween` en boucle) : une particule par entrée de `Particles.for_sector`, forme par peuple (feuille, grain, étincelle, grain de sable, étoile de pièce, braise : formes dessinées en code, sans image), mouvement `dx/dy/rot/durMs`, phase initiale `offsetMs` ; les particules **ne sont pas recréées** à chaque changement de vue (la phase reste continue) ; `AMBIENT_DENSITY` en constante unique dans `settings.gd` ; arrêt complet si `reduced_motion` ou si le nœud sort de l'arbre.

- [ ] **Étape 1 : tests** : nombre de particules par secteur = `Particles.for_sector` (4 joueurs : 4 secteurs de 90° → 12 chacun) ; positions dans le disque du dessus ; les nœuds survivent à 100 `changed` de la session (mêmes instances) ; densité 0 → aucune particule ; `reduced_motion` → aucune ; libération complète quand l'écran de partie est détruit.
- [ ] **Étape 2 : lancer** — échec. **Étape 3 : implémenter.** **Étape 4 : captures animées** (séquence d'images) pour chaque peuple ; régler les formes et la densité pour qu'elles restent discrètes sur le texte.
- [ ] **Étape 5 : parcours complet** : suites de parties automatiques (`autoplay_suite`) toujours vertes avec table, médaillons, animations et ambiances actifs ; mesurer la durée de `npm run godot:test` (cible : < 3 min) et le coût d'image en fenêtre (4 joueurs, ambiances à densité 1 : pas de saccade perceptible ; sinon réduire la densité par défaut et le noter).
- [ ] **Étape 6 : parité** : liste de contrôle ligne par ligne web ↔ Godot (table ronde, secteurs, bord, ombre, médaillon, trois colonnes, journal, tooltip, rythme, élan, retour, secousse, flottants, matérialisation, ambiances ×6) dans `apps/godot/README.md` avec, pour chaque ligne, « identique » ou l'écart assumé ; mettre à jour le statut du design (étape 3 terminée), le README racine, et `docs/art-guide.md` (emplacement final des images de table dans `apps/godot/assets/art/`).
- [ ] **Étape 7 : revue finale** de l'ensemble par un relecteur indépendant (modèle le plus capable) avec la liste « Revue ciblée » ci-dessus ; corriger les constats importants avec un test qui échoue d'abord ; commit `📝 Godot : parité visuelle et documentation`.
