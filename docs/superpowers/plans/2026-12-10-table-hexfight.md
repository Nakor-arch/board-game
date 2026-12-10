# Table HexFight visuelle — plan d'implémentation (étape 3 bis)

> **Pour les agents :** sous-compétence obligatoire : superpowers:executing-plans. Cases `- [ ]`.

**Objectif :** habiller HexFight en table de jeu : feutre, adversaires en haut (gauche/centre/droite selon leur nombre) avec dos de cartes et médaillon de héros, plateau, main du joueur face visible en éventail, cartes avec zone d'illustration, et un pipeline d'illustrations remplaçables.

**Architecture :** HTML/CSS uniquement, dans `apps/web/src/games/hexfight/` (`art.ts` nouveau, `views.ts` et `hud.ts` modifiés, `style.css`). Moteur et interactions (`interaction.ts`) inchangés.

**Spec :** design validé dans la conversation (voir `2026-12-10-hexfight-design.md`, section « Table visuelle »).

## Contraintes globales

- Aucun changement dans `packages/*`. Tous les tests existants restent verts ; les repères DOM existants sont conservés (`.hf-card[data-hand-index]`, `.hf-minion[data-uid]`, `.hf-hero[data-player]`, `.hf-player[data-player]` avec `--c`, `#hero-power`, `#next-step`, `#cancel-mode`, `#timer`, `.hf-log li`, `#replay`, `.hf-choice`).
- Aucune information cachée dans le DOM : un adversaire n'affiche que des dos de cartes en nombre égal à `handSize`.
- Illustrations : `apps/web/public/art/cards/<id>.webp`, `art/peoples/<id>.webp`, `art/card-back.webp`. Image absente ou en erreur → substitut (dégradé à la couleur du peuple + symbole) ; le jeu reste complet.
- Animations CSS seulement, désactivées sous `prefers-reduced-motion`.
- Commits : gitmoji sans préfixe, trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

### Tâche 1 : pipeline d'illustrations
- `art.ts` : `cardArtUrl(id)`, `peopleArtUrl(id)`, `CARD_BACK_URL`, `PEOPLE_GLYPH`, `artEl(url, { color, glyph, cls })` → `div.hf-art` (fond de substitut) contenant une `<img>` retirée sur erreur.
- `scripts/art-check.ts` (exécuté par `npm run art:check` via `vite-node`) : liste cartes, jetons, peuples et dos présents/manquants dans `apps/web/public/art/`.
- `docs/art-guide.md` : tailles (cartes 512×384, portraits 256×256, dos 256×358), format webp, convention de noms, liste des ids.
- Tests : `artEl` produit l'`img` avec la bonne URL ; une erreur de chargement la retire (classe `fallback`).

### Tâche 2 : éléments visuels
- `views.ts` : carte (coût, zone d'art, nom, texte, stats en coins), serviteur (jeton rond avec art, attaque/vie en badges, bordure Provocation), dos de carte `div.hf-back`.
- Médaillon de héros dans `hud.ts` (portrait, PV, armure, mana, nombre de cartes).

### Tâche 3 : disposition de table
- `hud.ts` : sièges adverses `hf-seat left|center|right` (1 adversaire : centre ; 2 : gauche, droite ; 3 : gauche, centre, droite), éventail de dos, plateau adverse ; mon plateau, barre héros/pouvoir/étape/deck (pile avec compteur), ma main en éventail (rotation et survol).
- `style.css` : feutre, éventail, responsive (empilement sous 800 px), `prefers-reduced-motion`.
- Tests : disposition par nombre d'adversaires, nombre de dos = `handSize`, absence d'ids de cartes adverses, éventail de ma main (`--i`, `--n`).

### Tâche 4 : vérification
- `npx vitest run`, `tsc`, `npm run build`, capture d'écran Chrome headless si disponible, README (section illustrations).
