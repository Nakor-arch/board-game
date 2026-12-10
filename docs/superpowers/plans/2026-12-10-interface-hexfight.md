# Interface HexFight — plan d'implémentation (étape 3)

> **Pour les agents :** sous-compétence obligatoire : superpowers:executing-plans (ou subagent-driven-development) pour exécuter ce plan tâche par tâche. Les étapes utilisent des cases `- [ ]`.

**Objectif :** rendre HexFight jouable dans le navigateur contre 1 à 3 IA : configuration, choix du peuple, table de jeu (mains, plateaux, héros), actions faisables clairement indiquées, étapes avec compte à rebours, fin de partie. Le moteur (`@boardgame/hexfight`) n'est pas modifié.

**Architecture :** dans `apps/web/src/games/hexfight/`. Une couche **logique pure** (`interaction.ts`, `cardText.ts`) qui dit ce qui est jouable et quelles cibles sont possibles en s'appuyant sur `checkAction` / `attackTargets` du moteur ; une couche **rendu** (DOM construit avec `h()`, reconstruit à chaque changement comme SmallCatan) ; un **contrôleur** qui fait jouer les IA ; un point d'entrée `mount(root)` qui remplace l'écran provisoire « bientôt ».

**Stack :** TypeScript strict, Vite, Vitest (jsdom). Aucune nouvelle dépendance.

**Spec :** `docs/superpowers/specs/2026-12-10-hexfight-design.md` (règles) et `docs/superpowers/plans/2026-12-10-moteur-hexfight.md` (API du moteur).

## Contraintes globales

