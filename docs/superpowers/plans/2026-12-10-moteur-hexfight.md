# Moteur HexFight — plan d'implémentation (étape 2)

> **Pour les agents :** sous-compétence obligatoire : superpowers:executing-plans (ou subagent-driven-development) pour exécuter ce plan tâche par tâche. Les étapes utilisent des cases `- [ ]`.

**Objectif :** un moteur de règles pur pour HexFight (jeu de cartes, 2 à 4 joueurs, chacun pour soi), avec les 6 decks imposés, les pouvoirs de héros, les vues cachées et une IA, jouable de bout en bout par des IA en test. Aucune interface (étape 3).

**Architecture :** nouveau paquet `packages/hexfight`, mêmes conventions que `packages/engine` : état sérialisable, `applyAction` pur (travaille sur un `structuredClone`), hasard à graine stocké dans l'état, `viewFor` pour cacher mains/decks/hasard, `stateFromView` pour valider des actions côté IA/UI. Cartes, effets, decks et pouvoirs sont des **données** ; tous les chiffres de règles sont dans `config.ts`.

**Stack :** TypeScript strict, Vitest, dépendance `@boardgame/shared` (`PeopleId`, `PEOPLE_IDS`, `nextRandom`, `drawOffers`).

**Spec :** `docs/superpowers/specs/2026-12-10-hexfight-design.md`

## Contraintes globales

