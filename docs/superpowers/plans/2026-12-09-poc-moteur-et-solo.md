# POC : moteur de règles et solo jouable — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** un jeu jouable dans le navigateur, seul contre 1 à 3 IA, construit sur un moteur de règles pur et testé, prêt à être réutilisé par un serveur (plan suivant, hors périmètre).

**Architecture:** monorepo npm workspaces. `packages/engine` (TypeScript pur, sans DOM ni réseau) contient toutes les règles : `applyAction(state, action) -> Result`, vues filtrées par joueur, IA. `apps/web` (Vite + TypeScript, plateau en SVG, style basique) l'utilise directement en solo. Le hasard vient d'un générateur seedé stocké dans l'état, donc les parties sont reproductibles et testables.

**Tech Stack:** Node 20+, TypeScript, Vitest, Vite. Pas de framework UI (DOM direct).

**Spec:** `docs/superpowers/specs/2026-12-09-boardgame-design.md` ; règles lisibles dans `docs/regles-et-peuples.html`.

## Global Constraints

- Tour par tour strict, 2 à 4 joueurs (humain + 1 à 3 IA en solo), **12 tours** par partie.
- Ressources : `wood`, `wheat`, `stone`, `iron`. Terrains : forêt→bois (défense 1), plaine→blé (0), colline→pierre (1), montagne→fer (2).
- Recruter 1 troupe : 1 blé + 1 bois. Prendre une case neutre : poser plus de troupes que sa défense. Banque : 4 identiques contre 1. 2 fers dépensés avant un combat : +1 au jet.
- Combat : attaquant = d6 + troupes engagées ; défenseur = d6 + troupes de la case + défense du terrain ; égalité au défenseur ; le perdant perd ses troupes engagées, le gagnant perd 1 troupe ; si l'attaquant gagne il prend la case avec ses troupes restantes (au moins 1).
- Une case possédée a toujours au moins 1 troupe, sinon elle redevient neutre.
- Coffre-fort : capacité totale **6** ; invisible des adversaires, remplissage compris ; dépense/échange normaux ; compte au score.
- Déclin : 1 fois par tour ; cases conservées, troupes perdues sauf 1 par case ; production des cases déclinées divisée par 2 (par ressource, arrondi bas) ; nouveau peuple parmi ceux non utilisés, démarre sur une case neutre au choix.
- Score : 1 par case + 1 par groupe de 4 ressources (réserve + coffre) + 2 par peuple décliné (max 3) ; égalité : plus de cases.
- Chrono par niveau : `easy` 45 s, `normal` 30 s, `fast` 20 s, `hardcore` 10 s ; à l'échéance le tour finit automatiquement.
- Six peuples : Sylvains, Fermiers, Nains, Nomades, Marchands, Orques (pouvoirs et faiblesses du livret).
- Les règles n'existent qu'à un seul endroit : `packages/engine`. L'interface n'implémente aucune règle.
- Commits : message en français commençant par un gitmoji, sans préfixe conventionnel (ex. `✨ ajoute la génération du plateau`), terminé par `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Appels du plan (à relire)

- Les actions d'un tour peuvent se faire dans n'importe quel ordre après la production automatique (le livret décrit un ordre indicatif ; l'ordre strict n'apporte rien au POC).
- Plateau hexagonal de rayon 4 (61 cases), terrains tirés au hasard seedé. Départs sur les coins : 2 joueurs → coins 0 et 3 ; 3 → 0, 2, 4 ; 4 → 0, 1, 3, 4 (coins numérotés dans l'ordre `(R,0),(0,R),(-R,R),(-R,0),(0,-R),(R,-R)`).
- Départ : 1 case (terrain forcé en plaine) avec 3 troupes, 2 bois, 2 blé, 0 troupe en réserve.
- Le peuple de chaque joueur est tiré au hasard seedé au lancement (l'écran de lancement ne fait pas de draft).
- Échange entre joueurs : exige des cases voisines (adjacentes) ; l'adversaire répond hors de son tour par `respondTrade` ; une proposition en attente est annulée à la fin du tour du proposant.

## Review Focus

1. Une vue joueur ne doit jamais laisser fuiter le coffre d'un adversaire, ni son remplissage (tests en Task 6).
2. Proposer ou accepter un échange avec des ressources qu'on ne possède pas (coffre inclus) doit être refusé sans modifier l'état (Task 3).
3. Chrono écoulé alors qu'un échange est en attente ou qu'on n'a rien fait : `timeout` termine le tour proprement et annule l'échange (Task 5).
4. Attaquer avec 0 troupe, plus de troupes que sa réserve, ou une case non voisine : refusé sans effet (Task 4).
5. Déclin quand tous les peuples sont pris, ou avec une case de départ inexistante : refusé sans effet (Task 5).

---

### Task 1: Socle du dépôt, types, hasard seedé et plateau

**Files:**
- Create: `package.json`, `tsconfig.base.json`, `.gitignore`, `packages/engine/package.json`, `packages/engine/tsconfig.json`, `packages/engine/src/types.ts`, `packages/engine/src/rng.ts`, `packages/engine/src/board.ts`, `packages/engine/src/index.ts`
- Test: `packages/engine/test/board.test.ts`, `packages/engine/test/rng.test.ts`

**Interfaces:**
- Produces (`types.ts`) :
  - `type Resource = 'wood'|'wheat'|'stone'|'iron'`; `type Terrain = 'forest'|'plain'|'hill'|'mountain'`; `type PlayerId = string`; `type Hex = {q:number; r:number}`; `type Bag = Record<Resource, number>`
  - `type Tile = {hex: Hex; terrain: Terrain; owner: PlayerId|null; troops: number; declined: boolean}`
  - `type Difficulty = 'easy'|'normal'|'fast'|'hardcore'`; `const TURN_SECONDS: Record<Difficulty, number>`
  - `type PlayerState = {id: PlayerId; name: string; isAI: boolean; peopleId: PeopleId; declinedCount: number; reserve: Bag; vault: Bag; troopsInReserve: number; usedDeclineThisTurn: boolean}`
  - `type PeopleId = 'sylvains'|'fermiers'|'nains'|'nomades'|'marchands'|'orques'`
  - `type TradeOffer = {from: PlayerId; to: PlayerId; give: Partial<Bag>; get: Partial<Bag>}`
  - `type GameState = {rng: number; tiles: Tile[]; players: PlayerState[]; round: number; maxRounds: 12; current: number; difficulty: Difficulty; pendingTrade: TradeOffer|null; finished: boolean; log: string[]}`
- Produces (`rng.ts`) : `nextRandom(seed: number): [value: number, nextSeed: number]` (mulberry32, value dans [0,1)), `rollDie(seed: number): [face: 1|2|3|4|5|6, nextSeed: number]`.
- Produces (`board.ts`) : `hexKey(h: Hex): string`, `neighbors(h: Hex): Hex[]` (6 voisins axiaux), `generateBoard(seed: number, playerCount: 2|3|4): {tiles: Tile[]; starts: Hex[]; rng: number}`.

- [ ] **Step 1: Initialiser le dépôt et les outils.** `git init`, `package.json` racine avec `"workspaces": ["packages/*","apps/*"]`, scripts `test` (vitest run) et `build`; `tsconfig.base.json` strict ; `.gitignore` (node_modules, dist). Installer `typescript` et `vitest` en devDependencies racine. Run : `npm install` — Expected : sans erreur.
- [ ] **Step 2: Écrire les tests qui échouent.** `rng.test.ts` : `nextRandom(42)` retourné deux fois donne le même résultat ; `rollDie` ne sort que 1..6 sur 1000 tirages et produit les six faces. `board.test.ts` : `generateBoard(1, 2).tiles.length === 61` ; mêmes seed → mêmes terrains, seed différent → terrains différents ; `neighbors({q:0,r:0})` a 6 éléments distincts ; pour `playerCount` 2, 3, 4 : `starts.length === playerCount`, chaque start est une case existante de terrain `plain` et la distance entre deux starts est ≥ 4 (3 pour 4 joueurs).
- [ ] **Step 3: Run** `npx vitest run packages/engine` — Expected : FAIL (modules absents).
- [ ] **Step 4: Implémenter `types.ts`, `rng.ts`, `board.ts`** comme ci-dessus (rayon 4, départs selon l'appel du plan, terrains équiprobables hors départs).
- [ ] **Step 5: Run** les mêmes tests — Expected : PASS.
- [ ] **Step 6: Commit** `🎉 initialise le dépôt, les types et la génération du plateau`.

### Task 2: Peuples et production

**Files:**
- Create: `packages/engine/src/peoples.ts`, `packages/engine/src/economy.ts`
- Test: `packages/engine/test/production.test.ts`

**Interfaces:**
- Consumes : `Tile`, `PlayerState`, `Bag`, `GameState`.
- Produces (`peoples.ts`) : `type PeopleDef = {id: PeopleId; name: string; produce: Partial<Record<Terrain, number>>; recruitCost: Bag; attackBonus: number; defenseBonus: number; defenseTerrainBonus: Partial<Record<Terrain, number>>; ignoreDefenseOnConquer: Terrain[]; extraTroopCost: Partial<Bag>; bankRate: number; tradeBonus: boolean; jumpExpansion: boolean; maxTroopsPerTile: number|null; attackerLosesNothingOnWin: boolean; zeroProduction: Terrain[]}` et `PEOPLES: Record<PeopleId, PeopleDef>` avec les valeurs du livret (Sylvains forêt ×2 et défense forêt ignorée à la conquête, montagne produit 0 ; Fermiers plaine ×2, recrutement 1 blé seulement, `attackBonus` -1 ; Nains montagne/colline ×2, défenseurs +1 sur ces terrains, troupe +1 fer ; Nomades saut de 2 cases une fois par tour, max 3 troupes par case ; Marchands banque 2 pour 1, +1 ressource au choix par échange accepté, `defenseBonus` -1 ; Orques `attackBonus` +1, gagnant sans perte, troupe +1 blé, `bankRate` 5).
- Produces (`economy.ts`) : `produceFor(state: GameState, playerId: PlayerId): Bag` (cases actives : `produce[terrain] ?? 1` ressources ; cases déclinées : total par ressource divisé par 2, arrondi bas, sans bonus du peuple) ; `addBag(a: Bag, b: Partial<Bag>): Bag` ; `bagTotal(b: Bag): number`.

- [ ] **Step 1: Écrire les tests qui échouent** dans `production.test.ts` : (a) joueur Fermiers avec 2 plaines et 1 forêt → `{wheat:4, wood:1, stone:0, iron:0}` ; (b) Sylvains avec une montagne → fer 0 ; (c) 3 cases déclinées de forêt → bois 1 (floor(3/2)) ; (d) un joueur sans case → sac vide.
- [ ] **Step 2: Run** `npx vitest run packages/engine/test/production.test.ts` — Expected : FAIL.
- [ ] **Step 3: Implémenter `peoples.ts` et `produceFor`/`addBag`/`bagTotal`.**
- [ ] **Step 4: Run** — Expected : PASS.
- [ ] **Step 5: Commit** `✨ ajoute les six peuples et la production de ressources`.

### Task 3: Coffre-fort, recrutement, banque, échanges entre joueurs

**Files:**
- Create: `packages/engine/src/actions.ts`, `packages/engine/src/game.ts` (état initial)
- Test: `packages/engine/test/economy-actions.test.ts`

**Interfaces:**
- Consumes : `PEOPLES`, `produceFor`, `neighbors`, `hexKey`.
- Produces (`actions.ts`) :
  - `type Action = {type:'moveResources'; player: PlayerId; resource: Resource; amount: number} | {type:'recruit'; player: PlayerId; count: number} | {type:'bankTrade'; player: PlayerId; give: Resource; get: Resource} | {type:'proposeTrade'; player: PlayerId; to: PlayerId; give: Partial<Bag>; get: Partial<Bag>} | {type:'respondTrade'; player: PlayerId; accept: boolean; bonusResource?: Resource} | {type:'endTurn'; player: PlayerId} | {type:'timeout'; player: PlayerId}` (les actions des Tasks 4 et 5 s'ajoutent à cette union)
  - `type Result = {ok: true; state: GameState} | {ok: false; error: string}`
  - `applyAction(state: GameState, action: Action): Result` : pure, ne modifie jamais `state`, refuse toute action d'un joueur qui n'est pas `current` (sauf `respondTrade` par le destinataire de l'offre en attente) ou quand `finished`.
- Produces (`game.ts`) : `type PlayerSetup = {id: PlayerId; name: string; isAI: boolean}` ; `newGame(opts: {seed: number; players: PlayerSetup[]; difficulty: Difficulty}): GameState` (départs, peuples tirés au sort sans doublon, ressources et troupes de départ du plan, première production appliquée au joueur 0).
- `moveResources` : `amount > 0` déplace de la réserve vers le coffre, `< 0` du coffre vers la réserve ; refusé si la capacité totale du coffre (6) serait dépassée ou si la source est insuffisante.

- [ ] **Step 1: Écrire les tests qui échouent** : `moveResources` +3 bois puis le coffre contient 3 ; refusé si 7 au total ; refusé si la réserve n'en a pas assez ; `recruit` 1 coûte 1 bois + 1 blé (Fermiers : 1 blé seul ; Orques : 2 blé + 1 bois ; Nains : +1 fer) et ajoute 1 troupe en réserve, refusé si pas assez ; `bankTrade` 4 contre 1 (Marchands 2, Orques 5) ; **les ressources du coffre sont utilisables** pour recruter et échanger ; `proposeTrade` refusé si les deux joueurs n'ont aucune case adjacente ; refusé si le proposant n'a pas les ressources offertes (coffre compris) ; `respondTrade` accept échange atomiquement, et refusé (état inchangé) si le destinataire n'a plus de quoi payer ; Marchands recevant l'accord gagnent `bonusResource` ; une action d'un joueur hors tour est refusée ; l'état d'origine n'est jamais muté (comparer à un clone profond).
- [ ] **Step 2: Run** `npx vitest run packages/engine/test/economy-actions.test.ts` — Expected : FAIL.
- [ ] **Step 3: Implémenter** `newGame` et `applyAction` pour ces actions. Ordre de prélèvement d'une dépense : réserve d'abord, puis coffre.
- [ ] **Step 4: Run** — Expected : PASS.
- [ ] **Step 5: Commit** `✨ ajoute le coffre-fort, le recrutement et les échanges`.

### Task 4: Expansion et combats

**Files:**
- Modify: `packages/engine/src/actions.ts` (union `Action`, `applyAction`)
- Create: `packages/engine/src/combat.ts`
- Test: `packages/engine/test/expansion-combat.test.ts`

**Interfaces:**
- Consumes : `rollDie`, `neighbors`, `PEOPLES`.
- Produces : actions `{type:'expand'; player: PlayerId; to: Hex; troops: number}` (case neutre, adjacente au territoire ; Nomades : jusqu'à distance 2, une seule fois par tour via un champ `jumpUsed` à ajouter à `PlayerState`) et `{type:'attack'; player: PlayerId; target: Hex; troops: number; ironPairs: number}` ; `resolveCombat(args: {attackTotalBase: number; defenseTotalBase: number; rng: number}): {attackerWins: boolean; attackRoll: number; defenseRoll: number; rng: number}` dans `combat.ts`.
- Règles : `expand` exige `troops > défense du terrain` (Sylvains : défense forêt ignorée), retire les troupes de la réserve, la case passe au joueur avec ces troupes, plafond de troupes par case des Nomades (3) respecté. `attack` exige une case tenue par un autre joueur dont une case touche le territoire de l'attaquant, `1 <= troops <= troopsInReserve`, `ironPairs*2 <= fer disponible` (fer dépensé), applique les totaux du plan (bonus de peuple, `defenseTerrainBonus` Nains), les pertes, la prise de case, `attackerLosesNothingOnWin` (Orques), et une case à 0 troupe devient neutre. Les troupes engagées sont prélevées de la réserve.

- [ ] **Step 1: Écrire les tests qui échouent** : expansion sur plaine avec 1 troupe réussit, sur montagne avec 2 troupes refusée (défense 2 → il en faut 3) ; case non adjacente refusée ; Nomades à distance 2 acceptés une fois par tour, pas deux ; `resolveCombat` : égalité donne la victoire au défenseur ; `attack` avec `rng` fixé (choisir un seed dont on connaît les deux jets, le noter dans le test) : le perdant perd les troupes engagées, le gagnant en perd 1, la case change de main avec les troupes restantes (≥ 1) ; l'exemple du livret (4 engagées contre 2 troupes sur colline, jets 3 et 5) donne la victoire du défenseur ; Orques gagnants ne perdent rien ; `ironPairs: 1` ajoute +1 et retire 2 fers ; **refus sans effet** : 0 troupe, plus que la réserve, case non voisine, case neutre (utiliser `expand`), sa propre case.
- [ ] **Step 2: Run** `npx vitest run packages/engine/test/expansion-combat.test.ts` — Expected : FAIL.
- [ ] **Step 3: Implémenter** `resolveCombat` et les deux actions.
- [ ] **Step 4: Run** — Expected : PASS.
- [ ] **Step 5: Commit** `✨ ajoute l'expansion et les combats`.

