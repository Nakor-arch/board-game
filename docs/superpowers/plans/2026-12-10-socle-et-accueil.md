# Socle commun et accueil multi-jeux — plan d'implémentation

> **Pour les agents :** sous-compétence obligatoire : superpowers:executing-plans (ou subagent-driven-development) pour exécuter ce plan tâche par tâche. Les étapes utilisent des cases `- [ ]`.

**Objectif :** extraire l'identité des peuples et le hasard à graine dans `packages/shared`, ajouter une page d'accueil qui liste les jeux (SmallCatan, HexFight « bientôt »), sans changer le comportement de SmallCatan.

**Architecture :** `shared` (nouveau paquet) est consommé par `engine` qui le ré-exporte pour garder son API intacte. `apps/web` range SmallCatan sous `src/games/smallcatan/` et expose un registre de jeux `{ id, title, description, mount }` ; un routeur par hash (`#/`, `#/smallcatan`, `#/hexfight`) monte le jeu demandé.

**Stack :** TypeScript strict, npm workspaces, Vitest (jsdom pour le web), Vite.

**Spec :** `docs/superpowers/specs/2026-12-10-hexfight-design.md`

## Contraintes globales

- Ne jamais casser SmallCatan : les 148 tests existants passent après chaque tâche (`npm test`), `npm run build` passe.
- L'API publique de `@boardgame/engine` ne change pas (`PeopleId`, `PEOPLE_IDS`, `nextRandom`, `rollDie`, `drawOffers`, `PEOPLES`…).
- Pas de bibliothèque de routage ; pas de nouvelle dépendance externe.
- Textes d'interface en français. Nom du second jeu : « HexFight ».
- Messages de commit : gitmoji sans préfixe conventionnel, terminés par `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Points de vigilance (Review Focus)

- Hash inconnu (`#/nimporte`) ou vide : l'accueil s'affiche, sans erreur.
- Quitter un jeu (retour accueil, changement de hash) : le chrono de SmallCatan est arrêté et plus aucune action ne part ensuite (pas de fuite de `setInterval`).
- Aller et revenir sur un jeu : une partie neuve démarre, sans écouteurs doublés.
- Le tirage de 3 peuples et le hasard à graine donnent exactement les mêmes valeurs qu'avant (parties reproductibles par graine).
- Le build de production (`npm run build`) passe avec le nouveau paquet lié.

---

### Tâche 1 : paquet `packages/shared`

**Fichiers :**
- Créer : `packages/shared/package.json`, `packages/shared/tsconfig.json`, `packages/shared/src/index.ts`, `packages/shared/src/rng.ts`, `packages/shared/src/peoples.ts`, `packages/shared/src/draft.ts`
- Modifier : `packages/engine/package.json` (dépendance `"@boardgame/shared": "*"`), `packages/engine/src/rng.ts`, `packages/engine/src/types.ts`, `packages/engine/src/draft.ts`, `packages/engine/src/peoples.ts`
- Tests : `packages/shared/test/rng.test.ts`, `packages/shared/test/peoples.test.ts`, `packages/shared/test/draft.test.ts`

