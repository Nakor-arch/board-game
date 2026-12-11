# HexFight sous Godot — étape 2 : interface jouable — plan d'implémentation

> **Pour les agents :** SOUS-COMPÉTENCE REQUISE : utiliser superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans pour exécuter ce plan tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** une partie complète de HexFight jouable dans Godot contre 1 à 3 IA : configuration, draft des peuples, table, main, jeu de cartes avec ciblage, pouvoir de héros avec infobulle, attaques, chrono de 15 s par étape, rejeu des actions de l'IA avec des pauses, bandeau de fin et « Rejouer ». Version sobre (formes simples, substituts d'illustration) mais **complète** ; le style (table ronde, animations, ambiances, médaillon) est l'étape 3.

**Architecture :** deux couches. (1) Une couche **logique sans nœuds** (`apps/godot/game/`) : contrôleur de partie, analyse des interactions, textes de cartes, rythme du rejeu, chrono, et une **session** qui porte tout l'état d'interface (mode de ciblage, verrouillage pendant le rejeu, erreur affichée, étape courante). Elle est pilotée par des appels (`click_hand`, `pump(delta)`…) donc testable en ligne de commande sans rendu. (2) Une couche **interface** (`apps/godot/ui/`) construite **en code** (pas de scènes à la main) qui affiche l'état de la session et lui transmet les clics. Le comportement de référence est celui de l'interface web actuelle (`apps/web/src/games/hexfight/*` et ses tests dans `apps/web/test/hexfight/`) : le port doit se comporter de même.

**Pile :** Godot 4.7.2, GDScript typé, moteur de l'étape 1 (`apps/godot/engine/`). Parité d'analyse et de textes vérifiée par des références TypeScript (ajouts à `scripts/golden.ts`).

**Design :** `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md`. Règles : `docs/superpowers/specs/2026-12-10-hexfight-design.md`. Plan précédent : `docs/superpowers/plans/2026-12-11-godot-moteur.md` (terminé).

## Contraintes globales

