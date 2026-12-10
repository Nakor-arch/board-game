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

- `packages/engine` : moteur de règles pur (TypeScript, sans DOM ni réseau) : plateau, peuples, actions, vues par joueur (coffre invisible), IA.
- `apps/web` : interface web (Vite, plateau en SVG) pour le mode solo contre 1 à 3 IA.
- `docs/regles-et-peuples.html` : livret de règles. `docs/superpowers/` : conception et plan.

## Suite

Le serveur et les salles en ligne (lien d'invitation) viennent dans un second plan. L'adresse du serveur devra être configurable pour passer ensuite sur un serveur personnel.
