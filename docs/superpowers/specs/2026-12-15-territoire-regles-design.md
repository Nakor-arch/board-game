# HexFight — mode « territoire » (terraformation, paliers, nourriture) — conception

Source des règles : l'artefact « HexFight — catalogue des cartes », section « Règles : terraformation, paliers et nourriture » (version du 15/12/2026). Ce document fixe ce que le moteur Godot doit faire ; les points marqués **[mon choix]** sont des décisions que je prends faute de précision dans les règles, à corriger par Julien.

## But
La grille hexagonale de la table devient le jeu : chaque joueur étend son territoire case par case avec ses créatures, se bat au contact et gagne en éliminant les autres capitales. Les cartes, les peuples, les pouvoirs de héros et toute l'interface visuelle existante (cartes illustrées, figurines, tuiles par peuple, bords) sont conservés.

## Hors périmètre
- Aucun changement du moteur TypeScript (`packages/hexfight`) : il reste comme archive de l'ancien jeu (approche 1 retenue). Les tests de parité avec lui sont retirés du côté Godot.
- Effet du palier 10 cases (« à définir par peuple ») : pas d'effet au départ, un point d'accroche dans le code seulement.
- Équilibrage fin (seuils, decks) : constantes réglables, pas de simulation d'équilibre dans ce chantier.

## Les règles (tirées de l'artefact)
**Plateau.** La grille de `Sectors.grid()` (cases hexagonales pointe en haut) est le plateau (≈ 50 à 60 cases). Chaque case est **neutre**, **en terraformation** (une créature vient d'y être posée) ou **terraformée** pour un peuple (donc un joueur). Au départ tout est neutre sauf la **case de capitale** de chaque joueur (terraformée, 30 PV, ne se convertit jamais). La capitale est posée sur la case la plus proche de la place du joueur à table (`Sectors.anchor`) ; le héros y est affiché.

**Terraformer.** Une créature (de son peuple ou neutre) se pose sur une case **neutre adjacente à l'une de ses cases terraformées** : la case passe en terraformation. Au début du tour suivant du joueur, si la créature est toujours en vie sur la case elle devient terraformée, sinon elle redevient neutre. **Une seule nouvelle terraformation par tour** ; les autres créatures se posent sur des cases déjà terraformées. Une case terraformée reste au joueur même si la créature meurt ou part.

**Se déplacer et attaquer (choix de Julien).** Une créature se déplace d'**une case adjacente libre** par tour et attaque une créature ou une capitale **adjacente** (une attaque par tour ; déplacement puis attaque, ou l'inverse, **[mon choix]**). Une créature posée ne bouge ni n'attaque avant le tour suivant, sauf Charge (et le pouvoir Saut des Nomades). Entrer sur une case neutre y lance une terraformation (compte dans la limite d'une par tour).

**Prendre une case ennemie.** Case vide : la créature qui y entre la rend neutre et lance la terraformation à son peuple (conversion au début de son tour suivant). Case occupée : on ne peut pas y entrer, on attaque l'occupant ; s'il meurt la case est vide au prochain mouvement. Case en terraformation ennemie : si une créature ennemie y entre ou tue la créature qui la convertit, la conversion est annulée (case neutre), et l'entrant lance la sienne **[mon choix, cohérent avec « case vide »]**. La capitale s'attaque comme un héros.

**Provocation (précisée par Julien : « un barrage autour du territoire »).** Les cases adjacentes à une créature avec Provocation sont **interdites aux créatures ennemies** : elles ne peuvent ni y entrer ni y lancer une terraformation. Pour passer, il faut d'abord tuer la Provocation (qui reste attaquable au contact). Ce barrage remplace la règle actuelle de cible obligatoire. Les cases déjà occupées par une créature ennemie ne sont pas expulsées : elles restent, mais ne peuvent plus avancer vers une case de la zone. Une Provocation placée sur une case ennemie en terraformation n'annule pas la conversion déjà en cours. **[mon choix : les deux dernières phrases]**

