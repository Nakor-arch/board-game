# Mode territoire — plan d'exécution

> **Pour les agents :** exécuter tâche par tâche (superpowers:executing-plans). Cases à cocher `- [ ]` pour le suivi. Travail sur la branche `territoire` (la branche `main` reste jouable) ; on ne pousse qu'avec l'accord de Julien.

**But :** remplacer les règles du moteur Godot par le mode « territoire » (grille hexagonale, terraformation, déplacement/combat au contact, nourriture, paliers), puis l'IA et l'interface.

**Architecture :** nouveau module pur `engine/board.gd` (géométrie des cases : voisinage, distance, capitales, dérivée de `visual/sectors.gd`) ; l'état de partie gagne `cells` (propriétaire, état, occupant) ; les actions `playCard` (avec une case), `move` et `attack` (par adjacence) remplacent les anciennes ; les effets de tour (conversion, isolement, paliers) vivent dans `engine/territory.gd`. Tout reste en `Dictionary`, sans `class_name`, sans temps réel (la session pilote).

**Stack :** Godot 4.7.2, GDScript. Tests : `npm run godot:test` (suites auto-découvertes `apps/godot/test/suites/*_suite.gd`).

**Spec :** `docs/superpowers/specs/2026-12-15-territoire-regles-design.md` (les règles y sont normatives ; en cas de doute elle l'emporte sur ce plan).

## Contraintes globales
- Réponses et messages d'erreur du jeu en français ; commits `<gitmoji> <message>` + ligne `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- Joueurs : 2 à 4. Le joueur d'indice 0 est « mine » (bas de l'écran) ; l'indice i ≥ 1 occupe `positions_for(n-1)[i-1]` : `["top"]`, `["left","right"]`, `["top","left","right"]` (même ordre que `GameScreen.positions_for`).
- Une créature par case. `Config.MAX_BOARD` (5 créatures par joueur) est supprimé : la nourriture (10) borne le nombre.
- Constantes dans `engine/config.gd` : `FOOD_CAPACITY := 10`, `TIER_1 := 4`, `TIER_2 := 7`, `TIER_3 := 10`, `DECK_SIZE := 30`, `TERRA_PER_TURN := 1`.
- Un test qui échoue sur un comportement ancien est **réécrit** pour la nouvelle règle (pas supprimé) ; seuls les tests de parité avec le TypeScript (`test/golden/games`, `canonical-vectors`, `static`, `malformed` générés par `scripts/gen-golden.ts`) sont retirés de la suite et de `package.json`.
- `npm run godot:test` ne doit jamais rester bloqué : un parse error dans une suite fige le lancement, toujours lancer les suites touchées avec un garde de temps.

## Review Focus
1. Création et fin d'une partie à 2, 3 et 4 joueurs (capitales distinctes, jamais voisines de la capitale d'un autre) : test de chaque effectif.
2. Une créature tuée sur une case en terraformation : la case redevient neutre tout de suite.
3. Case isolée entre deux peuples → neutre ; entourée d'un seul → ce peuple ; recalcul jusqu'à stabilité sans boucle infinie.
4. Barrage de Provocation : aucune entrée ni terraformation dans les cases adjacentes, y compris pour une invocation et pour un déplacement ; la Provocation reste attaquable.
5. Retrait d'aura de palier : une créature à 0 PV après le retrait meurt (et libère sa case et sa nourriture).

---

## Plan 1 — Plateau et règles de base (moteur seul)

### Task 1 : géométrie du plateau — `engine/board.gd`
**Files :** Create `apps/godot/engine/board.gd`, `apps/godot/test/suites/board_suite.gd` ; Modify `apps/godot/engine/config.gd`.
**Interfaces — Produces :**
- `Board.count() -> int` (nombre de cases = `Sectors.grid().size()`), `Board.center(i: int) -> Vector2` (centre en pixels de référence).
- `Board.neighbors(i: int) -> Array` (indices des cases adjacentes, 2 à 6, triés), `Board.adjacent(a, b) -> bool`, `Board.distance(a, b) -> int` (pas hexagonaux).
- `Board.seat_positions(n: int) -> Array` (`["mine", ...positions_for(n-1)]`), `Board.capital_cell(index: int, n: int) -> int` (case du siège la plus reculée et centrée dans le secteur de `Sectors.for_players(n)` du joueur `index`).
- [ ] Test : chaque case a 2–6 voisins, la relation est symétrique, distance(a,a)=0, voisins à distance 1 ; capitales des n joueurs distinctes, aucune voisine d'une autre, à distance ≥ 5 d'une autre à 2 joueurs ; `Board.count()` entre 40 et 90.
- [ ] Implémenter (voisins : centres à moins de `1.1 × Sectors.HEX_W`, cache statique). Lancer `board`.
- [ ] Commit `✨ Godot : géométrie du plateau de cases (voisinage, distance, capitales)`.

### Task 2 : état de partie — `game.gd`, `config.gd`, `view.gd`, `from_view.gd`
**Interfaces — Produces :** `state.cells`: Array de `{"kind": "neutral"|"terraforming"|"terraformed"|"capital", "owner": String ("" si neutre), "uid": int (0 = libre)}` ; `player.capital: int` ; `player.terraUsed: bool` ; minion `{..., "cell": int, "moved": bool}` ; `Territory.count(state, player_id) -> int` (cases `terraformed` + `capital` du joueur).
- [ ] Test (suite `territory_suite.gd`) : `Game.new_game` (2, 3, 4 joueurs, sans draft) : `cells.size() == Board.count()`, exactement n cases `capital` appartenant chacune à son joueur, les autres `neutral`, `Territory.count == 1`, `view_for` et `state_from_view` conservent `cells`.
- [ ] Implémenter : `Game.new_game`/`begin_play` créent `cells` et `capital` (après le draft aussi) ; `View`/`FromView` copient `cells`.
- [ ] Commit.

### Task 3 : poser une créature — `actions.gd`, `effects.gd`, `engine/territory.gd`
**Interfaces — Produces :** action `{"type":"playCard","player","handIndex","cell":int,"target"?}` (`cell` obligatoire pour une créature) ; `Territory.can_place(state, player, cell) -> Variant` (null si légal, sinon message : case occupée, capitale, hors territoire/non adjacente, zone de barrage ennemie, limite de terraformation) ; `Territory.barrage(state, player_id) -> Dictionary` (cases interdites au joueur : voisines d'une créature adverse avec Provocation) ; `Effects.summon_minion(state, owner, card_id, cell, exhausted?)`.
- [ ] Tests : pose sur sa capitale voisine / case terraformée libre (légal, pas de limite) ; sur une case neutre adjacente à son territoire (légal, la case passe en `terraforming` du joueur, `terraUsed`), une 2e terraformation le même tour refusée mais pose sur case possédée possible ; neutre non adjacente refusée ; case occupée refusée ; case de la capitale refusée ; case ennemie terraformée refusée (on ne pose pas chez l'autre) ; voisine d'une Provocation adverse refusée.
- [ ] Implémenter ; les invocations (Rejeton, Dryade, Floraison, Pousse) vont sur une case libre **terraformée** du joueur, la plus proche du lanceur (de la capitale pour le pouvoir de héros) ; sans case, elles échouent sans effet.
- [ ] Commit.

### Task 4 : début de tour — conversion, isolement
**Interfaces — Produces :** `Territory.start_of_turn(state, player)` (convertit les cases `terraforming` du joueur dont la créature est en vie ; sinon neutre ; réinitialise `terraUsed`, `moved`, `attacked`) ; `Territory.settle_isolated(state)` (boucle jusqu'à stabilité).
- [ ] Tests : conversion au début du tour du poseur seulement ; créature morte → case neutre ; case isolée (tous voisins terraformés, un seul peuple) prend ce peuple ; entre deux peuples → neutre ; le bord du plateau compte comme un mur ; un voisin neutre ou `terraforming` empêche l'isolement ; la capitale n'est jamais convertie ; pas de boucle infinie (test sur un damier à deux peuples).
- [ ] Implémenter ; brancher dans `Turn.start_turn`.
- [ ] Commit.

### Task 5 : déplacement — action `move`
**Interfaces — Produces :** `{"type":"move","player","uid","cell"}` ; refus : étape ≠ « combat », créature introuvable/épuisée/déjà bougé, case non adjacente, occupée, capitale, barrage. Règles de capture : entrer sur une case neutre → `terraforming` (si `terraUsed` déjà vrai : permis mais la case reste neutre) ; case ennemie vide → neutre puis `terraforming` du joueur (même limite) ; case ennemie `terraforming` → annulée puis `terraforming` du joueur ; quitter une case `terraforming` du joueur la rend neutre.
- [ ] Tests : chaque règle ci-dessus ; Charge/Saut rendent la créature mobile le tour de la pose ; `Territory.settle_isolated` appelé après chaque capture.
- [ ] Implémenter, commit.

### Task 6 : attaque au contact
**Modifies :** `actions.gd::_attack` ; `options.gd::attack_targets(view, uid)` (cibles adjacentes à la créature).
- [ ] Tests : cible adjacente seulement ; une créature attaquée rend ses dégâts ; une capitale n'attaque ni ne rend ; l'armure absorbe ; une créature morte libère sa case ; si elle était sur une case `terraforming`, la case redevient neutre sur-le-champ ; plus de règle « Provocation = cible obligatoire ».
- [ ] Implémenter, commit.

### Task 7 : élimination et fin de partie
- [ ] Tests : capitale à 0 PV → joueur éliminé, ses créatures disparaissent, ses cases deviennent neutres, `settle_isolated` rejoué ; dernier en vie gagne ; à `MAX_ROUNDS` le plus grand territoire gagne, à égalité les PV de capitale puis l'ordre des joueurs.
- [ ] Implémenter (`Effects.remove_dead`, `Turn._finish_by_limit`), commit.

### Task 8 : adapter les tests moteur existants (suites `data`, `util`, `view`, `refusals`, `malformed`, `controller`, `ai` pour la partie moteur)
- [ ] Réécrire les attentes qui supposent l'ancien jeu (cibles de héros sans position, plateau de 5…) ; retirer de `package.json`/`scripts` la génération de golden de parité moteur et supprimer les suites de parité ; garder `visual.json`. `npm run godot:test` vert sauf les suites UI (traitées au Plan 4) — les marquer attendues-rouges dans le ledger.
- [ ] Commit.

**Livrable Plan 1 :** parties jouables au moteur par des appels directs (test « partie scriptée » : deux joueurs déplacent leurs créatures jusqu'à éliminer une capitale).

---

## Plan 2 — Nourriture, paliers, decks de 30

### Task 9 : nourriture
**Interfaces :** `Food.cost(card_id, player) -> int` (0 sort/Rejeton ; 1 si coût 1–3 ; 2 si ≥ 4 ; 1 pour une créature de peuple à 2 au palier 2), `Food.used(state, player) -> int`.
- [ ] Tests : capacité 10 ; refus de poser sans nourriture libre ; mort libère ; palier 7 abaisse le coût des créatures de peuple seulement ; perdre le palier ne tue personne mais bloque les poses.
- [ ] Implémenter dans `can_place`, commit.

### Task 10 : paliers (aura)
**Interfaces :** `Tiers.level(count) -> int` (0 sous 4, 1 de 4 à 6, 2 de 7 à 9, 3 dès 10, sans effet) ; `Tiers.apply(state)` recalcule les auras (bonus +1/+1 puis +2/+2 aux créatures de peuple ; retire sans dépasser `maxHealth`, tue à 0) ; appelé après chaque changement de territoire.
- [ ] Tests : +1/+1 à 4 cases, +2/+2 à 7 ; neutres jamais ; perte de cases retire le bonus ; créature à 0 PV après retrait meurt, libère case et nourriture ; Rejeton (peuple des Sylvains) bénéficie seulement chez les Sylvains.
- [ ] Implémenter, commit.

### Task 11 : decks de 30 — `decks.gd`, `config.gd`
- [ ] Test : chaque peuple, 30 cartes, 15 neutres + 15 de peuple (5 exemplaires de chacune de ses 3 cartes) ; `DECK_SIZE == 30`.
- [ ] Implémenter, commit.

---

## Plan 3 — IA

### Task 12 : actions légales — `engine/options.gd`
**Interfaces :** `Options.place_cells(view, hand_index) -> Array`, `Options.move_cells(view, uid) -> Array`, `Options.attack_targets(view, uid) -> Array` (existant, adapté).
- [ ] Tests de cohérence : chaque case/cible renvoyée est acceptée par `check_action`, chaque case non renvoyée est refusée.
- [ ] Commit.

### Task 13 : IA — `engine/ai.gd`
- [ ] Tests : (a) l'IA ne joue jamais une action refusée sur 50 parties ; (b) à 2 IA, la partie se termine (victoire ou limite de tours) dans 50 parties de graines différentes sans blocage ; (c) une IA avec un coup mortel sur une capitale adjacente le joue.
- [ ] Implémenter : poser en priorité vers la capitale adverse la plus proche (terraformation), avancer les créatures vers elle, attaquer au contact (mortel d'abord, capitale ensuite, meilleur échange), cartes selon l'ancienne priorité de coût.
- [ ] Commit.

---

## Plan 4 — Session, interaction, rendu

### Task 14 : session et interaction — `game/session.gd`, `game/interaction.gd`
- [ ] Tests (`session_suite`, `interaction_suite`) : cliquer une carte de créature passe en mode `cellTarget` avec la liste des cases légales ; cliquer une case la pose ; cliquer une créature prête passe en mode `move` (cases voisines libres + cibles adjacentes) ; clic sur une cible = attaque ; refus affichés en français ; `autoplay_suite` joue des parties complètes par clics.
- [ ] Implémenter, commit.

### Task 15 : shader — propriétaires par case
- [ ] Remplacer les secteurs en angle de `table_top.gdshader` par une petite texture « propriétaires » (une couleur par case : peuple, état) construite par `TableScene.set_cells(cells)` ; les cases `terraforming` portent un marqueur ; mêmes tuiles de peuple. Test : la texture reflète `state.cells` ; rendu vérifié sur captures 2/3/4 joueurs. Bords : par peuple d'origine du siège.
- [ ] Commit.

### Task 16 : interface — `ui/game_screen.gd`, `ui/table_view.gd`
- [ ] Clics sur la table 3D (case sous la souris via `plane_point` + `Board`) ; surlignage des cases légales ; marqueur « en terraformation » ; capitale dessinée ; compteurs territoire, palier et nourriture dans le médaillon ; créatures posées sur leur case (`Board.center`) ; secousses/éclair inchangés. Tests `ui_suite`, `mobile_suite`, `table_suite` réécrits.
- [ ] Commit.

### Task 17 : finitions
- [ ] README et `docs/`, artefact du catalogue (règles et cartes), `npm run godot:web`, relecture finale de la branche ; fusion dans `main` **après accord de Julien**.
