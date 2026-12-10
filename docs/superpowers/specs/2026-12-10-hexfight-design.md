# HexFight + accueil multi-jeux — conception

> Nom de travail corrigé : **HexFight** (l'utilisateur a écrit « HexFigth », je suppose une faute de frappe).

## Intention

Le projet accueille aujourd'hui un seul jeu, SmallCatan (plateau hexagonal construit par les joueurs, 2 à 4 joueurs, solo contre IA). On ajoute un second jeu, **HexFight**, un jeu de cartes de type Hearthstone, et une **page d'accueil** où l'on choisit entre les deux.

Le lien entre les deux jeux : **les mêmes six peuples** (Sylvains, Fermiers, Nains, Nomades, Marchands, Orques). Un peuple garde son identité (nom, thème, couleur, style de jeu) mais ses règles sont réécrites pour chaque jeu. L'utilisateur voulait aussi un jeu à **jusqu'à 4 joueurs** plutôt qu'un duel.

## Objectifs

- Accueil avec deux entrées : SmallCatan et HexFight.
- HexFight jouable en solo contre 1 à 3 IA, 2 à 4 joueurs au total.
- Choix du peuple avant la partie, comme dans SmallCatan : 3 peuples tirés au hasard, pas deux fois le même peuple.
- Chaque peuple a un pouvoir de héros et un **deck imposé** (pas d'écran de construction dans cette version).
- Même architecture de moteur que SmallCatan, pour que le mode en ligne futur serve les deux jeux avec un seul contrat.

## Non-objectifs (pour l'instant)

- Construction de deck, collection, cartes à débloquer.
- Équipes 2 contre 2.
- Mode en ligne (plan suivant, commun aux deux jeux).
- Animations et direction artistique poussées (« style basique pour l'instant »).

## Anti-objectifs

- Ne jamais casser SmallCatan : son comportement et ses tests restent identiques après le refactoring.
- Ne pas importer les règles de plateau de SmallCatan (terrain, banque, saut de case) dans HexFight.

## Contraintes

- Monorepo npm workspaces, TypeScript strict, Vitest, Vite (inchangés).
- Moteur pur sans DOM, hasard à graine stocké dans l'état, `applyAction` / `viewFor` / `stateFromView` (contrat identique à SmallCatan).
- Hébergement local sur le Mac de l'utilisateur, adresse du serveur configurable plus tard (inchangé).
- Messages de commit : gitmoji sans préfixe conventionnel, trailer `Co-Authored-By` (voir CLAUDE.md global).

## Approches envisagées

1. **Un paquet par jeu plus un socle commun `packages/shared`** (choisie) : isole les jeux, un seul contrat pour le futur serveur ; coût : petit refactoring des imports de SmallCatan.
2. Une application web par jeu : duplique le choix de peuple et la configuration, pas d'accueil commun ; écartée.
3. Un moteur unique avec un type de jeu : couple les deux jeux, chaque règle risque de casser l'autre ; écartée.

Choisie sur recommandation de Claude, sans objection de l'utilisateur.

## Architecture

```
packages/shared      identité des peuples + tirage de 3 offres sans doublon
packages/engine      SmallCatan (règles inchangées, s'appuie sur shared)
packages/hexfight    moteur HexFight (nouveau)
apps/web             accueil + un dossier par jeu (src/games/smallcatan, src/games/hexfight)
```

- `shared` exporte `PeopleId`, `PEOPLE_IDS`, `PeopleIdentity { id, name, color, tagline }` (identité seulement) et `drawOffers(rng, taken)` déplacé depuis `engine/draft.ts`. Le générateur à graine (mulberry32) y est aussi, car les deux moteurs l'utilisent.
- `engine` garde `PeopleDef` (règles de plateau) et le complète avec l'identité venant de `shared`.
- `hexfight` définit pour chaque peuple : pouvoir de héros, deck.
- Accueil : routage par hash (`#/`, `#/smallcatan`, `#/hexfight`), un registre de jeux `{ id, titre, description, monter(conteneur) }`. Pas de bibliothèque de routage.

## Règles de HexFight (mes propositions, à valider)

**Partie** : 2 à 4 joueurs, chacun pour soi. Le dernier héros en vie gagne. Limite de 20 tours de table : au-delà, le héros qui a le plus de points de vie gagne (égalité : le plus de serviteurs).

**Héros** : 30 points de vie, pouvoir de héros (voir plus bas).

**Mana** : 1 au premier tour du joueur, +1 par tour jusqu'à 10. Le mana se recharge entièrement à chaque tour.

**Main et deck** : deck de 20 cartes imposé par peuple, mélangé avec la graine. Main de départ de 3 cartes, 1 pioche par tour. Main limitée à 7 cartes (la carte piochée en trop est détruite). Deck vide : le joueur perd 1 point de vie à chaque pioche (pas de fatigue croissante).

**Cartes** :
- **Serviteur** : coût, attaque, vie. Un serviteur ne peut pas attaquer le tour où il est invoqué (sauf **Charge**). 5 serviteurs maximum par joueur.
- **Sort** : coût, effet immédiat (dégâts ciblés, soin, pioche, amélioration).
- Mots-clés : **Provocation** (un adversaire qui vous attaque doit d'abord attaquer vos serviteurs avec Provocation), **Charge**, **Cri de guerre** (effet quand le serviteur est joué).
- Les effets « zone » touchent un adversaire choisi, ou tous les adversaires quand c'est écrit.

**Tour d'un joueur**, trois étapes avec un compte à rebours, comme SmallCatan :
1. **Pioche** (automatique, mana mis à jour).
2. **Jeu** : jouer des cartes, utiliser le pouvoir de héros (2 mana, une fois par tour).
3. **Combat** : chaque serviteur capable d'attaquer attaque une fois, un héros ou un serviteur adverse.

Durées (mon choix) : pioche instantanée, jeu 15 s, combat 15 s (modifié le 2026-12-10, constante `STEP_SECONDS`). Fin du temps : l'étape suivante démarre, aucune action forcée.

**Élimination** : un héros à 0 point de vie est éliminé, sa main, son deck et ses serviteurs disparaissent.

**Pouvoirs de héros** (2 mana, inspirés des traits de SmallCatan) :

| Peuple | Pouvoir | Style |
|---|---|---|
| Orques | +1 attaque à un serviteur allié jusqu'à la fin du tour | agressif |
| Fermiers | soigne 2 points de vie à un héros ou serviteur allié | soutien |
| Nains | +2 armure au héros (absorbe les dégâts avant la vie) | défensif |
| Nomades | un serviteur allié peut attaquer ce tour même invoqué | tempo |
| Marchands | défausse 1 carte, pioche 1 carte | pioche |
| Sylvains | invoque un Rejeton 1/1 | croissance |

**Decks imposés** : 20 cartes par peuple, soit 12 serviteurs, 5 sorts et 3 cartes signature du peuple, avec une courbe de coût de 1 à 7 mana. La liste exacte est laissée au plan.

**IA** (comme SmallCatan, une action à la fois) : jouer les cartes les plus chères possibles, attaquer les serviteurs à Provocation puis le héros adverse le plus faible.

## Étapes de livraison

1. **Socle et accueil** : `packages/shared`, accueil, SmallCatan inchangé dans `apps/web/src/games/smallcatan`. HexFight apparaît dans l'accueil avec « bientôt ».
2. **Moteur HexFight** : règles, decks, IA, vues cachées, tests.
3. **Interface HexFight** : choix du peuple, plateau de cartes, étapes et compte à rebours.
4. **Mode en ligne** : salles, lien d'invitation, serveur, pour les deux jeux.

## Décisions prises suite à la relecture (mes choix)

- **Valeurs provisoires** : tous les chiffres des règles (points de vie, mana, limite de tours, chronos, taille de main, nombre de serviteurs) vivent dans un seul fichier de constantes, et les cartes et effets sont décrits comme des données, pour changer l'équilibrage sans toucher au moteur.
- **Un plan par étape** : on écrit et on exécute d'abord le plan de l'étape 1 (socle et accueil), puis celui de l'étape 2, etc. Dans l'étape 1, l'entrée « HexFight » de l'accueil est la vraie entrée du registre de jeux, avec un écran « bientôt » provisoire à la place du jeu.
- **Combat entre serviteurs** : les deux serviteurs se blessent mutuellement (riposte), comme Hearthstone. Une attaque sur un héros ne déclenche pas de riposte.
- **Provocation à plusieurs** : elle protège le joueur qui la porte, ses serviteurs avec Provocation doivent être attaqués avant son héros et ses autres serviteurs. Les autres adversaires restent attaquables normalement.
- **Fin du temps** : l'étape suivante démarre sans action forcée. Un joueur qui laisse passer les chronos ne perd rien d'autre.

## Statut

- Étape 1 (socle et accueil) : livrée.
- Étape 2 (moteur HexFight) : livrée.
- Étape 3 (interface HexFight) : livrée.
- Étape 4 (mode en ligne) : à planifier.

## Ce qui est laissé au constructeur

- Liste exacte des cartes de chaque deck et leurs valeurs, selon les contraintes ci-dessus.
- Structure interne du moteur (suivre celle de SmallCatan : `actions`, `turn`, `view`, `fromView`, `ai`, `options`).
- Style visuel (basique : cartes en HTML/CSS, pas de graphismes).

## Questions ouvertes pour l'utilisateur

- Valider les règles ci-dessus (mana, 30 points de vie, 20 tours maximum, chronos).
- Nom définitif : HexFight est utilisé partout, un simple texte à changer.

## Table visuelle (ajout du 2026-12-10)

Validé par l'utilisateur : ambiance table de jeu (feutre, adversaires en haut avec dos de cartes, plateau, main en éventail face visible), cartes avec zone d'illustration. Les illustrations seront travaillées ensuite : pipeline `apps/web/public/art/` avec substituts générés, guide `docs/art-guide.md`, commande `npm run art:check`. Détails dans `docs/superpowers/plans/2026-12-10-table-hexfight.md`.

## Lecture des actions et animations (ajout du 2026-12-10)

Le contrôleur enregistre chaque action appliquée avec l'état qui suit (`Frame`) ; l'interface les rejoue une par une (`playback.ts`), avec pauses et animations (`anim.ts`, durées dans `PACE`). Pendant la lecture, les clics sont bloqués et le chrono est arrêté. Une carte posée reste sur la table, grisée, et la créature se matérialise dessus ; en attaque, la créature file vers sa cible puis revient ; des nombres flottants montrent dégâts et soins.