**Case isolée (précisée par Julien).** Une case qui n'est pas une capitale et dont **tous les voisins sont terraformés** prend le peuple qui l'entoure s'ils sont tous du même peuple ; s'ils appartiennent à **deux peuples ou plus**, elle devient neutre. Le bord du plateau compte comme un mur (il ne compte pas comme un peuple). Les cases voisines neutres ou en terraformation empêchent l'isolement. La règle s'applique à chaque changement de propriétaire de case (conversion en début de tour, annulation, conquête) jusqu'à stabilité, et le territoire et les paliers sont recalculés ensuite. Une créature qui se trouve sur la case reste dessus. **[mon choix : bord = mur, recalcul jusqu'à stabilité, créature conservée]**

**Sorts, cris de guerre, pouvoirs.** Inchangés dans leurs effets ; les cibles de héros (« Éclair ») restent **n'importe quel héros adverse, sans contrainte de position** **[mon choix]**. Une invocation (Rejeton, Pousse, Dryade, Floraison) pose la créature sur une case libre **terraformée** du joueur, adjacente au lanceur si possible, sinon la plus proche **[mon choix]** ; sans case libre, l'invocation échoue. Elle ne lance pas de terraformation.

**Territoire et paliers.** Territoire = cases terraformées au peuple du joueur, capitale comprise (les cases en terraformation ne comptent pas). Palier **4** : créatures « de peuple » +1/+1. Palier **7** : +2/+2 au total, et les créatures de peuple à 2 nourriture n'en coûtent plus que 1. Palier **10** : pas d'effet au départ. Les paliers sont une aura : perdre des cases retire le bonus, et une créature dont la vie tombe à 0 par ce retrait meurt. Les neutres (et le jeton Rejeton s'il n'est pas du peuple du joueur) n'en profitent jamais. Une créature « de peuple » = sa carte porte `peopleId` du joueur.

**Nourriture.** 10 par joueur. Créature à 1–3 mana : 1 nourriture ; à 4 mana et plus : 2 ; sorts et Rejeton (coût 0) : 0. Occupée tant que la créature vit. Au palier 7 les créatures de peuple à 2 nourriture passent à 1 (le coût des neutres ne baisse jamais). Si perdre le palier fait dépasser 10, rien ne meurt mais on ne peut plus rien poser **[mon choix]**. Impossible de poser une créature sans nourriture libre.