### Task 5: Déclin, fin de tour, chrono, score

**Files:**
- Modify: `packages/engine/src/actions.ts`
- Create: `packages/engine/src/scoring.ts`
- Test: `packages/engine/test/turn-flow.test.ts`

**Interfaces:**
- Produces : action `{type:'decline'; player: PlayerId; newPeople: PeopleId; startHex: Hex}` ; `endTurn` et `timeout` (même effet : annule `pendingTrade`, passe au joueur suivant, incrémente `round` quand on revient au joueur 0, applique la production du nouveau joueur courant, réinitialise `usedDeclineThisTurn` et `jumpUsed`, et met `finished = true` après le 12e tour du dernier joueur) ; `computeScores(state: GameState): {playerId: PlayerId; score: number; tiles: number}[]` ; `winnerOf(state: GameState): PlayerId` (départage par nombre de cases).
- `decline` : une fois par tour ; toutes les cases du joueur deviennent `declined: true` avec 1 troupe ; `troopsInReserve = 0` ; `declinedCount++` ; nouveau peuple parmi ceux non utilisés par un joueur actif (un peuple décliné redevient libre) ; `startHex` doit être une case neutre ; le nouveau peuple reçoit 1 troupe posée sur cette case (déduite de rien : troupe gratuite). Refus si aucun peuple libre ou `startHex` invalide.