- Mêmes règles, mêmes durées que l'interface web : **15 s** par étape (jeu, combat, `STEP_SECONDS`), même rythme de rejeu (`PACE` de `anim.ts` : attaque 1100 ms, carte posée 1300 ms, pouvoir 900 ms, étape 800 ms, draft 450 ms ; ×0,55 pour les actions du joueur humain).
- Écran **paysage** 1280 × 720 (mise à l'échelle `canvas_items`, ratio conservé). Aucun élément ne doit être caché à 4 joueurs ; placement des adversaires comme sur le web : 1 adversaire en haut ; 2 à gauche et à droite ; 3 en haut, à gauche, à droite ; moi en bas.
- Couche `game/` : aucune dépendance aux nœuds ni aux scènes (`extends RefCounted`), aucun `Timer` réel, aucune horloge système : le temps avance uniquement par `pump(delta_secondes)`.
- Pas de `class_name` (chargements par `preload`), mêmes conventions que `apps/godot/README.md`. Les clés d'action, de vue et d'état gardent les noms TS.
- Illustrations : fonction unique `Art.texture(kind, id) -> Texture2D|null` cherchant `res://assets/art/<kind>/<id>.webp` ; si `null`, l'interface affiche un substitut (rectangle à la couleur du peuple + symbole, comme le web). Aucune image n'est ajoutée à ce stade (elles seront déplacées à l'étape 5).
- Interface en **français** ; textes repris du web (messages d'erreur du moteur, libellés de boutons « Passer au combat », « Terminer le tour », « Annuler », « Rejouer »…).
- Mise à jour **en place** des nœuds (réconciliation par clé : `uid` des serviteurs, index des cartes, id des joueurs) plutôt que reconstruction complète : l'étape 3 y accrochera des animations.
- Commits : `<gitmoji> <message>` + `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`. Tests : `npm run godot:test` doit rester vert à chaque tâche.

## Revue ciblée (cas que les tests exercent explicitement)

1. **Verrouillage** : pendant le rejeu, tout clic (carte, serviteur, héros, pouvoir, étape) est ignoré et ne change ni le mode ni l'erreur.
2. **Chrono** : repart à chaque nouvelle étape de mon tour avec 15 s ; s'arrête quand la lecture quitte mon étape (les IA jouent) ; à zéro envoie `timeout` ; un `timeout` refusé n'affiche pas de faux message.
3. **Modes bloqués** : un ciblage dont la cible disparaît (rejeu, mort), un double clic sur la carte ou le serviteur sélectionné, « Annuler », et un clic sur l'étape pendant un ciblage laissent toujours un état cohérent.
4. **Joueurs éliminés** : héros éliminé non ciblable, plus de tour, affichage « éliminé » ; cas où c'est moi qui suis éliminé (la partie continue entre IA jusqu'au bandeau de fin).
5. **2, 3 et 4 joueurs** : tous les sièges, plateaux et mains cachées visibles ; 7 cartes en main et 5 serviteurs tiennent dans l'écran.
6. **Action refusée** : message d'erreur du moteur affiché, état inchangé, mode restauré (comme `onAction` du web).
7. **Nouvelle partie** : « Rejouer » détruit la session précédente (chrono, file de rejeu) sans fuite.

## Structure des fichiers

- `apps/godot/game/` : `controller.gd`, `interaction.gd`, `card_text.gd`, `pace.gd`, `turn_timer.gd`, `session.gd`.
- `apps/godot/ui/` : `app.gd` (racine : enchaîne configuration → draft → partie), `setup_screen.gd`, `draft_screen.gd`, `game_screen.gd`, `hero_view.gd`, `minion_view.gd`, `card_view.gd`, `seat_view.gd`, `tooltip.gd`, `sync.gd` (réconciliation par clé), `art.gd`, `theme.gd`.
- `apps/godot/main.tscn` (un `Control` portant `ui/app.gd`) ; `project.godot` : scène principale, fenêtre 1280×720, étirement, orientation paysage.
- `apps/godot/test/suites/` : `controller_suite.gd`, `interaction_suite.gd`, `session_suite.gd`, `ui_suite.gd`, `autoplay_suite.gd`.
- `apps/godot/tools/shots.gd` : captures d'écran (hors tests).
- `scripts/golden.ts` (ajouts) : textes de cartes et empreintes d'analyse.

---

### Tâche 1 : contrôleur, création de partie, textes de cartes

**Fichiers :**
- Créer : `apps/godot/game/controller.gd`, `apps/godot/game/card_text.gd`, `apps/godot/test/suites/controller_suite.gd`
- Modifier : `scripts/golden.ts` (ajouter `cardTexts` à `static.json` : `{ <id>: describeCard(CARDS[id]) }` avec `describeCard` importé de `apps/web/src/games/hexfight/cardText`), `packages/hexfight/test/golden.test.ts`, `apps/godot/test/suites/data_suite.gd` (comparaison des textes).

**Interfaces :**
- Consomme : `Game.new_game`, `Actions.apply_action`, `Ai.choose_action`, `View.view_for`, `Cards.CARDS`.
- Produit : `Controller.create_game(cfg: Dictionary) -> Dictionary` (`cfg` = `{name, aiCount, seed}` ; joueurs `human`, `ai0`…, noms « IA n », draft activé) ; classe `Controller` : `_init(state: Dictionary, human_id: String)`, `signal changed`, `view() -> Dictionary`, `start() -> void`, `dispatch(action: Dictionary) -> Variant` (message d'erreur ou `null`), `take_frames() -> Array` (chaque frame : `{action, player, state, cardId?}`) ; `CardText.describe_effect(e: Dictionary) -> String`, `CardText.describe_card(c: Dictionary) -> String`.
- Comportement de l'IA du contrôleur : comme `controller.ts` — les IA jouent tant que c'est leur tour, une action d'IA refusée est remplacée par `timeout`, budget de 5000 actions.

- [ ] **Étape 1 : écrire les tests** (`controller_suite.gd`), portés de `apps/web/test/hexfight/controller.test.ts` et `cardText.test.ts` : joueurs et draft de `create_game` ; draft puis début au tour de l'humain ; action refusée → message, état inchangé, aucune notification ; une notification par `dispatch` réussi, les IA jouent puis rendent la main ; partie entière en passant les étapes → se termine ; `take_frames` vide la file ; `cardId` d'une carte jouée par une IA ; une IA dont l'action serait refusée est remplacée par un `timeout` (utiliser un état fabriqué) ; textes de toutes les cartes égaux à `cardTexts` du TS.
- [ ] **Étape 2 : régénérer les références** (`npm run godot:golden`) après ajout de `cardTexts` ; vérifier que les 50 parties sont inchangées (`git diff --stat` ne montre que `static.json`).
- [ ] **Étape 3 : lancer** `npm run godot:test -- -- controller` — attendu : échec.
- [ ] **Étape 4 : porter `controller.ts` et `cardText.ts`.**
- [ ] **Étape 5 : relancer toutes les suites** — attendu : tout passe.
- [ ] **Étape 6 : commit** `✨ Godot : contrôleur de partie et textes de cartes`.

---

### Tâche 2 : analyse des interactions

**Fichiers :**
- Créer : `apps/godot/game/interaction.gd`, `apps/godot/test/suites/interaction_suite.gd`
- Modifier : `scripts/golden.ts` (à chaque pas des parties de référence, pour le joueur courant : empreinte de `{ cartes: analyzeCard pour chaque index de main, pouvoir: analyzeHeroPower, prêts: readyAttackers }` dans un champ `analysisHash` ; fonctions importées de `apps/web/src/games/hexfight/interaction`), `packages/hexfight/test/golden.test.ts`.

**Interfaces :**
- Consomme : `Options.check_action`, `Options.attack_targets`, `HeroPowers`, `View`.
- Produit : `Interaction.is_my_turn(view) -> bool` ; `analyze_card(view, hand_index) -> Dictionary` et `analyze_hero_power(view) -> Dictionary` renvoyant `{kind: "direct"}`, `{kind: "target", targets: Array}`, `{kind: "discard", indexes: Array}` ou `{kind: "blocked", reason: String}` ; `attack_options(view, uid) -> Array` ; `ready_attackers(view) -> Array`.

- [ ] **Étape 1 : écrire les tests** : cas de `apps/web/test/hexfight/interaction.test.ts` (carte directe ; éclair : cibles adverses ; renfort bloqué avec raison ; cri de guerre ciblé sans allié ; pouvoirs marchands/nains/mana insuffisant ; orques : mes serviteurs ; attaquants prêts ; `is_my_turn`) plus la comparaison de `analysisHash` sur les 50 parties (`view_for` du joueur courant à chaque pas).
- [ ] **Étape 2 : régénérer les références** ; vérifier que seuls les champs ajoutés changent.
- [ ] **Étape 3 : lancer** — attendu : échec.
- [ ] **Étape 4 : porter `interaction.ts`** (ordre des cibles identique : joueurs dans l'ordre, héros avant serviteurs).
- [ ] **Étape 5 : relancer toutes les suites** — attendu : tout passe.
- [ ] **Étape 6 : commit** `✨ Godot : analyse des interactions`.

---

### Tâche 3 : rythme, chrono et session

**Fichiers :**
- Créer : `apps/godot/game/pace.gd`, `apps/godot/game/turn_timer.gd`, `apps/godot/game/session.gd`, `apps/godot/test/suites/session_suite.gd`

**Interfaces :**
- Consomme : `Controller`, `Interaction`, `View`, `Config.STEP_SECONDS`.
- Produit :
  - `Pace` : constantes de rythme (voir contraintes) et `Pace.delay_for(frame: Dictionary, human_id: String) -> float` (secondes, ×0,55 si l'action est celle du joueur humain ; durée d'attaque selon l'action `attack`, carte jouée, pouvoir, `choosePeople`, étape).
  - `TurnTimer` : `_init(seconds: int)`, `signal ticked(left: int)`, `signal expired`, `start()`, `stop()`, `tick(delta: float)`, `left: int`, `running: bool` — décompte par seconde entière arrondie au supérieur comme `timer.ts`.
  - `Session` (`RefCounted`) : `_init(cfg: Dictionary)`, `signal changed`, `signal frame_shown(frame: Dictionary, previous_view: Dictionary, view: Dictionary)` (pour les animations de l'étape 3), `view -> Dictionary` (vue **affichée**, décalée par le rejeu), `mode -> Dictionary` (`{kind: "idle"|"cardTarget"|"attack"|"powerTarget"|"powerDiscard", …}`), `error -> String`, `locked -> bool`, `seconds_left -> int`, `my_turn -> bool` ; entrées `choose_people(id)`, `click_hand(i)`, `click_minion(uid)`, `click_hero(player_id)`, `click_power()`, `click_step()`, `cancel()` ; `pump(delta: float)` fait avancer rejeu puis chrono ; `dispose()`.
  - Règles reprises de `index.ts` et `hud.ts` : le chrono repart quand la clé d'étape `round:current:phase:finished` change et que c'est mon étape de jeu ou de combat ; il s'arrête quand la lecture quitte mon étape ; à l'expiration, `timeout` envoyé et mode remis à `idle` ; pendant le rejeu (`locked`) les clics sont ignorés et le chrono est arrêté ; une action refusée rétablit le mode précédent et affiche le message ; carte directe → action ; carte ciblée → mode `cardTarget` ; serviteur prêt → mode `attack` ; pouvoir direct/ciblé/défausse comme `analyze_hero_power` ; clic sur la cible valide d'un mode envoie l'action ; clic sur le serviteur déjà sélectionné annule l'attaque ; `cancel()` revient à `idle` ; clic sur « étape » pendant un ciblage : l'action `nextStep` part et le mode est vidé.

- [ ] **Étape 1 : écrire les tests** (`session_suite.gd`), portés de `apps/web/test/hexfight/{playback,flow,hud,mount}.test.ts` : délais (`Pace.delay_for` pour chaque type d'action, joueur humain et IA) ; chrono (15 s en jeu puis 15 s en combat envoient `timeout`, arrêt pendant le rejeu des IA, reprise à mon tour, aucun chrono au draft) ; rejeu : la vue affichée n'avance qu'au rythme des pauses, `frame_shown` émis dans l'ordre, `locked` vrai puis faux ; jouer une carte directe, une carte ciblée, annuler ; attaquer avec un serviteur prêt (sélection, désélection, cible) ; pouvoir direct, ciblé, avec défausse ; carte bloquée : raison affichée, rien joué ; clics ignorés pendant le verrouillage ; `dispose()` arrête tout (plus d'émission après).
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter `pace.gd`, `turn_timer.gd`, `session.gd`.** Le rejeu avance par `pump` : chaque frame est affichée quand le délai de la précédente est écoulé ; la première s'affiche immédiatement.
- [ ] **Étape 4 : relancer toutes les suites** — attendu : tout passe.
- [ ] **Étape 5 : commit** `✨ Godot : session de jeu, rejeu et chrono`.

---

### Tâche 4 : fondations de l'interface, configuration et draft

**Fichiers :**
- Créer : `apps/godot/main.tscn`, `apps/godot/ui/{app,setup_screen,draft_screen,sync,art,theme}.gd`, `apps/godot/test/suites/ui_suite.gd`
- Modifier : `apps/godot/project.godot` (scène principale `res://main.tscn`, fenêtre 1280×720, étirement `canvas_items`, orientation paysage, rendu `gl_compatibility`), `apps/godot/test/run.gd` (suites asynchrones : `await` sur chaque `run`, l'arbre de scène accessible aux suites via `t.tree`).

**Interfaces :**
- Produit : `Sync.sync(container: Node, items: Array, key_fn: Callable, make_fn: Callable, update_fn: Callable) -> void` (crée les nœuds manquants, met à jour les existants, supprime les disparus, conserve l'ordre) ; `Art.texture(kind: String, id: String) -> Texture2D` (ou `null`) ; `Theme` : couleurs des peuples (depuis `Peoples.IDENTITY`), polices et styles de base ; `SetupScreen` : champs « Votre nom » (20 caractères max, « Joueur » par défaut) et « Nombre d'IA adverses » (1 à 3), bouton « Lancer la partie », `signal started(cfg: Dictionary)` ; `DraftScreen` : titre, pour le joueur qui choisit trois boutons de peuple (nom, thème, deck), pour les autres un message d'attente, les peuples déjà pris listés, `signal chosen(people_id: String)` ; `App` : enchaîne configuration → (draft) → partie → « Rejouer ».

- [ ] **Étape 1 : écrire les tests** (`ui_suite.gd`, nœuds ajoutés à `t.tree.root`) : `Sync` (ajout, mise à jour, suppression, ordre, clés stables conservent le même nœud) ; l'écran de configuration émet `started` avec les bonnes valeurs (nom vide → « Joueur », nombre d'IA, graine entière) ; l'écran de draft affiche exactement les offres de la vue et émet `chosen` ; `App` passe de la configuration au draft au lancement.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter** les fichiers ci-dessus. Les écrans sont des `Control` construits en code (`Container` pour la mise en page, aucune position codée en dur hors cas particuliers).
- [ ] **Étape 4 : lancer le projet dans une fenêtre** (`godot --path apps/godot`) et vérifier à la main configuration → draft ; relancer les suites — attendu : tout passe.
- [ ] **Étape 5 : commit** `✨ Godot : fondations de l'interface, configuration et draft`.

---

### Tâche 5 : écran de partie (affichage)

**Fichiers :**
- Créer : `apps/godot/ui/{game_screen,hero_view,minion_view,card_view,seat_view}.gd`
- Modifier : `apps/godot/test/suites/ui_suite.gd`

**Interfaces :**
- Consomme : `Session` (propriétés ci-dessus), `Sync`, `Art`, `CardText`, `Peoples.IDENTITY`.
- Produit : `GameScreen.bind(session: Session)` (se met à jour à chaque `changed`, et le temps avance via `_process` → `session.pump(delta)`) ; `HeroView` (portrait ou substitut, nom, vie, armure, mana, « éliminé ») ; `MinionView` (attaque/vie, Provocation, état « prêt » ou « épuisé », identifiant `uid` en métadonnée) ; `CardView` (coût, nom, attaque/vie ou « Sort », texte de carte, état jouable/bloqué avec raison) ; `SeatView` (héros, dos de cartes de la main adverse, nombre de cartes et de deck).
- Disposition : bandeau supérieur (« Manche N — tour de X », nombre de joueurs), adversaires selon le nombre (voir contraintes), plateaux de chaque joueur entre son siège et le centre, ma zone en bas en trois colonnes (héros + nom + deck | barre d'étape avec chrono, puis la main | pouvoir et bouton d'étape), journal repliable (10 dernières lignes), bandeau de fin. Les couleurs par peuple viennent de `Theme`.

- [ ] **Étape 1 : écrire les tests** : pour 2, 3 et 4 joueurs, les sièges, plateaux et mains cachées sont présents au bon endroit (ordre des positions) ; une carte de ma main a coût, nom et texte ; un serviteur affiche attaque/vie, Provocation, prêt/épuisé ; héros éliminé marqué ; les nœuds sont **réutilisés** d'un `changed` à l'autre (même instance pour un `uid` inchangé) ; le chrono et la phase s'affichent à mon tour seulement.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter les vues et `GameScreen`.**
- [ ] **Étape 4 : captures d'écran** via `tools/shots.gd` : lancer `godot --path apps/godot -s res://tools/shots.gd` (fenêtre, pas en mode headless) qui construit des états fabriqués à 2, 3 et 4 joueurs (plateaux garnis, main de 7 cartes) et enregistre des PNG dans `/tmp` ; les ouvrir et vérifier : rien ne déborde, rien ne se chevauche, lisible à 1280×720.
- [ ] **Étape 5 : relancer toutes les suites, commit** `✨ Godot : écran de partie`.

---

### Tâche 6 : interactions, infobulle, messages et fin de partie

**Fichiers :**
- Créer : `apps/godot/ui/tooltip.gd`
- Modifier : `apps/godot/ui/{game_screen,card_view,minion_view,hero_view}.gd`, `apps/godot/test/suites/ui_suite.gd`

**Interfaces :**
- Consomme : `Session` (entrées `click_*`, `cancel`, `mode`, `error`, `locked`).
- Produit : clics et appuis tactiles → entrées de la session ; surbrillance : cartes jouables (verte), cibles valides du mode courant (rouge), serviteurs prêts (vert), sélection (jaune) ; bouton de pouvoir `Nom (2)` désactivé quand indisponible ; bouton d'étape « Passer au combat » / « Terminer le tour » ; « Annuler » et aide « Choisissez la carte à défausser. » selon le mode ; message d'erreur temporaire (3 s) ; interface grisée et inerte quand `locked` ; **infobulle du pouvoir** (`Tooltip`) : nom et coût (« Bouclier de pierre — 2 mana »), description, « Une fois par tour », raison en rouge si indisponible, affichée après **1 s** de survol de la souris ou un **appui long** (tactile), masquée au départ, au clic et à chaque redessin ; bandeau de fin avec le vainqueur et bouton « Rejouer ».

- [ ] **Étape 1 : écrire les tests** (simulation d'événements `InputEventMouseButton`/signaux de boutons) : cliquer une carte directe l'envoie ; carte ciblée → cibles en surbrillance puis clic sur une cible l'envoie ; « Annuler » ; attaque : serviteur prêt puis cible ; pouvoir direct/ciblé/défausse ; clics sans effet quand `locked` ; l'erreur s'affiche puis disparaît après 3 s de `pump` ; l'infobulle n'apparaît ni à 0,9 s ni sans survol, apparaît à 1 s, disparaît à la sortie et au clic, affiche la raison quand le pouvoir est bloqué ; bandeau de fin et « Rejouer » ramène à la configuration et libère la session.
- [ ] **Étape 2 : lancer** — attendu : échec.
- [ ] **Étape 3 : implémenter** (les nœuds ne portent aucune logique de jeu : ils transmettent à la session).
- [ ] **Étape 4 : essai à la main** dans une fenêtre : une partie jusqu'au bout contre 1 IA ; noter tout comportement inattendu et le corriger avant la suite.
- [ ] **Étape 5 : relancer toutes les suites, commit** `✨ Godot : interactions, infobulle du pouvoir et fin de partie`.

---

### Tâche 7 : parties automatiques, captures et clôture

**Fichiers :**
- Créer : `apps/godot/test/suites/autoplay_suite.gd`
- Modifier : `apps/godot/README.md`, `README.md` racine, `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md` (statut), `docs/art-guide.md` (note sur le futur emplacement `apps/godot/assets/art/`)

- [ ] **Étape 1 : écrire `autoplay_suite.gd`** : pour 2, 3 et 4 joueurs et plusieurs graines, un « humain scripté » joue des parties entières **à travers la session** (il choisit son peuple, puis à chaque tour utilise `click_hand`, `click_minion`, `click_power`, `click_step` en s'aidant de `Ai.choose_action` pour décider quoi cliquer), avec `pump` à grands pas pour dérouler le rejeu : toutes les parties se terminent, aucune erreur d'action n'est affichée sauf cas prévus, le chrono ne bloque jamais (une partie où l'humain ne fait rien se termine par des `timeout`), aucune carte n'est jouée en double. Ajouter un cas « humain éliminé » (partie qui continue entre IA).
- [ ] **Étape 2 : lancer, corriger la session ou l'interface** jusqu'au vert ; relever la durée totale de `npm run godot:test` (cible : moins de 3 minutes).
- [ ] **Étape 3 : captures finales** (2, 3, 4 joueurs, mode ciblage, infobulle visible, bandeau de fin) ; les examiner une à une.
- [ ] **Étape 4 : documentation** : README du projet Godot (lancer le jeu : `godot --path apps/godot`, architecture `game/` + `ui/`, comment tester), statut du design (étape 2 terminée), note dans le guide des illustrations.
- [ ] **Étape 5 : revue finale** de l'ensemble de la branche par un relecteur indépendant (modèle le plus capable), correction des constats importants avec un test qui échoue d'abord ; commit `📝 Godot : interface jouable et documentation`.