**Interfaces :**
- Produit (`@boardgame/shared`) :
  - `nextRandom(seed: number): [number, number]`, `rollDie(seed: number): [1|2|3|4|5|6, number]` (code déplacé tel quel depuis `engine/src/rng.ts`)
  - `type PeopleId = 'sylvains'|'fermiers'|'nains'|'nomades'|'marchands'|'orques'`
  - `const PEOPLE_IDS: PeopleId[]` (même ordre que l'actuel)
  - `type PeopleIdentity = { id: PeopleId; name: string; color: string; theme: string }`
  - `const PEOPLE_IDENTITY: Record<PeopleId, PeopleIdentity>` (noms identiques à ceux de `PEOPLES` : Sylvains, Fermiers, Nains, Nomades, Marchands, Orques ; `color` en hexadécimal distinct par peuple ; `theme` : une phrase courte, générique, sans règle de jeu)
  - `drawOffers(rng: number, taken: PeopleId[]): { offers: PeopleId[]; rng: number }` (code déplacé tel quel depuis `engine/src/draft.ts`)
- Consomme : rien.

- [ ] **Étape 1 : écrire les tests qui échouent**
  - `rng.test.ts` : `nextRandom(1)` donne une valeur dans [0,1) et la même paire à chaque appel ; deux graines différentes donnent des valeurs différentes ; `rollDie` renvoie toujours un entier de 1 à 6 sur 200 tirages. Capturer d'abord les valeurs exactes de `nextRandom(42)` et `drawOffers(42, [])` avec l'ancien code `engine` (golden) et les mettre en dur dans les tests.
  - `peoples.test.ts` : `PEOPLE_IDS` contient 6 ids uniques ; chaque id de `PEOPLE_IDS` a une entrée `PEOPLE_IDENTITY[id].id === id`, un `name` non vide et une `color` de la forme `#rrggbb` ; les six couleurs sont distinctes.
  - `draft.test.ts` : `drawOffers(1, [])` renvoie 3 ids distincts ; avec `taken` de 4 peuples il en renvoie 2 ; jamais un peuple de `taken` ; même graine, même résultat ; golden de `drawOffers(42, [])`.
- [ ] **Étape 2 : lancer `npx vitest run packages/shared`** — attendu : échec (module introuvable).
- [ ] **Étape 3 : créer le paquet** (`name: "@boardgame/shared"`, `main`/`types` vers `src/index.ts`, `tsconfig` sur le modèle de `packages/engine/tsconfig.json`), déplacer `rng.ts` et `drawOffers` depuis `engine`, définir `PeopleId`, `PEOPLE_IDS`, `PEOPLE_IDENTITY`. `index.ts` exporte tout. Lancer `npm install` à la racine pour lier le workspace.
- [ ] **Étape 4 : brancher `engine` sur `shared`**
  - `engine/src/rng.ts` : `export { nextRandom, rollDie } from '@boardgame/shared';`
  - `engine/src/types.ts` : `PeopleId` vient de `shared` (`import type` + `export type { PeopleId }`).
  - `engine/src/draft.ts` : `export { drawOffers } from '@boardgame/shared';`
  - `engine/src/peoples.ts` : `PEOPLE_IDS` ré-exporté depuis `shared` ; chaque `name` de `PEOPLES` pris dans `PEOPLE_IDENTITY[id].name` (une seule source de vérité pour le nom).
- [ ] **Étape 5 : vérifier** — `npx vitest run` : tous les tests passent (148 d'origine + ceux de `shared`) ; `npx tsc --noEmit -p packages/shared && npx tsc --noEmit -p packages/engine` sans erreur ; `npm run build` passe.
- [ ] **Étape 6 : commit** — `git add -A && git commit` message `♻️ extrait l'identité des peuples et le hasard à graine dans packages/shared`.

---

### Tâche 2 : ranger SmallCatan sous `games/smallcatan` avec un point d'entrée `mount`

**Fichiers :**
- Déplacer (avec `git mv`) vers `apps/web/src/games/smallcatan/` : `boardView.ts`, `controller.ts`, `hud.ts`, `setup.ts`, `trade.ts` ; `dom.ts` et `timer.ts` restent dans `apps/web/src/` (partagés avec les futurs jeux).
- Créer : `apps/web/src/games/smallcatan/index.ts` (contient la logique de l'ancien `startGame`/`main.ts`)
- Déplacer les tests `boardView`, `controller`, `hud` vers `apps/web/test/smallcatan/` ; `timer.test.ts` reste.
- Modifier : `apps/web/src/main.ts` (provisoire : appelle `mount` de SmallCatan), imports relatifs des fichiers déplacés (`../../dom`, `../../timer`).
- Test : `apps/web/test/smallcatan/mount.test.ts`

**Interfaces :**
- Produit : `mount(root: HTMLElement): () => void` exporté par `games/smallcatan/index.ts`. Affiche l'écran de configuration puis la partie dans `root`. La fonction renvoyée **arrête le chrono en cours, vide `root` et neutralise toute action ultérieure** (plus aucun rendu ni dispatch après l'appel).
- Consomme : `createTurnTimer` (`src/timer.ts`), `h` (`src/dom.ts`).

- [ ] **Étape 1 : écrire `mount.test.ts`** (jsdom, `vi.useFakeTimers()`) :
  - `mount(root)` puis le formulaire de configuration est présent dans `root`.
  - Démarrer une partie (appeler le bouton de lancement du formulaire), vérifier qu'un chrono tourne (`#timer` présent), appeler la fonction `dispose`, avancer le temps de 60 s : `root` est vide et aucun nouvel élément n'est apparu (pas de rendu après dispose).
  - Appeler `mount` deux fois de suite sur le même `root` (après `dispose`) : un seul formulaire de configuration.
- [ ] **Étape 2 : lancer** `npx vitest run apps/web/test/smallcatan/mount` — attendu : échec (module introuvable).
- [ ] **Étape 3 : déplacer les fichiers et corriger les imports** ; les tests déplacés gardent leurs assertions, seuls leurs chemins d'import changent.
- [ ] **Étape 4 : écrire `games/smallcatan/index.ts`** : reprendre le contenu de `main.ts` sous la forme `mount`. Le chrono et le contrôleur sont créés dans la portée de `mount` ; une variable `disposed` empêche tout rendu ou dispatch après l'appel de la fonction renvoyée, qui appelle `timer.stop()`. `main.ts` appelle provisoirement `mount(document.getElementById('app')!)`.
- [ ] **Étape 5 : vérifier** — `npx vitest run` tout vert ; `npm run build` passe.
- [ ] **Étape 6 : commit** — message `♻️ range SmallCatan sous games/smallcatan avec un point d'entrée mount`.

---

### Tâche 3 : registre de jeux, routeur et page d'accueil

**Fichiers :**
- Créer : `apps/web/src/games/registry.ts`, `apps/web/src/games/hexfight/index.ts` (écran « bientôt » provisoire), `apps/web/src/router.ts`, `apps/web/src/home.ts`
- Modifier : `apps/web/src/main.ts`, `apps/web/src/style.css` (styles de l'accueil et du lien de retour), `apps/web/index.html` (titre « Jeux de plateau »)
- Tests : `apps/web/test/registry.test.ts`, `apps/web/test/router.test.ts`, `apps/web/test/home.test.ts`

**Interfaces :**
- Produit :
  - `type GameEntry = { id: string; title: string; description: string; available: boolean; mount: (root: HTMLElement) => () => void }`
  - `GAMES: GameEntry[]` dans `registry.ts`, dans l'ordre : `smallcatan` (« SmallCatan », description d'une phrase sur le plateau construit par les joueurs, disponible) puis `hexfight` (« HexFight », description d'une phrase sur le jeu de cartes à 4 joueurs avec les mêmes peuples, `available: false`).
  - `renderHome(root: HTMLElement, games: GameEntry[]): void` dans `home.ts` : une carte par jeu avec titre, description, et un lien `a[href="#/<id>"]` ; pour un jeu `available: false`, un badge « bientôt » et la carte reste cliquable (mène à l'écran provisoire).
  - `startRouter(root: HTMLElement, games: GameEntry[]): () => void` dans `router.ts` : lit `location.hash`, appelle `dispose` du jeu courant puis vide `root`, monte soit l'accueil (hash vide, `#/` ou id inconnu), soit le jeu correspondant ; réagit à `hashchange` ; hors accueil, affiche un lien « ← Accueil » (`a[href="#/"]`, classe `back-link`) hors de la zone du jeu. Renvoie une fonction qui retire l'écouteur et supprime le jeu courant.
  - `games/hexfight/index.ts` : `mount(root)` affiche le titre « HexFight » et « Ce jeu arrive bientôt », renvoie un `dispose` qui vide `root`.
- Consomme : `mount` de `games/smallcatan/index.ts` (Tâche 2).

- [ ] **Étape 1 : écrire les tests qui échouent**
  - `registry.test.ts` : `GAMES.map(g => g.id)` égale `['smallcatan','hexfight']` ; ids uniques ; `hexfight.available === false`, `smallcatan.available === true`.
  - `home.test.ts` : `renderHome` produit un lien par jeu avec le bon `href` ; le badge « bientôt » n'apparaît que pour HexFight.
  - `router.test.ts` (jsdom, jeux factices avec `mount = vi.fn(() => dispose)`) : hash vide → accueil ; `#/smallcatan` → `mount` du jeu appelé une fois ; changer le hash vers `#/hexfight` → `dispose` du premier appelé puis `mount` du second ; hash `#/inconnu` → accueil sans exception ; retour accueil → `dispose` appelé et lien « ← Accueil » absent ; revenir sur le même jeu → `mount` rappelé (nouvelle partie) ; la fonction renvoyée par `startRouter` appelle `dispose` du jeu courant et ne réagit plus à `hashchange`.
- [ ] **Étape 2 : lancer** `npx vitest run apps/web/test/home apps/web/test/router apps/web/test/registry` — attendu : échec.
- [ ] **Étape 3 : implémenter** `registry.ts`, `home.ts`, `router.ts`, `games/hexfight/index.ts`, et `main.ts` : `startRouter(document.getElementById('app')!, GAMES)`. Style basique cohérent avec `style.css` (cartes côte à côte, lisibles en largeur étroite).
- [ ] **Étape 4 : vérifier** — `npx vitest run` tout vert ; `npx tsc --noEmit -p apps/web` ; `npm run build` ; le serveur de dev (`npm run dev`) répond 200 sur `/` et le hash `#/smallcatan` ouvre bien l'écran de configuration de SmallCatan.
- [ ] **Étape 5 : documentation** — `README.md` : décrire `packages/shared`, l'accueil et le registre (comment ajouter un jeu : une entrée dans `registry.ts`).
- [ ] **Étape 6 : commit** — message `✨ ajoute la page d'accueil, le registre de jeux et l'entrée HexFight`.