- Ne pas modifier `packages/hexfight`, `packages/engine`, `packages/shared`, ni le comportement de SmallCatan. Les 228 tests existants passent après chaque tâche ; `npm run build` passe.
- Le DOM ne doit jamais contenir d'information cachée : les mains adverses n'apparaissent que sous forme de nombre de cartes (le moteur ne les fournit pas de toute façon via `viewFor`).
- Interface **claire sur ce qui est faisable** (demande récurrente de l'utilisateur) : cartes jouables mises en évidence, cartes injouables grisées avec la raison visible (attribut `title` et ligne de texte), cibles possibles surlignées pendant le choix d'une cible, serviteurs prêts à attaquer signalés.
- Interface en français, style basique cohérent avec `style.css` (variables CSS existantes). Nouvelles classes préfixées `hf-`.
- Le joueur humain est toujours le siège 0 (id `human`), les IA `ai0`, `ai1`, `ai2` (noms « IA 1 »…).
- Chronos : `STEP_SECONDS.play` (20 s) et `STEP_SECONDS.combat` (10 s) du moteur, uniquement pendant le tour de l'humain, jamais pendant le choix du peuple. À l'échéance, action `timeout` du joueur.
- Commits : gitmoji sans préfixe conventionnel, terminés par `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Écrans et interactions (décisions)

1. **Configuration** (`setup.ts`) : nom (20 caractères max), nombre d'IA 1 à 3, bouton « Lancer la partie », rappel des durées d'étape.
2. **Choix du peuple** : 3 boutons issus de `view.draft.offers`, chacun avec nom, thème, couleur du peuple (`PEOPLE_IDENTITY` de `@boardgame/shared`), nom et description du pouvoir de héros (`HERO_POWERS`), et la liste des 3 cartes propres au peuple. Les IA choisissent ensuite (le contrôleur les fait jouer).
3. **Table de jeu** : en haut l'en-tête (manche, joueur courant, étapes « Jeu » / « Combat » avec l'étape courante marquée, compte à rebours, message d'erreur éventuel) ; puis une zone par adversaire (nom, peuple, points de vie, armure, mana, nombre de cartes en main et en deck, plateau de serviteurs, cadre à la couleur de son peuple, marqué « éliminé » le cas échéant) ; puis ma zone (mon plateau, mon héros avec points de vie, armure, mana `x/y`, bouton du pouvoir de héros, ma main) ; à côté, journal des 10 dernières lignes de `view.log`.
4. **Cartes** : une carte affiche coût, nom, attaque/vie pour les serviteurs, texte généré (`cardText`). Un serviteur affiche attaque/vie courantes (attaque effective = `attack + bonusAttack`), icônes ou mots Provocation / Charge, et état « prêt » ou « épuisé ».
5. **Jouer une carte** : clic sur une carte de ma main, pendant mon étape de jeu. Si elle ne demande pas de cible, elle est jouée tout de suite. Si elle demande une cible, on passe en **mode ciblage** : les cibles légales sont surlignées, un clic sur l'une d'elles joue la carte, un clic ailleurs ou sur « Annuler » abandonne. Une carte injouable (mana, plateau plein, pas de cible) affiche la raison renvoyée par le moteur sans rien jouer.
6. **Pouvoir de héros** : bouton sur ma zone, même logique (direct, ciblage de serviteur/héros, ou choix d'une carte de la main à défausser pour les Marchands).
7. **Attaquer** : pendant mon étape de combat, clic sur un de mes serviteurs prêts (surligné) puis sur une cible légale (surlignée, Provocation respectée). Un clic sur le même serviteur annule.
8. **Passer d'étape** : bouton unique « Passer au combat » en étape de jeu, « Terminer le tour » en étape de combat (action `nextStep`).
9. **Tour des IA** : le contrôleur les joue d'un coup ; l'humain voit le résultat et le journal. Pas de chrono pendant ce temps.
10. **Fin de partie** : bandeau avec le vainqueur (« Vous avez gagné » / « <nom> a gagné »), boutons « Rejouer » (retour à la configuration) et le lien d'accueil du routeur existant. Si l'humain est éliminé mais pas la partie, bandeau « Vous êtes éliminé » ; les IA terminent la partie.

---

### Tâche 1 : logique pure — texte des cartes et analyse des actions

**Fichiers :** créer `apps/web/src/games/hexfight/cardText.ts`, `apps/web/src/games/hexfight/interaction.ts` ; tests `apps/web/test/hexfight/cardText.test.ts`, `apps/web/test/hexfight/interaction.test.ts`.

**Interfaces :**
- Produit :
  - `describeEffect(effect: Effect): string` (ex. « Inflige 3 dégâts à un adversaire », « Soigne 3 », « Pioche 2 cartes », « +2/+2 à un serviteur allié », « +2 armure », « Invoque 2 Rejeton ») ; `describeCard(card: CardDef): string` : mots-clés (« Provocation », « Charge »), « Cri de guerre : … » ou texte du sort ; chaîne vide pour un serviteur sans texte.
  - `type Analysis = { kind: 'direct' } | { kind: 'target'; targets: Target[] } | { kind: 'discard'; indexes: number[] } | { kind: 'blocked'; reason: string }`
  - `analyzeCard(view: GameView, handIndex: number): Analysis` : essaie `checkAction` sans cible ; légal → `direct` ; sinon énumère toutes les cibles candidates (héros des joueurs vivants, tous les serviteurs) et garde celles où l'action avec cible est légale → `target` si non vide ; sinon `blocked` avec la raison du moteur de l'essai sans cible.
  - `analyzeHeroPower(view: GameView): Analysis` : même méthode ; pour un pouvoir qui exige une carte de la main (`needs === 'handCard'`), énumère `handIndex` légaux → `discard`.
  - `readyAttackers(view: GameView): number[]` : uid de mes serviteurs qui peuvent attaquer (non épuisés, pas déjà attaqué, attaque effective > 0) et ont au moins une cible légale, uniquement en phase `combat` à mon tour.
  - `attackOptions(view: GameView, uid: number): Target[]` : cibles légales via `attackTargets` filtrées par `checkAction`.
  - `isMyTurn(view: GameView): boolean` (partie en cours, phase différente de `draft`, `view.players[view.current].id === view.me`).
- Consomme : `CARDS`, `HERO_POWERS`, `attackTargets`, `checkAction`, types de `@boardgame/hexfight`.

- [ ] **Étape 1 : écrire les tests** :
  - `cardText.test.ts` : chaque carte de `CARDS` produit un `describeCard` sans `undefined` ni `NaN` ; spot-checks : `eclair` contient « 3 » et « dégâts », `sentinelle` contient « Provocation », `cavalier` contient « Charge », `seigneur-orque` contient « Cri de guerre », `floraison` mentionne l'invocation de 2 ; `describeEffect` couvre tous les `kind`.
  - `interaction.test.ts` (états construits avec `newGame` du moteur puis modifiés, vues via `viewFor`) : carte sans cible → `direct` ; `eclair` → `target` avec les héros adverses et leurs serviteurs, jamais mes unités ; `renfort` sans serviteur allié → `blocked` ; carte trop chère → `blocked` avec une raison non vide ; serviteur à cri de guerre ciblé sans cible valide → `direct` ; Marchands → `analyzeHeroPower` renvoie `discard` avec des index valides ; Nains → `direct` ; mana insuffisant → `blocked` ; `readyAttackers` vide en phase `play`, contient mon serviteur prêt en `combat`, exclut les épuisés ; `attackOptions` ne contient que les Provocations quand l'adversaire en a ; `isMyTurn` faux hors de mon tour et en draft.
- [ ] **Étape 2 : lancer** `npx vitest run apps/web/test/hexfight` — attendu : échec (module introuvable).
- [ ] **Étape 3 : implémenter** `cardText.ts` et `interaction.ts`. Ajouter `@boardgame/hexfight` aux dépendances de `apps/web/package.json` (`"*"`) et lancer `npm install`.
- [ ] **Étape 4 : vérifier** `npx vitest run` vert ; `npx tsc --noEmit -p apps/web`.
- [ ] **Étape 5 : commit** `✨ HexFight : texte des cartes et analyse des actions possibles`.

---

### Tâche 2 : contrôleur et configuration

**Fichiers :** créer `apps/web/src/games/hexfight/controller.ts`, `apps/web/src/games/hexfight/setup.ts` ; tests `apps/web/test/hexfight/controller.test.ts`, `apps/web/test/hexfight/setup.test.ts`.

**Interfaces :**
- Produit :
  - `class HexFightController { constructor(state: GameState, humanId: PlayerId); state: GameState; get view(): GameView; subscribe(fn: () => void): void; dispatch(action: Action): string | null }` : applique l'action, puis joue toutes les IA tant que c'est à une IA (borne de sécurité 5000 actions ; une action d'IA refusée est remplacée par un `timeout` de ce joueur), puis notifie les abonnés ; renvoie le message d'erreur du moteur si l'action humaine est refusée (état inchangé, aucune notification). `start(): void` joue les IA initiales (draft) et notifie ; à appeler après création.
  - `type SetupConfig = { name: string; aiCount: 1 | 2 | 3; seed: number }` et `showSetup(root: HTMLElement, onStart: (cfg: SetupConfig) => void): void` (formulaire `form.setup`, champs `#setup-name` et `#setup-ai`, `h1` « HexFight », même structure que SmallCatan).
  - `createGame(cfg: SetupConfig): GameState` : joueurs `human` (nom saisi) puis `ai0..`, `newGame({ seed, players, draft: true })`.
- Consomme : moteur `@boardgame/hexfight` (`applyAction`, `chooseAction`, `viewFor`, `newGame`).

- [ ] **Étape 1 : écrire les tests** :
  - `controller.test.ts` : après `start()` sur une partie en draft, l'humain (siège 0) voit 3 offres ; `dispatch(choosePeople)` lance les choix des IA puis la partie démarre au tour de l'humain (phase `play`) ; action humaine refusée → message non vide, état identique ; après `dispatch(nextStep)` deux fois (jeu puis combat), les IA jouent et on revient au tour de l'humain (ou la partie est finie) ; les abonnés sont notifiés une seule fois par `dispatch` réussi et jamais sur un refus ; une partie entière jouée par l'humain en passant ses étapes (`nextStep` en boucle) se termine sans exception et `finished` est vrai (borne de 2000 itérations) ; humain éliminé : les IA terminent la partie.
  - `setup.test.ts` : soumission → `onStart` appelé avec `aiCount: 3` quand on choisit 3 ; nom vide → « Joueur » ; `createGame` produit 1 + `aiCount` joueurs, ids attendus, phase `draft`.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter.** Le contrôleur reprend la forme de `games/smallcatan/controller.ts` sans la partie échange.
- [ ] **Étape 4 : vérifier** `npx vitest run` vert ; `tsc`.
- [ ] **Étape 5 : commit** `✨ HexFight : contrôleur de partie et écran de configuration`.

---

### Tâche 3 : rendu — cartes, table, choix du peuple, fin de partie

**Fichiers :** créer `apps/web/src/games/hexfight/views.ts` (cartes, serviteurs, zones joueur), `apps/web/src/games/hexfight/hud.ts` (`renderGame`) ; modifier `apps/web/src/style.css` (classes `hf-*`) ; tests `apps/web/test/hexfight/hud.test.ts`.

**Interfaces :**
- Produit :
  - `type Mode = { kind: 'idle' } | { kind: 'cardTarget'; handIndex: number; targets: Target[] } | { kind: 'powerTarget'; targets: Target[] } | { kind: 'powerDiscard'; indexes: number[] } | { kind: 'attack'; uid: number; targets: Target[] }`
  - `type UI = { mode: Mode; error: string; secondsLeft: number; onAction(a: Action): void; onMode(m: Mode): void; onReplay(): void }`
  - `renderGame(root: HTMLElement, view: GameView, ui: UI): void` : choisit l'écran selon l'état : draft (offres, voir décision 2), table de jeu (décision 3), fin de partie (décision 10 : bandeau par-dessus la table). Reconstruit entièrement `root` ; l'élément de compte à rebours a l'id `timer`.
  - Conventions DOM stables pour les tests : cartes de ma main `.hf-card[data-hand-index]` avec classes `playable` / `blocked` (et `title` = raison) ; serviteurs `.hf-minion[data-uid]` avec `ready` (prêt à attaquer), `exhausted`, `target` (cible surlignée en mode ciblage), `selected` (attaquant choisi) ; héros `.hf-hero[data-player]` avec `target` si ciblable ; bouton du pouvoir `#hero-power` ; bouton d'étape `#next-step` ; bouton d'annulation `#cancel-mode` visible hors mode `idle` ; choix de peuple `button.hf-choice#choose-<peopleId>` ; cadre du joueur `.hf-player[data-player]` avec la variable CSS `--c` = couleur de son peuple.
  - Comportement des clics : un clic sur une carte de ma main appelle `analyzeCard` : `direct` → `onAction(playCard)`, `target` → `onMode(cardTarget)`, `blocked` → affiche la raison dans la zone d'erreur (via `onMode` inchangé et mise à jour de `ui.error` par le contrôleur de la tâche 4 : ici, `renderGame` reçoit le message dans `ui.error` et ne modifie jamais l'état lui-même ; le clic appelle `ui.onBlocked(reason)`). **Ajouter `onBlocked(reason: string): void` à `UI`.**