**Mana, tours, decks.** Mana +1 par tour, maximum 10, comme aujourd'hui. Les deux étapes d'un tour restent « jeu » (poser des cartes, pouvoir de héros) puis « combat » (déplacer, attaquer), 15 s chacune. Deck de **30 cartes** : 15 de peuple et 15 neutres au départ (les peuples n'ont que 3 cartes propres : 5 exemplaires de chacune ; 15 neutres tirés des 13 neutres, doublons autorisés) **[mon choix, réglable]**.

**Fin de partie.** Un joueur dont la capitale tombe à 0 PV est éliminé : ses créatures disparaissent, ses cases deviennent neutres **[mon choix, remplace la conquête de secteur actuelle]**. Victoire = dernier joueur en vie. Limite de 20 tours conservée : à son terme, le plus grand territoire l'emporte, puis les PV de capitale **[mon choix]**.

## Précisions (issues de la relecture par un constructeur indépendant)
Déjà tranché par le code ou la conversation :
- **Contre-attaque** : comme aujourd'hui (`actions.gd::_attack`), la créature attaquée rend ses dégâts à l'attaquant ; une capitale ne contre-attaque pas et n'attaque pas (les héros n'ont pas d'arme). Armure et pouvoirs de héros inchangés.
- **Draft** : conservé tel quel (choix du peuple), le deck de 30 cartes est construit ensuite par `Decks.build_deck` ; seul le contenu du deck change.
- **Joueurs** : toujours de 2 à 4 ; chaque capitale est la case de `Sectors.cells(pos, n)` la plus proche du siège, et les zones des sièges ne partagent aucune case (déjà testé), donc deux capitales ne tombent jamais sur la même case.
- **Tests existants** : les tests de cartes, d'effets, de vues, de refus et de sessions sont adaptés (pas réécrits à zéro) ; seuls les tests de parité avec le TypeScript sont retirés.

Mes choix (mineurs, un constructeur pourrait les faire seul) :
- **Phases** : poser des cartes, jouer un sort ou le pouvoir de héros = étape « jeu » ; déplacer et attaquer = étape « combat ». Charge et pouvoir Saut des Nomades (« peut attaquer même invoqué ») rendent la créature utilisable dès l'étape de combat du tour où elle est posée ; Saut n'ajoute ni portée ni déplacement.
- **Effets de cartes** : sorts et cris de guerre restent globaux (aucune portée) : « créature alliée » = n'importe laquelle des siennes, « toutes les créatures adverses » = tout le plateau.
- **Une créature par case** ; une créature neutre appartient au joueur qui la pose.
- **Limite d'une terraformation par tour atteinte** : un déplacement vers une case neutre reste permis mais ne lance aucune terraformation (la case reste neutre) ; une créature qui quitte sa case en terraformation la rend neutre.
- **Case neutre occupée** (conversion ennemie annulée alors que la créature adverse est encore dessus) : elle reste occupée jusqu'à ce que la créature parte ou meure ; personne n'y entre tant qu'elle y est.

## Approches étudiées
1. **Nouveau moteur Godot remplaçant l'ancien (retenue par Julien)** : le plus rapide, le jeu est encore en évolution ; on perd la parité TS et les anciennes parties de référence.
2. Interrupteur « classique / territoire » : garde l'ancien jeu et ses 95 000 contrôles, mais double le travail et la complexité du code.
3. Écrire d'abord les règles en TypeScript, puis Godot : garde la parité, mais deux moteurs et deux IA à tenir pendant que les règles bougent.

## Ce qui change dans le code (Godot, `apps/godot`)
- **Moteur** (`engine/`) : l'état gagne `cells` (propriétaire, état, occupant, minuteur de conversion, par case de `Sectors.grid`), les créatures gagnent `cell`, le joueur gagne `capital` et `food`. Nouveau module de plateau (voisinage hexagonal, cases adjacentes, distance). `actions.gd` : `playCard` prend une case ; nouvelles actions `move` et `attack` par adjacence. `turn.gd` : conversion des cases au début du tour, recalcul des paliers. `effects.gd` : invocations sur des cases, retrait de l'aura. `options.gd` (liste des actions valides, utilisée par l'IA et l'interface), `view.gd`, `from_view.gd`, `decks.gd`, `config.gd`.
- **IA** (`engine/ai.gd`) : refaite pour poser vers l'ennemi, étendre le territoire, avancer vers la capitale la plus proche, attaquer au contact (priorité aux coups mortels et aux capitales).
- **Session et interface** (`game/session.gd`, `game/interaction.gd`, `ui/game_screen.gd`, `ui/table_view.gd`) : choisir une carte puis une case (cases valides surlignées), sélectionner une créature puis une case voisine ou une cible adjacente, marqueur « en terraformation », tuile de la case selon son propriétaire (le shader reçoit une petite texture de propriétaires par case au lieu des secteurs en angle ; les bords gardent la logique actuelle avec les peuples initiaux), compteur de territoire et de nourriture. Les secteurs en angle ne servent plus qu'à placer les sièges et les capitales.
- **Tests** : nouvelles suites pour le plateau, la terraformation, le mouvement et le combat, les paliers, la nourriture, l'élimination ; l'autoplay (parties complètes entre IA) garde son rôle de garde-fou ; les suites de parité et la génération de `golden` côté TypeScript sont retirées pour le moteur (le golden visuel reste).
- **Documentation** : README, artefact du catalogue (règles), `docs/`.

## Découpage en plans (chacun livrable et testable seul)
1. **Plateau et règles de base** : cases, capitales, pose/terraformation, déplacement, combat au contact, Provocation, élimination et fin de partie. Testé en moteur seul avec une IA minimale.
2. **Nourriture, paliers, decks de 30** : coûts, capacité, aura 4/7, retrait d'aura, decks.
3. **IA** : parties complètes IA contre IA stables (aucune partie bloquée, fin avant la limite dans la plupart des cas).
4. **Session, interaction et rendu** : saisie par cases, propriétaires de cases au shader, marqueurs, panneau territoire/nourriture, export web.

## Questions laissées au constructeur
Représentation exacte des cases (index dans `Sectors.grid()` ou coordonnées axiales), formule de l'ordre d'IA, forme de la texture de propriétaires du shader, messages de refus.
