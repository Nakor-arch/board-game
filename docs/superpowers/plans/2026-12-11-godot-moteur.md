# HexFight sous Godot — étape 1 : moteur et parité — plan d'implémentation

> **Pour les agents :** SOUS-COMPÉTENCE REQUISE : utiliser superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans pour exécuter ce plan tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** porter le moteur de règles HexFight (et l'IA) du TypeScript vers GDScript, avec une preuve de parité exacte contre le moteur TS.

**Architecture :** le moteur TS (`packages/hexfight`, `packages/shared`) reste la référence. Un script TS génère des « parties de référence » en JSON (`apps/godot/test/golden/`). Un lanceur de tests Godot en ligne de commande rejoue ces parties avec le moteur GDScript (`apps/godot/engine/`) et exige des états identiques à chaque pas, la même décision de l'IA, les mêmes refus d'actions illégales.

**Pile :** Godot 4.7.2 (`/opt/homebrew/bin/godot`, déjà installé), GDScript typé, TypeScript + vite-node pour le générateur, vitest pour tester le générateur.

**Design :** `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md` (décisions et « Appels du réalisateur » à respecter). Règles : `docs/superpowers/specs/2026-12-10-hexfight-design.md`.

## Contraintes globales

- Le port est **fidèle au TS, défauts compris** : aucune règle corrigée ou améliorée. Un écart de comportement est un bug du port.
- État de jeu = `Dictionary` et `Array` JSON-compatibles, jamais de classes. Une valeur `undefined` TS devient une **clé absente** (jamais `null`) ; les `null` explicites du TS (`winner`, `draft`, `hand`) restent `null`.
- Entiers : tout entier du moteur reste un `int` GDScript (le JSON de Godot lit des flottants : convertir au chargement). Aléa mulberry32 : calculs masqués `& 0xFFFFFFFF`, `Math.imul` par moitiés de 16 bits.
- `sort_custom` de GDScript n'est pas stable : tout tri du TS passe par `Util.stable_sort(arr, cmp)` (départage par index d'origine).
- Pas de `class_name` (le registre des classes exige l'import de l'éditeur) : chaque module est un script chargé par `preload("res://engine/xxx.gd")`, avec des fonctions `static`.
- Les scripts du moteur n'ont aucune dépendance au moteur de rendu Godot (pas de nœuds, pas de scènes) : ils doivent rester utilisables par un futur serveur.
- Noms : `snake_case` pour les fonctions et fichiers ; les clés des dictionnaires gardent exactement les noms TS (`maxMana`, `heroPowerUsed`, `handIndex`…), car ils sont comparés au JSON de référence.
- Messages (erreurs, journal) : comparés à l'octet près, apostrophes typographiques comprises.
- Commits : `<gitmoji> <message>` suivi de `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Revue ciblée (cas que les tests exercent explicitement)

1. **Égalités dans l'IA** (coûts, points de vie, forces identiques) : l'ordre de départage doit être celui du tri stable JS.
2. **Débordement 32 bits** de mulberry32 et `Math.floor(v * n)` : mêmes tirages pour des graines extrêmes (0, 1, 2³¹ − 1, 2³² − 1).
3. **Entier ou flottant** : un `handIndex` à 0,5 ou négatif est refusé avec le message exact ; un `1` lu du JSON reste un entier.
4. **Clé absente ou `null`** : `target` absent d'une action, `hand: null` d'une vue adverse, `winner: null` en cours de partie.
5. **Journal et messages** : égalité exacte, y compris `’` et les accents.
6. **Parties limites** : fatigue (deck vide), plateau plein, main pleine, fin par `MAX_ROUNDS`, 4 joueurs avec éliminations.

## Structure des fichiers

- `apps/godot/project.godot` — projet Godot (renderer minimal, pas de scène principale à ce stade).
- `apps/godot/engine/` — `util.gd`, `config.gd`, `peoples.gd`, `rng.gd`, `draft_offers.gd`, `cards.gd`, `decks.gd`, `hero_powers.gd`, `effects.gd`, `hero_power_use.gd`, `turn.gd`, `draft.gd`, `game.gd`, `actions.gd`, `view.gd`, `from_view.gd`, `options.gd`, `ai.gd`.
- `apps/godot/test/run.gd` — lanceur (parcourt `test/suites/*.gd`), `apps/godot/test/t.gd` — assertions, `apps/godot/test/suites/*.gd` — suites.
- `apps/godot/test/golden/` — JSON générés : `static.json`, `canonical-vectors.json`, `games/*.json`.
- `scripts/canonical.ts`, `scripts/gen-golden.ts`, `scripts/gen-golden.test.ts` (ou `packages/hexfight/test/golden.test.ts`) — génération des références.
- `package.json` : scripts `godot:golden` (génère) et `godot:test` (lance Godot).

## Format des références (contrat entre Tâche 2 et Tâches 3 à 7)

**Encodage canonique** (identique en TS et en GDScript) : clés d'objet triées par ordre des points de code ; entiers sans partie décimale ; pas d'espace ; chaînes : `"` `\\` échappés, `\b \f \n \r \t` en forme courte, autres contrôles `< 0x20` en `\u00xx` minuscules, tout le reste littéral UTF-8 ; clés `undefined` omises. **Empreinte** : FNV-1a 32 bits de l'encodage canonique en UTF-8, écrite en hexadécimal sur 8 caractères minuscules.

`static.json` : `{ config, peoples: { ids: [...], identity: {...} }, cards: [...liste ordonnée...], decks: {...}, heroPowers: {...}, rng: [{ seed, steps: [{ u32, next }, ...10] }], offers: [{ rng, taken, offers, rngOut }] }` — `u32` est la valeur entière avant division par 2³² (évite tout flottant).

`games/<n>p-<seed>-<draft|nodraft>.json` : `{ options: { seed, draft, players: [{ id, name, isAI }] }, full: bool, steps: [{ player, action, aiAction, stateBefore?, hashBefore, hashAfter, stateAfter?, viewHash, targets: { "<uid>": [Target...] }, checkError, refusals: [{ action, ok, error?, hashAfter? }] }], final: { winner, round, finished } }`. `stateBefore`/`stateAfter` sont présents seulement si `full` (une partie par nombre de joueurs). `aiAction` est le choix de l'IA pour la vue du joueur courant ; l'action appliquée est ce choix. `viewHash` : empreinte de `viewFor(stateBefore, player)`. `targets` : `attackTargets(view, uid)` pour chaque serviteur du joueur courant. `checkError` : `checkAction(view, action)`. `refusals` : présent un pas sur sept ; actions illégales fixes et mutations (graine propre au pas) appliquées à `stateBefore`.

Corpus : 2, 3 et 4 joueurs × graines 1 à 8 × avec et sans draft (48 parties). Taille cible : moins de 8 Mo pour l'ensemble.

---

### Tâche 1 : projet Godot, lanceur de tests et utilitaires

**Fichiers :**
- Créer : `apps/godot/project.godot`, `apps/godot/engine/util.gd`, `apps/godot/test/run.gd`, `apps/godot/test/t.gd`, `apps/godot/test/suites/util_suite.gd`, `apps/godot/.gitignore` (`.godot/`)
- Modifier : `package.json` (script `godot:test`), `.gitignore` racine si besoin.

**Interfaces :**
- Produit : `Util.canonical(v: Variant) -> String`, `Util.fnv1a(s: String) -> String` (8 hex), `Util.hash(v: Variant) -> String` (= `fnv1a(canonical(v))`), `Util.stable_sort(arr: Array, cmp: Callable) -> Array` (copie triée, `cmp(a, b) -> int` à la manière du comparateur JS), `Util.normalize(v: Variant) -> Variant` (convertit les flottants entiers du JSON en `int`, récursivement), `Util.load_json(path: String) -> Variant` (lit et normalise).
- Lanceur : `godot --headless --path apps/godot -s test/run.gd` ; code de sortie 0 si tout passe, 1 sinon ; chaque suite expose `static func run(t) -> void` ; `t.eq(actual, expected, label)`, `t.ok(cond, label)` (comparaison par empreinte canonique) ; affiche `N tests, M échecs` et les 10 premiers échecs avec libellé.

- [ ] **Étape 1 : écrire les tests d'utilitaires.** Dans `util_suite.gd` : `canonical` clés triées (`{"b":1,"a":[2,"x"]}` → `{"a":[2,"x"],"b":1}`), entier sans `.0`, chaîne avec `"`, `\n`, `\u0001`, `’`, `é` ; `fnv1a("a")` = `e40c292c` et `fnv1a("")` = `811c9dc5` ; `stable_sort` conserve l'ordre d'origine pour des clés égales sur 50 éléments ; `normalize` transforme `3.0` en `3` mais pas `3.5`. (Les vecteurs partagés avec le TS arrivent à la Tâche 2.)
- [ ] **Étape 2 : lancer et constater l'échec** — `godot --headless --path apps/godot -s test/run.gd` — attendu : échec (utilitaires absents).
- [ ] **Étape 3 : implémenter `util.gd`, `t.gd`, `run.gd`, `project.godot`** — `canonical` écrit à la main (pas `JSON.stringify`) ; `fnv1a` sur les octets UTF-8 avec masquage 32 bits ; `stable_sort` par décoration `{i, v}` et `sort_custom`.
- [ ] **Étape 4 : relancer** — attendu : tous les tests passent, code de sortie 0. Vérifier que le lanceur sort en 1 si une assertion échoue (ajouter temporairement une assertion fausse, puis la retirer).
- [ ] **Étape 5 : script npm et commit** — `"godot:test": "godot --headless --path apps/godot -s test/run.gd"` ; commit `✨ Godot : projet, lanceur de tests et utilitaires`.

---

### Tâche 2 : générateur de références TypeScript

**Fichiers :**
- Créer : `scripts/canonical.ts`, `scripts/gen-golden.ts`, `packages/hexfight/test/golden.test.ts`, `apps/godot/test/golden/*` (générés)
- Modifier : `package.json` (script `godot:golden`), `apps/godot/test/suites/util_suite.gd` (vecteurs partagés)

**Interfaces :**
- Consomme : le moteur TS (`newGame`, `applyAction`, `chooseAction`, `viewFor`, `checkAction`, `attackTargets`, `CARDS`, `PEOPLE_DECKS`, `HERO_POWERS`, config) et `nextRandom`, `drawOffers`, `PEOPLE_IDENTITY` de `@boardgame/shared`.
- Produit : `canonical(v: unknown): string`, `fnv1a(s: string): string` ; les fichiers du format ci-dessus ; `generate(): { files: Record<string, string> }` pur (n'écrit rien) pour que le test vérifie le déterminisme.

- [ ] **Étape 1 : tests vitest** (`golden.test.ts`) : les mêmes exemples d'encodage et d'empreinte que la Tâche 1 ; deux appels de `generate()` donnent des fichiers identiques octet pour octet ; chaque partie du corpus se termine (vainqueur défini) ; l'action de chaque pas est légale ; les fichiers `full` contiennent `stateBefore`/`stateAfter` et les autres non ; taille totale sous 8 Mo ; chaque `refusals` contient au moins une action fixe refusée avec son message.
- [ ] **Étape 2 : lancer** `npx vitest run packages/hexfight/test/golden.test.ts` — attendu : échec (générateur absent).
- [ ] **Étape 3 : implémenter `canonical.ts` et `gen-golden.ts`.** Actions illégales fixes : index de main hors limites, négatif, non entier (0,5), joueur qui n'est pas le courant, serviteur inconnu, cible invalide, mana insuffisant (pas de forcer), étape incorrecte, `choosePeople` hors draft. Mutations : à partir de l'action légale du pas, changer d'index, de joueur, d'uid, de type, supprimer la cible, avec un générateur seedé par `(seed, n°pas)`. Vecteurs RNG : graines 0, 1, 2, 42, 2³¹ − 1, 2³² − 1 et quelques autres, 10 tirages chacun ; offres de draft pour plusieurs `taken`. Écrire aussi `canonical-vectors.json` (valeurs piégeuses, leur encodage et leur empreinte).
- [ ] **Étape 4 : script `godot:golden`** écrit les fichiers sur disque ; l'exécuter ; relancer vitest — attendu : passe.
- [ ] **Étape 5 : brancher les vecteurs partagés** dans `util_suite.gd` (`canonical-vectors.json`) puis `npm run godot:test` — attendu : passe.
- [ ] **Étape 6 : commit** (références comprises) `✨ Parties de référence pour la parité Godot`.

---

### Tâche 3 : données et aléa en GDScript

**Fichiers :**
- Créer : `apps/godot/engine/{config,peoples,rng,draft_offers,cards,decks,hero_powers}.gd`, `apps/godot/test/suites/data_suite.gd`

**Interfaces :**
- Produit : `Config` (constantes `HERO_HP`…`FATIGUE_DAMAGE`, `STEP_SECONDS`) ; `Peoples.IDS: Array` (même ordre que `PEOPLE_IDS`), `Peoples.IDENTITY: Dictionary` ; `Rng.next_random(seed: int) -> Array` (`[v: float, next: int]`) et `Rng.next_u32(seed: int) -> Array` (`[u32: int, next: int]`) ; `DraftOffers.draw_offers(rng: int, taken: Array) -> Dictionary` (`{offers, rng}`) ; `Cards.CARDS: Dictionary` (id → définition, mêmes clés que `CardDef`, clés optionnelles absentes si non définies), `Cards.list: Array` ; `Decks.PEOPLE_DECKS`, `Decks.build_deck(people_id: String) -> Array` ; `HeroPowers.HERO_POWERS`.

- [ ] **Étape 1 : écrire `data_suite.gd`** : config, ordre et contenu des peuples, cartes (égalité par empreinte, liste ordonnée), decks, pouvoirs, 6+ graines × 10 tirages (`u32` et `next`), offres de draft, le tout contre `static.json`.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter les modules.** Les données sont recopiées depuis les fichiers TS ; `mulberry32` : `s = (seed + 0x6d2b79f5) & 0xFFFFFFFF`, `t` calculé avec un `imul32` par moitiés de 16 bits.
- [ ] **Étape 4 : relancer** — attendu : passe, y compris pour les graines extrêmes.
- [ ] **Étape 5 : commit** `✨ Godot : données, aléa et offres de draft`.

---

### Tâche 4 : moteur d'état (effets, tours, actions, jeu)

**Fichiers :**
- Créer : `apps/godot/engine/{effects,hero_power_use,turn,draft,game,actions}.gd`, `apps/godot/test/suites/replay_suite.gd`

**Interfaces :**
- Produit : `Game.new_game(opts: Dictionary) -> Dictionary` (`opts` : `seed`, `players`, `draft`) ; `Game.begin_play(state)` ; `Actions.apply_action(state: Dictionary, action: Dictionary) -> Dictionary` (`{ok: true, state}` ou `{ok: false, error}`) — travaille sur `duplicate(true)` comme le TS sur `structuredClone` et laisse l'état d'entrée intact ; `Draft.choose_people`, `Draft.choose_first_offer` ; `Turn.start_turn`, `advance_turn`, `settle`, `next_step`, `timeout`, `winner_of` ; `Effects.*` (mêmes fonctions que `effects.ts`) ; `HeroPowerUse.use_hero_power`.
- Consomme : les modules de la Tâche 3.

- [ ] **Étape 1 : écrire `replay_suite.gd`** : pour chacune des 48 parties, `new_game(options)` doit avoir l'empreinte de `hashBefore` du premier pas ; pour chaque pas, `apply_action(state, action)` renvoie `ok` et l'empreinte `hashAfter` ; pour les parties `full`, état égal à `stateAfter` (message de différence lisible : premier chemin divergent). Vérifier aussi que l'état d'entrée n'est pas modifié et que `final` correspond.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : porter dans l'ordre** `effects` → `hero_power_use` → `turn` → `draft` → `game` → `actions`, en conservant l'ordre des opérations et des messages ; `Array.splice` / `splice(0, n)` → équivalents exacts, division et `Math.floor` → `floori`, attention aux copies (`duplicate(true)`) là où le TS mute un clone.
- [ ] **Étape 4 : relancer** — attendu : les 48 parties passent pas à pas. En cas d'écart, corriger le port, jamais la référence.
- [ ] **Étape 5 : commit** `✨ Godot : moteur de règles (effets, tours, actions)`.

---

### Tâche 5 : vues, validation et options

**Fichiers :**
- Créer : `apps/godot/engine/{view,from_view,options}.gd`, `apps/godot/test/suites/view_suite.gd`

**Interfaces :**
- Produit : `View.view_for(state: Dictionary, me: String) -> Dictionary` (mains et decks adverses retirés, `handSize`/`deckSize`, `hand` à `null` pour les autres, `draft.offers` vide si ce n'est pas mon choix) ; `FromView.state_from_view(view: Dictionary) -> Dictionary` (cartes cachées `'?'`, `rng` à 0) ; `Options.check_action(view, action) -> Variant` (`null` ou message) ; `Options.attack_targets(view, attacker_uid) -> Array`.

- [ ] **Étape 1 : écrire `view_suite.gd`** : à chaque pas, empreinte de `view_for(state_before, player)` = `viewHash` ; `check_action` de l'action appliquée = `checkError` ; `attack_targets` pour chaque serviteur = `targets` (ordre compris).
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter** les trois modules.
- [ ] **Étape 4 : relancer** — attendu : passe sur les 48 parties.
- [ ] **Étape 5 : commit** `✨ Godot : vues, reconstruction d'état et options`.

---

### Tâche 6 : IA

**Fichiers :**
- Créer : `apps/godot/engine/ai.gd`, `apps/godot/test/suites/ai_suite.gd`

**Interfaces :**
- Produit : `Ai.choose_action(view: Dictionary) -> Dictionary` (action prête pour `Actions.apply_action`, clés absentes si non définies).
- Consomme : `Options`, `Cards`, `HeroPowers`, `Config`, `Util.stable_sort`.

- [ ] **Étape 1 : écrire `ai_suite.gd`** : pour chaque pas des 48 parties, `choose_action(view_for(state_before, player))` doit être égal (empreinte canonique) à `aiAction`. Le lanceur affiche pour un écart le numéro de partie, le pas et les deux actions.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : porter `ai.ts`** : tous les `sort` passent par `Util.stable_sort` avec un comparateur équivalent (`b - a`, etc.) ; `Infinity` → `INF` ; garder l'ordre exact des candidats et des conditions.
- [ ] **Étape 4 : relancer** — attendu : passe. Si seules des égalités divergent, vérifier d'abord le départage de tri.
- [ ] **Étape 5 : commit** `✨ Godot : IA`.

---

### Tâche 7 : refus d'actions, parties limites et clôture

**Fichiers :**
- Créer : `apps/godot/test/suites/refusals_suite.gd`, `apps/godot/README.md`
- Modifier : `README.md` racine (section Godot), `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md` (statut)

- [ ] **Étape 1 : écrire `refusals_suite.gd`** : pour chaque pas portant `refusals`, appliquer chaque action à `stateBefore` (reconstruit par rejeu) : `ok` et, selon le cas, message exact ou empreinte de l'état résultant. Vérifier qu'une action refusée ne modifie pas l'état.
- [ ] **Étape 2 : lancer** — attendu : échec ou écarts à corriger dans le port (messages, entiers non entiers, clés absentes).
- [ ] **Étape 3 : corriger le port** jusqu'à la parité complète ; ajouter dans `gen-golden.ts` (et régénérer) des parties limites si les six cas de « Revue ciblée » ne sont pas tous couverts par le corpus (fatigue, plateau plein, main pleine, fin par `MAX_ROUNDS`, éliminations à 4 joueurs) ; vérifier la couverture avec un petit compteur de cas dans le test TS.
- [ ] **Étape 4 : exécution complète** — `npm run godot:golden && npm run godot:test && npx vitest run` — attendu : tout passe ; relever la durée de `godot:test` (cible : moins de 2 minutes) dans le README.
- [ ] **Étape 5 : documentation** — `apps/godot/README.md` : prérequis (Godot 4.7.2), commandes, comment régénérer les références après un changement de règles TS, règle « un écart de comportement est un bug du port ». Mettre à jour le statut du design (étape 1 terminée).
- [ ] **Étape 6 : revue finale** de l'ensemble de la branche par un relecteur indépendant, puis commit `📝 Godot : documentation du moteur et de la parité`.