- Consomme : Tâche 1 (`analyzeCard`, `analyzeHeroPower`, `readyAttackers`, `attackOptions`, `isMyTurn`, `describeCard`), `PEOPLE_IDENTITY` de `@boardgame/shared`, `CARDS`, `HERO_POWERS`, `h` de `src/dom.ts`.

- [ ] **Étape 1 : écrire `hud.test.ts`** (jsdom ; états du moteur, `UI` factice avec `vi.fn()`) :
  - Draft : 3 boutons `.hf-choice` ; chacun montre nom du peuple, description du pouvoir et ses 3 cartes propres ; un clic appelle `onAction({ type: 'choosePeople', … })` avec le bon peuple.
  - Table : mes cartes de main sont rendues avec coût et texte ; une carte trop chère a la classe `blocked` et un `title` non vide ; une carte jouable a `playable` ; aucune carte adverse n'est rendue, seulement le nombre en main (aucune occurrence d'un id de carte d'un adversaire dans `root.innerHTML`).
  - Clic sur une carte sans cible → `onAction` avec `playCard` ; sur `eclair` → `onMode({ kind: 'cardTarget', … })` ; sur une carte bloquée → `onBlocked` avec la raison et aucun `onAction`.
  - En mode `cardTarget`, les héros/serviteurs légaux ont la classe `target` et un clic sur l'un d'eux appelle `onAction` avec la cible ; `#cancel-mode` appelle `onMode({ kind: 'idle' })`.
  - En phase `combat` : mes serviteurs prêts ont `ready` ; clic → `onMode({ kind: 'attack', … })` ; en mode `attack`, un clic sur une cible légale appelle `onAction({ type: 'attack', … })` ; un clic sur le serviteur sélectionné repasse en `idle`.
  - `#hero-power` : désactivé hors de mon tour ou si bloqué (avec raison en `title`) ; clic selon l'analyse (direct / ciblage / défausse).
  - `#next-step` : libellé « Passer au combat » en `play`, « Terminer le tour » en `combat`, désactivé hors de mon tour ; clic → `onAction({ type: 'nextStep', … })`.
  - Adversaire éliminé affiché « éliminé » ; chaque `.hf-player` a la couleur de son peuple dans `--c` ; le journal affiche au plus 10 lignes.
  - Fin de partie : bandeau « Vous avez gagné » si `view.winner === view.me`, sinon le nom du vainqueur ; humain éliminé et partie en cours : « Vous êtes éliminé » ; bouton « Rejouer » appelle `onReplay`.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter** `views.ts`, `hud.ts` et les styles. Mise en page : zones adversaires en haut (grille adaptative), ma zone en bas, main en rangée défilante horizontalement sur écran étroit (7 cartes tiennent), journal en colonne latérale repliable sur petit écran.