- Moteur pur : aucun DOM, aucun réseau, aucune dépendance externe hors `@boardgame/shared`. Aucune écriture dans `packages/engine`.
- `applyAction(state, action)` ne modifie jamais `state` ; renvoie `{ ok: true; state } | { ok: false; error: string }` (messages d'erreur en français).
- Tous les chiffres de règles viennent de `config.ts` (aucun nombre magique ailleurs).
- Les 169 tests existants continuent de passer ; chaque tâche termine par `npx vitest run` vert et `npx tsc --noEmit -p packages/hexfight`.
- Commits : gitmoji sans préfixe conventionnel, terminés par `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Constantes (`config.ts`)

`HERO_HP = 30`, `MAX_MANA = 10`, `START_HAND = 3`, `MAX_HAND = 7`, `MAX_BOARD = 5`, `DECK_SIZE = 20`, `MAX_ROUNDS = 20`, `HERO_POWER_COST = 2`, `FATIGUE_DAMAGE = 1`, `STEP_SECONDS = { play: 20, combat: 10 }`.

## Modèle de données (`types.ts`)

```ts
type PlayerId = string;
type Keyword = 'taunt' | 'charge';
type Target = { kind: 'hero'; player: PlayerId } | { kind: 'minion'; uid: number };
type Effect =
  | { kind: 'damage'; amount: number; target: 'enemyAny' | 'allEnemyMinions' }   // enemyAny : héros ou serviteur d'un adversaire vivant
  | { kind: 'heal'; amount: number; target: 'friendlyAny' }                      // son héros ou un de ses serviteurs
  | { kind: 'buff'; attack: number; health: number; target: 'friendlyMinion' }
  | { kind: 'draw'; amount: number }
  | { kind: 'armor'; amount: number }
  | { kind: 'summon'; cardId: string; count: number };
type CardDef = {
  id: string; name: string; cost: number; peopleId: PeopleId | null;   // null = carte commune
  type: 'minion' | 'spell'; attack?: number; health?: number; keywords?: Keyword[];
  battlecry?: Effect;   // serviteurs
  effect?: Effect;      // sorts
  token?: boolean;      // jamais dans un deck
};
type Minion = { uid: number; cardId: string; attack: number; health: number; maxHealth: number; keywords: Keyword[]; exhausted: boolean; attacked: boolean; bonusAttack: number };
type PlayerState = { id: PlayerId; name: string; isAI: boolean; peopleId: PeopleId; hp: number; armor: number; mana: number; maxMana: number; deck: string[]; hand: string[]; board: Minion[]; heroPowerUsed: boolean; alive: boolean };
type Phase = 'draft' | 'play' | 'combat';
type GameState = { rng: number; players: PlayerState[]; current: number; round: number; phase: Phase; draft: { offers: PeopleId[]; taken: PeopleId[] } | null; nextUid: number; finished: boolean; winner: PlayerId | null; log: string[] };
type Action =
  | { type: 'choosePeople'; player: PlayerId; peopleId: PeopleId }
  | { type: 'playCard'; player: PlayerId; handIndex: number; target?: Target }
  | { type: 'heroPower'; player: PlayerId; target?: Target; handIndex?: number }
  | { type: 'attack'; player: PlayerId; attacker: number; target: Target }   // attacker = uid du serviteur
  | { type: 'nextStep'; player: PlayerId }
  | { type: 'timeout'; player: PlayerId };
```

`Minion.attack` est l'attaque permanente ; l'attaque effective est `attack + bonusAttack` (`bonusAttack` retombe à 0 en fin de tour du propriétaire).

## Règles précises à implémenter

- **Début de partie** : decks mélangés avec le hasard de l'état (Fisher-Yates avec `nextRandom`), main de `START_HAND` cartes, `maxMana = 0`, `armor = 0`, `hp = HERO_HP`. Le joueur 0 commence à la phase `play` après la pioche de son premier tour.
- **Début de tour d'un joueur vivant** : `maxMana = min(MAX_MANA, maxMana + 1)`, `mana = maxMana`, tous ses serviteurs `exhausted = false`, `attacked = false`, `heroPowerUsed = false`, puis pioche 1. Pioche : deck vide → le héros perd `FATIGUE_DAMAGE` (l'armure ne s'applique pas) ; main pleine (`MAX_HAND`) → la carte piochée est détruite. Phase = `play`.
- **Ordre de tour** : par siège, en sautant les joueurs éliminés. `round` augmente quand on repasse par le premier siège vivant. Fin de partie quand il ne reste qu'un joueur vivant (`winner` = ce joueur), ou quand `round > MAX_ROUNDS` : gagnant = plus de points de vie, puis plus de serviteurs, puis plus petit numéro de siège (choix assumé, journalisé).
- **Étapes** : `play` → `combat` (`nextStep`) → tour suivant (`nextStep`). `timeout` fait la même chose que `nextStep` pour le joueur courant (aucune action forcée). En phase `draft`, `timeout` choisit `offers[0]`.
- **Fin de tour** : `bonusAttack` remis à 0 pour les serviteurs du joueur sortant.
- **Jouer une carte** (`play`, hors draft, joueur courant, `mana >= cost`, `handIndex` valide) : serviteur → ajouté au plateau (refusé si `MAX_BOARD`), `exhausted = !keywords.includes('charge')`, puis son cri de guerre. Sort → effet. Un effet ciblé (`enemyAny`, `friendlyAny`, `friendlyMinion`) exige `target` valide ; pour un **cri de guerre**, le ciblage n'est exigé que si au moins une cible valide existe (sinon il est ignoré). Un sort ciblé sans cible valide est injouable. Les invocations dépassant `MAX_BOARD` sont tronquées. La carte quitte la main et le mana est payé avant l'effet.
- **Pouvoir de héros** (`play`, `mana >= HERO_POWER_COST`, une fois par tour) : voir tableau ; coût payé, `heroPowerUsed = true`.
- **Attaque** (`combat`, joueur courant) : l'attaquant doit exister, ne pas être `exhausted` ni `attacked`, avoir une attaque effective > 0. La cible doit être un héros ou serviteur d'un joueur vivant **autre que soi**. **Provocation** : si le joueur ciblé possède au moins un serviteur `taunt`, la cible doit être l'un d'eux. Serviteur contre serviteur : les deux subissent les dégâts de l'autre (riposte). Serviteur contre héros : pas de riposte ; l'armure absorbe d'abord. L'attaquant passe `attacked = true`. Après chaque effet ou attaque : retrait des serviteurs à 0 point de vie ou moins, puis élimination des héros à 0 ou moins (`alive = false`, main, deck et plateau vidés), puis test de fin de partie. Si le joueur éliminé est le joueur courant (fatigue), le tour passe au suivant.
- **Effets** : `heal` plafonné à `HERO_HP` pour un héros et à `maxHealth` pour un serviteur ; `buff` ajoute à `attack`, `health` et `maxHealth` ; `armor` s'ajoute à l'armure ; `damage` `allEnemyMinions` touche les serviteurs de tous les adversaires vivants ; `draw` utilise la pioche du début de tour (fatigue et main pleine comprises).
- **Draft** : identique à SmallCatan : `newGame({ draft: true })` démarre en phase `draft`, offres de 3 peuples pour le joueur 0 via `drawOffers`, chaque `choosePeople` passe au suivant avec une nouvelle offre ; après le dernier choix, decks construits et début du premier tour. Un peuple déjà pris est refusé. Sans `draft`, les peuples sont ceux fournis, sinon distribués dans l'ordre de `PEOPLE_IDS`.

### Pouvoirs de héros (`heroPowers.ts`, données + résolveur)

| Peuple | `needs` | Effet |
|---|---|---|
| orques | `friendlyMinion` | cible : `bonusAttack += 1` |
| fermiers | `friendlyAny` | soigne 2 |
| nains | `none` | `armor += 2` |
| nomades | `friendlyMinion` | cible : `exhausted = false` (doit être `exhausted`) |
| marchands | `handCard` | défausse `handIndex`, pioche 1 |
| sylvains | `none` | invoque un `rejeton` (refusé si plateau plein) |

## Cartes (`cards.ts`)

**Cartes communes** (`peopleId: null`) : `recrue` 1 mana 1/2 ; `eclaireur` 2 mana 2/2 ; `sentinelle` 2 mana 1/3 taunt ; `soldat` 3 mana 3/3 ; `cavalier` 4 mana 4/2 charge ; `rempart` 4 mana 2/6 taunt ; `capitaine` 5 mana 5/4 ; `colosse` 6 mana 6/7 ; `geant` 7 mana 8/8 ; sorts : `eclair` 2 mana, 3 dégâts `enemyAny` ; `bandage` 1 mana, soin 3 ; `inspiration` 3 mana, pioche 2 ; `renfort` 2 mana, buff +2/+2.

**Cartes signature** (3 par peuple, une exemplaire chacune dans le deck) :

| Peuple | Carte | Coût | Détail |
|---|---|---|---|
| orques | `berserker` | 3 | 3/2 charge |
| orques | `hurlement` | 2 | sort : buff +3/+0 |
| orques | `seigneur-orque` | 6 | 6/5, cri de guerre : 2 dégâts `enemyAny` |
| fermiers | `epouvantail` | 2 | 1/4 taunt |
| fermiers | `moisson` | 3 | sort : soin 5 |
| fermiers | `fermier-geant` | 5 | 4/7, cri de guerre : soin 3 |
| nains | `forgeron` | 3 | 2/4, cri de guerre : armure 2 |
| nains | `garde-de-pierre` | 5 | 4/6 taunt |
| nains | `eboulement` | 4 | sort : 3 dégâts `allEnemyMinions` |
| nomades | `cavalier-des-dunes` | 2 | 2/1 charge |
| nomades | `chamane` | 3 | 3/2, cri de guerre : pioche 1 |
| nomades | `mirage` | 1 | sort : pioche 1 |
| marchands | `colporteur` | 2 | 2/2, cri de guerre : pioche 1 |
| marchands | `negociant` | 4 | 3/4, cri de guerre : pioche 1 |
| marchands | `lingot` | 1 | sort : pioche 1 |
| sylvains | `dryade` | 2 | 1/3, cri de guerre : invoque 1 `rejeton` |
| sylvains | `ent` | 5 | 4/6 taunt |
| sylvains | `floraison` | 3 | sort : invoque 2 `rejeton` |

**Jeton** : `rejeton` 0 mana 1/1, `token: true`.

**Deck imposé** (`PEOPLE_DECKS: Record<PeopleId, string[]>`, 20 cartes, identique pour le socle commun) : socle de 17 cartes communes = `recrue`×2, `eclaireur`×2, `sentinelle`, `soldat`×2, `cavalier`, `rempart`, `capitaine`, `colosse`, `geant`, `eclair`×2, `bandage`, `inspiration`, `renfort` ; plus les 3 cartes signature du peuple. L'identité d'un deck vient donc de son pouvoir et de ses signatures ; l'ajustement d'équilibrage se fera en modifiant ces données (hors périmètre).

## Fichiers

`packages/hexfight/` : `package.json` (`@boardgame/hexfight`, dépendance `@boardgame/shared`), `tsconfig.json`, `src/{config,types,cards,heroPowers,game,draft,turn,effects,actions,view,fromView,options,ai,index}.ts`, `test/*.test.ts`. Ajouter `packages/hexfight` aux `include` si nécessaire (le `vitest.config.ts` racine couvre déjà `packages/*/test`). `npm install` pour lier le workspace.

---

### Tâche 1 : paquet, constantes, types, cartes et decks

**Fichiers :** créer `package.json`, `tsconfig.json`, `src/config.ts`, `src/types.ts`, `src/cards.ts`, `src/heroPowers.ts`, `src/index.ts` ; test `test/cards.test.ts`.

**Interfaces :**
- Produit : les constantes et types ci-dessus ; `CARDS: Record<string, CardDef>` ; `PEOPLE_DECKS: Record<PeopleId, string[]>` ; `HERO_POWERS: Record<PeopleId, { name: string; needs: 'none'|'friendlyMinion'|'friendlyAny'|'handCard'; description: string }>` ; `buildDeck(peopleId: PeopleId): string[]` (copie du deck).
- Consomme : `PeopleId`, `PEOPLE_IDS` de `@boardgame/shared`.

- [ ] **Étape 1 : écrire `cards.test.ts`** (doit échouer) : chaque deck a exactement `DECK_SIZE` cartes ; tous les ids de deck existent dans `CARDS` et aucun n'est un jeton ; chaque deck contient exactement 3 cartes dont `peopleId` est le sien et 17 communes ; aucun coût > `MAX_MANA` ; chaque serviteur a `attack`/`health` > 0 (jeton compris) et chaque sort a un `effect` ; chaque `summon` référence une carte `token` existante ; `HERO_POWERS` couvre les 6 peuples ; `buildDeck` renvoie une copie (modifier le résultat ne change pas `PEOPLE_DECKS`).
- [ ] **Étape 2 : lancer** `npx vitest run packages/hexfight` — attendu : échec (module introuvable).
- [ ] **Étape 3 : implémenter** `package.json`, `tsconfig.json` (modèle de `packages/shared`), `config.ts`, `types.ts`, `cards.ts` (données du tableau ci-dessus), `heroPowers.ts` (données seulement ici), `index.ts` ; `npm install`.
- [ ] **Étape 4 : vérifier** `npx vitest run` vert, `npx tsc --noEmit -p packages/hexfight`.
- [ ] **Étape 5 : commit** `✨ ajoute le paquet HexFight : constantes, cartes et decks imposés`.

---

### Tâche 2 : création de partie, draft et vues

**Fichiers :** créer `src/game.ts`, `src/draft.ts`, `src/view.ts`, `src/fromView.ts` ; tests `test/game.test.ts`, `test/view.test.ts`.

**Interfaces :**
- Produit :
  - `newGame(opts: { seed: number; players: { id: PlayerId; name: string; isAI: boolean; peopleId?: PeopleId }[]; draft?: boolean }): GameState` (2 à 4 joueurs, sinon exception)
  - `choosePeople(state, action): Result` (exporté pour `applyAction` ; interne)
  - `type PlayerView = Omit<PlayerState, 'deck' | 'hand'> & { handSize: number; deckSize: number; hand: string[] | null }` ; `type GameView = Omit<GameState, 'rng' | 'players' | 'draft'> & { players: PlayerView[]; me: PlayerId; draft: { offers: PeopleId[]; taken: PeopleId[] } | null }`
  - `viewFor(state: GameState, me: PlayerId): GameView` : `hand` rempli uniquement pour `me` (sinon `null`) ; `deck`, `rng` absents ; `draft.offers` présent seulement quand c'est à `me` de choisir (sinon tableau vide) ; `log` conservé.
  - `stateFromView(view: GameView): GameState` : mains et decks inconnus remplis de `'?'` (autant que `handSize`/`deckSize`), `rng = 0`. Sert à valider la légalité, pas à prédire les tirages.
- Consomme : Tâche 1 ; `drawOffers`, `nextRandom` de `@boardgame/shared`.

- [ ] **Étape 1 : écrire les tests** :
  - `newGame` : `seed` identique → états identiques ; 2/3/4 joueurs acceptés, 1 et 5 refusés ; sans draft : decks mélangés (même contenu que `PEOPLE_DECKS`, ordre différent selon la graine), main de 3, `hp = 30`, joueur 0 en phase `play` avec `maxMana = 1`, `mana = 1`, main de 4 (pioche du tour) ; avec `draft: true` : phase `draft`, 3 offres distinctes pour le joueur 0, aucune main.
  - Draft complet à 4 joueurs : un peuple déjà pris est refusé (`ok: false`) ; chaque joueur finit avec un peuple distinct ; ensuite phase `play`, decks et mains construits. (`applyAction` n'existe qu'à la tâche 4 : ce test est écrit dans `game.test.ts` mais importe `choosePeople` directement.)
  - `viewFor` : la main de `me` visible, celle des autres `null` avec `handSize` correct ; aucune clé `deck` ni `rng` dans `JSON.stringify(view)` ; les offres de draft ne sont visibles que pour le joueur qui choisit ; `stateFromView(viewFor(s, 'a'))` a pour chaque joueur `hand.length`/`deck.length` égaux à l'original et la vraie main pour `a`.
- [ ] **Étape 2 : lancer** les tests — attendu : échec.
- [ ] **Étape 3 : implémenter** `game.ts` (création, mélange Fisher-Yates avec `nextRandom`, début du premier tour via une fonction `startTurn(state)` **exportée depuis `turn.ts`** — la créer ici en version minimale : maxMana, mana, flags, pioche ; les cas de fatigue et d'élimination sont complétés en tâche 3), `draft.ts`, `view.ts`, `fromView.ts`.
- [ ] **Étape 4 : vérifier** `npx vitest run` vert ; `npx tsc --noEmit -p packages/hexfight`.
- [ ] **Étape 5 : commit** `✨ HexFight : création de partie, choix du peuple et vues cachées`.

---

### Tâche 3 : tour, pioche, élimination et fin de partie

**Fichiers :** compléter `src/turn.ts` ; créer `src/effects.ts` (primitives : `drawCard`, `damageHero`, `healTarget`, `removeDead`, `checkEnd`) ; test `test/turn.test.ts`.

**Interfaces :**
- Produit :
  - `startTurn(state: GameState): void` (mute le clone), `nextStep(state, action): Result`, `timeout(state, action): Result`
  - `drawCard(state: GameState, player: PlayerState): void` ; `damageHero(player: PlayerState, amount: number, ignoreArmor?: boolean): void`
  - `removeDead(state: GameState): void` (serviteurs et héros morts, puis `checkEnd`) ; `checkEnd(state): void`
  - `winnerOf(state: GameState): PlayerId | null`
- Consomme : Tâches 1 et 2.

- [ ] **Étape 1 : écrire `turn.test.ts`** (états construits à la main avec un helper `mkState(n)` dans `test/helpers.ts`) : mana +1 par tour jusqu'à 10 puis plafonné ; pioche de début de tour ; main pleine → carte détruite (main reste à 7) ; deck vide → héros −1 sans armure, cumul non croissant ; fatigue mortelle → joueur éliminé et tour passe au suivant ; `nextStep` play→combat→joueur suivant, `bonusAttack` remis à 0 en fin de tour ; ordre de tour saute les éliminés à 4 joueurs et `round` n'augmente qu'au retour au premier siège vivant ; il ne reste qu'un joueur vivant → `finished`, `winner` ; `round > MAX_ROUNDS` → gagnant au plus de points de vie, puis plus de serviteurs, puis plus petit siège ; `timeout` en `play` va à `combat`, en `combat` finit le tour, en `draft` choisit `offers[0]` ; une action d'un joueur qui n'est pas le courant est refusée ; aucune action après `finished`.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter** (voir règles précises ci-dessus).
- [ ] **Étape 4 : vérifier** `npx vitest run` vert ; `tsc`.
- [ ] **Étape 5 : commit** `✨ HexFight : déroulement du tour, pioche, élimination et fin de partie`.

---

### Tâche 4 : cartes jouées, pouvoirs de héros, attaques et `applyAction`

**Fichiers :** compléter `src/effects.ts` (`applyEffect`), `src/heroPowers.ts` (`useHeroPower`), créer `src/actions.ts`, `src/options.ts` ; tests `test/play.test.ts`, `test/heropower.test.ts`, `test/combat.test.ts`, `test/check.test.ts`.

**Interfaces :**
- Produit :
  - `applyAction(state: GameState, action: Action): { ok: true; state: GameState } | { ok: false; error: string }` : valide le joueur courant, la phase (`choosePeople` seulement en `draft` ; `playCard`/`heroPower` seulement en `play` ; `attack` seulement en `combat` ; `nextStep`/`timeout` selon tâche 3) puis délègue.
  - `applyEffect(state, owner: PlayerState, effect: Effect, target?: Target): string | null` (renvoie un message d'erreur de cible ou `null`)
  - `useHeroPower(state, player: PlayerState, action): string | null`
  - `checkAction(view: GameView, action: Action): string | null` : `null` si légale, sinon la raison (via `stateFromView` + `applyAction` sur un clone)
  - `attackTargets(view: GameView, attackerUid: number): Target[]` : cibles légales (Provocation respectée) pour un serviteur du joueur `view.me`
- Consomme : Tâches 1 à 3.

- [ ] **Étape 1 : écrire les tests** (états construits via `mkState`) :
  - `play.test.ts` : serviteur posé `exhausted` (sauf charge) ; mana insuffisant refusé ; plateau plein refusé ; main hors bornes refusé ; cri de guerre `damage enemyAny` exige une cible, refusée si elle est alliée ; cri de guerre `buff` sans serviteur allié est ignoré sans erreur ; sort `buff` sans cible valide refusé ; `heal` plafonné ; `damage allEnemyMinions` touche tous les adversaires vivants mais pas les serviteurs alliés ; `summon` tronqué à `MAX_BOARD` ; `draw` avec deck vide inflige la fatigue ; jouer hors de son tour ou hors phase `play` refusé.
  - `heropower.test.ts` : un test par peuple (effets du tableau), refus si mana < 2, refus du deuxième usage dans le même tour, `nomades` refusé sur un serviteur non épuisé, `marchands` refusé sans `handIndex` valide, `sylvains` refusé plateau plein, `bonusAttack` d'orques disparaît à la fin du tour.
  - `combat.test.ts` : serviteur contre serviteur → riposte des deux côtés et retrait des morts ; contre héros → pas de riposte, l'armure absorbe avant la vie ; Provocation : cible hors provocation refusée, la provocation elle-même acceptée, les autres adversaires sans provocation restent attaquables ; attaque d'un serviteur `exhausted` ou déjà ayant attaqué refusée ; attaquer son propre héros/serviteur ou un joueur éliminé refusé ; attaque d'un serviteur à 0 attaque refusée ; un héros tombé à 0 est éliminé (plateau et main vidés) et, à 2 joueurs, la partie se termine avec le bon vainqueur ; à 3 joueurs la partie continue ; `applyAction` ne mute pas l'état d'entrée (comparaison avant/après par `structuredClone`).
  - `check.test.ts` : `checkAction` sur une vue `viewFor` renvoie `null` pour une action légale et un message pour une action illégale sans modifier la vue ; `attackTargets` n'inclut que les provocations quand l'adversaire en a, jamais ses propres unités.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter** `applyEffect` (tous les `kind`), `useHeroPower`, `applyAction`, `checkAction`, `attackTargets`.
- [ ] **Étape 4 : vérifier** `npx vitest run` vert ; `tsc`.
- [ ] **Étape 5 : commit** `✨ HexFight : cartes, pouvoirs de héros, combat et applyAction`.

---

### Tâche 5 : IA, parties complètes et export

**Fichiers :** créer `src/ai.ts`, finaliser `src/index.ts` (exporte tout) ; tests `test/ai.test.ts`, `test/simulation.test.ts` ; `README.md` (section HexFight du moteur).

**Interfaces :**
- Produit : `chooseAction(view: GameView): Action` : une action à la fois pour `view.me` ; en `draft` : `choosePeople` du premier élément de `offers` ; en `play` : jouer la carte la plus chère jouable (cible : adversaire vivant le plus faible en points de vie pour `enemyAny`, serviteur allié le plus fort pour `buff`, soi pour `heal` du héros), puis le pouvoir de héros s'il est utilisable (cible simple : serviteur allié le plus fort, héros allié le plus blessé, première carte de main la moins chère pour marchands), sinon `nextStep` ; en `combat` : pour chaque serviteur prêt, viser une provocation s'il y en a, sinon un serviteur adverse qu'il tue sans mourir, sinon le héros adverse le plus faible, puis `nextStep` quand plus rien à faire. Toute action renvoyée doit passer `checkAction` (sinon repli sur `nextStep`).
- Consomme : Tâches 1 à 4.

- [ ] **Étape 1 : écrire les tests** : `ai.test.ts` : en draft choisit `offers[0]` ; en phase `play` avec une carte jouable renvoie un `playCard` valide ; sans mana renvoie `nextStep` ; en `combat` avec une provocation adverse attaque la provocation ; toute action renvoyée passe `checkAction` sur 20 états de parties jouées. `simulation.test.ts` : pour 2, 3 et 4 joueurs et plusieurs graines (au moins 20 parties au total), une boucle `while (!state.finished)` où le joueur courant joue `chooseAction(viewFor(state, id))` jusqu'à la fin, avec une borne de sécurité (par exemple 20 000 actions) : chaque partie se termine, aucune action n'est refusée, `winner` est un joueur existant, les points de vie des vivants sont > 0, deux exécutions de même graine donnent le même journal final, et la somme `hand.length + deck.length + board` ne dépasse jamais les bornes (`MAX_HAND`, `MAX_BOARD`).
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter** `ai.ts` et `index.ts` ; si une simulation révèle un bug du moteur, corriger la cause dans le module concerné avec un test dédié.
- [ ] **Étape 4 : vérifier** `npx vitest run` (tout vert), `npx tsc --noEmit -p packages/hexfight`, `npm run build`.
- [ ] **Étape 5 : documentation** : `README.md` : décrire `packages/hexfight` (périmètre, API publique, où régler les constantes d'équilibrage).
- [ ] **Étape 6 : commit** `✨ HexFight : IA et parties complètes simulées`.

## Points de vigilance (Review Focus)

- Élimination en pleine phase (par fatigue au début du tour ou par attaque) : le tour passe correctement, la partie s'arrête dès qu'il ne reste qu'un joueur vivant, jamais d'action acceptée ensuite.
- À 3 et 4 joueurs, les serviteurs d'un joueur éliminé disparaissent et ne bloquent plus les ciblages ni la Provocation.
- Aucune fuite d'information dans `viewFor` : mains adverses, ordre des decks, graine du hasard, offres de draft des autres.
- Parties d'IA qui ne se terminent jamais (blocage de plateaux, aucun dégât possible) : la limite de `MAX_ROUNDS` doit toujours les clore.
- `applyAction` ne mute pas son entrée et refuse tout joueur, phase ou cible invalide avec un message clair.