- [ ] **Step 1: Écrire les tests qui échouent** : `endTurn` passe au joueur suivant et lui donne sa production ; 2 joueurs × 12 tours → `finished` et `round` ne dépasse pas 12 ; `timeout` avec un `pendingTrade` l'annule ; `timeout` sans aucune action ne plante pas ; une action après `finished` est refusée ; `decline` conserve les cases, vide la réserve de troupes, garde les ressources, marque `declined` ; deuxième déclin dans le même tour refusé ; déclin refusé si tous les peuples sont pris, ou `startHex` occupé, ou inexistant (état inchangé) ; score : 5 cases + 9 ressources (réserve 5 + coffre 4) + 1 déclin = 5 + 2 + 2 = 9 ; plafond de 3 déclins comptés ; égalité de score → plus de cases gagne.
- [ ] **Step 2: Run** `npx vitest run packages/engine/test/turn-flow.test.ts` — Expected : FAIL.
- [ ] **Step 3: Implémenter** `decline`, la fin de tour/chrono, `computeScores`, `winnerOf`.
- [ ] **Step 4: Run** — Expected : PASS.
- [ ] **Step 5: Commit** `✨ ajoute le déclin, la fin de tour et le score`.

### Task 6: Vues par joueur (coffre invisible)

**Files:**
- Create: `packages/engine/src/view.ts`
- Test: `packages/engine/test/view.test.ts`