- [ ] **Étape 4 : vérifier** `npx vitest run` vert ; `tsc` ; `npm run build`.
- [ ] **Étape 5 : commit** `✨ HexFight : rendu de la table, des cartes et du choix du peuple`.

---

### Tâche 4 : point d'entrée, chrono, branchement à l'accueil

**Fichiers :** remplacer `apps/web/src/games/hexfight/index.ts` (écran « bientôt ») ; modifier `apps/web/src/games/registry.ts` (`available: true` pour HexFight) ; ajuster `apps/web/test/registry.test.ts` et `apps/web/test/home.test.ts` (plus aucun badge « bientôt » ; HexFight disponible) ; tests `apps/web/test/hexfight/mount.test.ts`, `apps/web/test/hexfight/flow.test.ts` ; `README.md`.

**Interfaces :**
- Produit : `mount(root: HTMLElement): () => void` : affiche la configuration, démarre la partie, gère le mode (`ui.mode`), l'erreur affichée, et le compte à rebours (`createTurnTimer` de `src/timer.ts`) qui repart à chaque nouvelle étape de **mon** tour (clé `round:current:phase:finished`) avec `STEP_SECONDS[phase]`, jamais pendant le draft ni les tours IA ; à l'échéance dispatch `{ type: 'timeout', player: 'human' }` ; tout changement d'état remet le mode à `idle` et efface l'erreur ; la fonction renvoyée arrête le chrono, vide `root` et neutralise tout rendu ou action ultérieur (même contrat que `games/smallcatan/index.ts`). `onReplay` : arrête le chrono et revient à la configuration.
- Consomme : tâches 1 à 3, `createTurnTimer`, routeur existant.

