# Board Game

Jeu de plateau tour par tour sur hexagones, inspiré de Catan et Small World : peuples à pouvoirs spéciaux, ressources, coffre-fort pour bluffer, combats, échanges et déclin. Le plateau est construit par les joueurs : à chaque tour, terraformation (on pioche une case dans l'une des 3 piles et on la pose), recrutement, puis conquête, 10 secondes par étape.

## Lancer

```bash
npm install
npm run dev      # http://localhost:5173
npm test         # tests du moteur et de l'interface
npm run build    # vérification des types et build de production
```

## Structure

- `packages/shared` : identité des peuples (nom, couleur, thème), tirage de 3 peuples sans doublon et hasard à graine, partagés par tous les jeux.
- `packages/engine` : moteur de SmallCatan — moteur de règles pur (TypeScript, sans DOM ni réseau) : plateau, peuples, actions, vues par joueur (coffre invisible), IA.
- `packages/hexfight` : moteur de HexFight (jeu de cartes 2 à 4 joueurs, chacun pour soi), pur et sans interface : cartes, decks imposés par peuple, pouvoirs de héros, tour (pioche, jeu, combat), vues cachées (`viewFor`), validation d'action (`checkAction`) et IA (`chooseAction`). Tous les chiffres d'équilibrage sont dans `src/config.ts`, les cartes dans `src/cards.ts`, les decks dans `src/decks.ts`.
- `apps/web` : interface web (Vite). Une page d'accueil (`#/`) liste les jeux ; SmallCatan (`#/smallcatan`, plateau en SVG, solo contre 1 à 3 IA) vit dans `src/games/smallcatan`. HexFight (jeu de cartes, `#/hexfight`, solo contre 1 à 3 IA) vit dans `src/games/hexfight` : configuration, choix du peuple, table de jeu avec actions faisables surlignées, chrono de 15 s par étape (jeu, combat).

### Ajouter un jeu

Créer `apps/web/src/games/<jeu>/index.ts` qui exporte `mount(root): () => void` (la fonction renvoyée nettoie tout : chrono, écouteurs, DOM), puis ajouter une entrée dans `apps/web/src/games/registry.ts`.
- `docs/regles-et-peuples.html` : livret de règles. `docs/superpowers/` : conception et plan.

## Suite

Le serveur et les salles en ligne (lien d'invitation) viennent dans un second plan. L'adresse du serveur devra être configurable pour passer ensuite sur un serveur personnel.

## Illustrations de HexFight

Les images (cartes, portraits de peuples, dos de carte) se déposent dans `apps/web/public/art/` ; sans image, un substitut est affiché. Une carte posée reste sur la table, grisée, et la créature (`creatures/<id>.webp`) se matérialise dessus. Voir `docs/art-guide.md` (tailles, noms) et lancer `npm run art:check` pour lister les illustrations manquantes.

## HexFight sous Godot (en cours)

HexFight passe sous Godot (style plus poussé, application mobile). Le moteur de règles et l'IA sont déjà portés en GDScript avec une preuve de parité contre le moteur TypeScript : voir `apps/godot/README.md`. Une interface Godot jouable existe (`godot --path apps/godot`), avec la table ronde, les animations et les ambiances. L'interface web actuelle reste en ligne jusqu'à l'intégration web de la version Godot (étape 4).