**Interfaces:**
- Produces : `type PlayerView = Omit<PlayerState,'vault'> & {vault?: Bag}` (le champ `vault` n'existe que pour le joueur concerné) ; `type GameView = Omit<GameState,'players'|'rng'> & {players: PlayerView[]; me: PlayerId}` ; `viewFor(state: GameState, playerId: PlayerId): GameView` (retire `rng`, retire `vault` des autres joueurs, laisse la réserve visible et le log ; le `pendingTrade` n'est montré qu'à ses deux parties).

- [ ] **Step 1: Écrire les tests qui échouent** : dans `viewFor(state, 'a')`, `players.find(b).vault` est `undefined` et `JSON.stringify(view)` ne contient pas le nombre exact de ressources du coffre de b (construire un état où le coffre de b contient `{iron: 5}` et vérifier qu'aucune clé ne le révèle, y compris via `log`) ; `rng` absent de la vue ; la vue de 'a' contient son propre coffre ; le total visible d'un joueur ne change pas quand il déplace des ressources vers son coffre, hormis la baisse de sa réserve visible (le coffre ne laisse aucune trace dans la vue d'un autre) ; un tiers ne voit pas le `pendingTrade`. **Les entrées de `log` ne doivent jamais citer le contenu du coffre** (test : après `moveResources`, le log ne contient pas de nombre de ressources déplacées vers le coffre).
- [ ] **Step 2: Run** `npx vitest run packages/engine/test/view.test.ts` — Expected : FAIL.
- [ ] **Step 3: Implémenter `viewFor`** ; corriger au besoin `applyAction` pour qu'aucune ligne de log ne trahisse le coffre.
- [ ] **Step 4: Run** — Expected : PASS.
- [ ] **Step 5: Commit** `🔒 ajoute les vues par joueur qui cachent le coffre-fort`.

### Task 7: IA simple et partie complète simulée

**Files:**
- Create: `packages/engine/src/ai.ts`
- Modify: `packages/engine/src/index.ts` (exporter l'API publique : `newGame`, `applyAction`, `viewFor`, `chooseActions`, `computeScores`, `winnerOf`, `PEOPLES`, `TURN_SECONDS`, tous les types)
- Test: `packages/engine/test/ai.test.ts`

**Interfaces:**
- Consumes : `GameView` (l'IA ne voit jamais l'état complet).
- Produces : `chooseActions(view: GameView, rng: number): {actions: Action[]; rng: number}` : renvoie la suite d'actions du tour de l'IA, terminée par `endTurn`. Comportement : recruter autant que possible, prendre les cases neutres abordables (priorité à la plus riche pour son peuple), attaquer un voisin si total espéré > total adverse estimé, ne jamais proposer d'échange. `answerTrade(view: GameView): Action` : accepte si elle reçoit au moins autant de ressources qu'elle en donne et possède de quoi payer, sinon refuse.

- [ ] **Step 1: Écrire les tests qui échouent** : (a) toutes les actions de `chooseActions` sont acceptées par `applyAction` (rejouer sur l'état réel) ; (b) simulation : 3 parties seedées (2, 3 et 4 IA) jouées jusqu'à `finished` sans aucune action refusée et en moins de 2 000 actions ; (c) deux exécutions de la même simulation donnent le même classement ; (d) `answerTrade` refuse une offre qu'elle ne peut pas payer.
- [ ] **Step 2: Run** `npx vitest run packages/engine/test/ai.test.ts` — Expected : FAIL.
- [ ] **Step 3: Implémenter `chooseActions` et `answerTrade`**, puis exporter l'API.
- [ ] **Step 4: Run** `npm test` — Expected : tous les tests du moteur PASS.
- [ ] **Step 5: Commit** `✨ ajoute les IA et une simulation de parties complètes`.

### Task 8: Application web — lancement et plateau

**Files:**
- Create: `apps/web/package.json`, `apps/web/index.html`, `apps/web/vite.config.ts`, `apps/web/src/main.ts`, `apps/web/src/setup.ts`, `apps/web/src/boardView.ts`, `apps/web/src/style.css`
- Test: `apps/web/test/boardView.test.ts` (Vitest, environnement jsdom)

**Interfaces:**
- Consumes : API de `@boardgame/engine` (nom du paquet à fixer dans `packages/engine/package.json`).
- Produces : `hexToPixel(h: Hex, size: number): {x: number; y: number}` ; `renderBoard(svg: SVGSVGElement, view: GameView, onHexClick: (h: Hex) => void): void` (hexagones colorés par terrain, liseré à la couleur du propriétaire, nombre de troupes au centre, case déclinée en grisé) ; écran de lancement `showSetup(root: HTMLElement, onStart: (cfg: {name: string; aiCount: 1|2|3; difficulty: Difficulty; seed: number}) => void): void`. Style basique : couleurs plates, aucune animation. L'adresse d'un futur serveur n'est pas nécessaire ici.

- [ ] **Step 1: Écrire les tests qui échouent** : `hexToPixel({q:0,r:0}, 10)` = `{x:0,y:0}` et deux voisins sont à distance `size*√3` ; `renderBoard` sur une vue de 2 joueurs produit 61 `<polygon>`, les cases d'un propriétaire ont son attribut `data-owner`, un clic sur un polygone appelle `onHexClick` avec le bon `Hex` ; `showSetup` appelle `onStart` avec la difficulté et le nombre d'IA choisis (simuler les changements des contrôles) et propose exactement les 4 niveaux `easy|normal|fast|hardcore`.
- [ ] **Step 2: Run** `npx vitest run apps/web` — Expected : FAIL.
- [ ] **Step 3: Implémenter** ces trois éléments et `main.ts` qui affiche le lancement puis le plateau d'une partie créée avec `newGame`.
- [ ] **Step 4: Run** `npx vitest run apps/web` — Expected : PASS ; puis `npm run dev -w apps/web` et vérifier dans le navigateur que le plateau s'affiche.
- [ ] **Step 5: Commit** `✨ ajoute l'écran de lancement et le plateau SVG`.

### Task 9: Application web — jouer un tour (actions, chrono, IA, échanges)

**Files:**
- Create: `apps/web/src/controller.ts`, `apps/web/src/hud.ts`, `apps/web/src/timer.ts`, `apps/web/src/trade.ts`
- Modify: `apps/web/src/main.ts`, `apps/web/src/style.css`
- Test: `apps/web/test/controller.test.ts`, `apps/web/test/timer.test.ts`

**Interfaces:**
- Consumes : `applyAction`, `viewFor`, `chooseActions`, `answerTrade`, `TURN_SECONDS`.
- Produces : `class GameController` avec `constructor(state: GameState, humanId: PlayerId)`, `dispatch(action: Action): string|null` (retourne le message d'erreur ou `null`), `get view(): GameView` (vue de l'humain), `subscribe(fn: () => void): void` ; après chaque `endTurn`/`timeout` d'un tour humain, le contrôleur enchaîne les tours des IA (avec `answerTrade` quand un humain leur propose un échange) jusqu'à ce que ce soit de nouveau à l'humain ou que la partie soit finie. `createTurnTimer(seconds: number, onTick: (left: number) => void, onExpire: () => void, clock?: {now(): number}): {start(): void; stop(): void}` (le chrono est piloté par un horodatage injectable pour être testable).
- HUD : ressources visibles + coffre de l'humain (avec boutons de déplacement), peuple et pouvoir, compteur de troupes, boutons Recruter / Banque / Échanger / Décliner / Fin de tour, sélection d'une case → choix du nombre de troupes → expansion ou attaque, chrono décroissant, journal des événements, écran de fin avec classement.

- [ ] **Step 1: Écrire les tests qui échouent** : `controller.test.ts` : une partie 1 humain + 1 IA, après `dispatch(endTurn)` de l'humain, c'est de nouveau à l'humain et le `round` a avancé ; une action refusée renvoie un message non vide et ne change pas la vue ; la vue exposée ne contient jamais le coffre de l'IA ; la partie atteint `finished` après 12 tours joués en boucle (`endTurn` répété) ; une offre d'échange de l'humain à l'IA est traitée sans erreur. `timer.test.ts` : avec une horloge simulée, `onExpire` n'est appelé qu'une fois à 0, `onTick` reçoit les secondes restantes décroissantes, `stop()` empêche l'appel de `onExpire` ; à l'expiration le contrôleur reçoit `timeout`.
- [ ] **Step 2: Run** `npx vitest run apps/web` — Expected : FAIL.
- [ ] **Step 3: Implémenter** contrôleur, chrono, HUD et panneau d'échange, et les brancher dans `main.ts`. Le HUD n'implémente aucune règle : il appelle `dispatch` et affiche les erreurs.
- [ ] **Step 4: Run** `npm test` — Expected : tout PASS.
- [ ] **Step 5: Vérification manuelle** : `npm run dev -w apps/web`, jouer une partie complète en niveau « easy » contre 1 IA : produire, recruter, prendre une case, attaquer, échanger, mettre un peuple en déclin, laisser le chrono expirer une fois, atteindre l'écran de fin. Noter tout écart dans `docs/poc-notes.md`.
- [ ] **Step 6: Commit** `✨ rend un tour jouable avec chrono, IA et échanges`.

### Task 10: Lancement local et documentation

**Files:**
- Create: `README.md`
- Modify: `package.json` (scripts `dev`, `build`, `test`)

- [ ] **Step 1:** Écrire un `README.md` court : prérequis, `npm install`, `npm run dev`, `npm test`, structure du dépôt (moteur / web), et la note « le serveur et les salles en ligne viennent dans le plan suivant ; l'adresse du serveur devra être configurable ».
- [ ] **Step 2: Run** `npm run build` puis `npm test` — Expected : build sans erreur, tous les tests PASS.
- [ ] **Step 3: Commit** `📝 ajoute le README et les scripts de lancement`.

---

## Self-review (fait)

- Couverture du spec pour le POC : plateau, ressources, tour, combats, échanges, déclin, score, six peuples, coffre et vues par joueur, chrono, solo avec 1 à 3 IA. Hors périmètre de ce plan : serveur, salles, lien d'invitation, remplacement par IA d'un joueur absent (plan en ligne).
- Écart assumé avec le livret : actions du tour dans n'importe quel ordre (voir « Appels du plan »).
- Cohérence : `Action`, `Result`, `GameState`, `GameView`, `PlayerSetup` sont définis en Tasks 1, 3 et 6 et utilisés tels quels après ; `PlayerState.jumpUsed` est ajouté en Task 4 et réinitialisé en Task 5.