- [ ] **Étape 1 : écrire les tests** (jsdom, `vi.useFakeTimers()`) :
  - `mount.test.ts` : le formulaire de configuration s'affiche ; après lancement, l'écran de draft affiche 3 choix ; `dispose` arrête le chrono, vide `root` et plus aucun rendu après 60 s ; remonter après `dispose` ne laisse qu'un formulaire.
  - `flow.test.ts` : parcours complet par clics sur le DOM : lancer → choisir le premier peuple → la table s'affiche au tour de l'humain avec `#timer` ; cliquer une carte jouable la joue (nombre de cartes en main −1) ; `#next-step` deux fois fait jouer les IA et rend la main à l'humain ; ne rien faire pendant 20 s en phase de jeu envoie un `timeout` (on passe au combat), 10 s de plus en combat termine le tour ; aucun chrono visible pendant le draft ; erreur de clic sur carte bloquée → la raison s'affiche dans le DOM ; partie menée à son terme par `#next-step` répétés → bandeau de fin avec bouton « Rejouer » qui ramène à la configuration.
  - `registry.test.ts` / `home.test.ts` : HexFight `available: true`, aucun badge « bientôt ».
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter** `index.ts` (sur le modèle de `games/smallcatan/index.ts`), mettre à jour le registre ; supprimer l'écran provisoire.
- [ ] **Étape 4 : vérifier** `npx vitest run` tout vert ; `npx tsc --noEmit -p apps/web` ; `npm run build` ; le serveur de dev répond 200 et `#/hexfight` ouvre la configuration de HexFight.
- [ ] **Étape 5 : documentation** : `README.md` (HexFight jouable, comment lancer, où régler l'équilibrage) et note de statut dans la spec (étape 3 livrée).
- [ ] **Étape 6 : commit** `✨ HexFight jouable dans le navigateur : écran de jeu, chrono et accueil`.

## Points de vigilance (Review Focus)

- Le chrono expire alors qu'un mode de ciblage est ouvert : le `timeout` part et l'interface retombe en `idle`, sans carte « fantôme » sélectionnée.
- Humain éliminé en cours de partie : la partie continue sans bloquer l'interface (pas de chrono, bandeau « éliminé », fin de partie atteinte par les IA).
- Fuite d'information dans le DOM : aucune carte de main adverse, aucun contenu de deck, aucune offre de draft d'un autre joueur.
- Clic sur une carte ou un serviteur pendant un tour d'IA ou hors de la bonne étape : message clair, aucune action envoyée.
- Quitter HexFight pendant la partie (retour accueil, changement de hash) : chrono arrêté, plus aucun dispatch ni rendu ensuite.
- Main de 7 cartes et plateaux de 5 serviteurs lisibles sur une largeur d'écran étroite (défilement, pas de chevauchement).
