# Plateau construit par les joueurs — plan d'implémentation

> Exécuté en natif. Spec : `docs/superpowers/specs/2026-12-09-boardgame-design.md` (Évolution 2).

**Goal:** remplacer plateau généré + brouillard + difficultés par piles de cases, plateau borné, tour en 3 étapes de 10 s.

## Tâches
1. **Moteur : géométrie et état** — grille bornée (conversion lignes décalées/axial, `inBounds`, `placementSpots`), état (`piles`, `phase`, `drawn`, `boardCols/Rows`), départs éloignés, suppression du brouillard (`vision`, `explored`, `known`) et de `difficulty`. Tests : bornes, départs distants, spots adjacents et dans les limites.
2. **Moteur : actions d'étape** — `drawTile`, `placeTile`, `nextStep`, `timeout` par étape, filtrage des actions par étape (recrutement seulement à l'étape 2, expansion/attaque seulement à l'étape 3), production et reset d'étape en début de tour. Tests : pose obligatoire, refus hors bornes/non adjacent/hors étape, timeouts, piles vides.
3. **Moteur : vue et IA** — `viewFor` sans filtrage de cases, avec nombre de cartes par pile ; IA qui joue les trois étapes ; simulation de parties complètes à 2, 3, 4 joueurs.
4. **Interface** — plateau borné avec cases libres grisées et spots de pose, bandeau d'étape et chrono 10 s par étape, choix de pile, recrutement, conquête ; suppression des niveaux de difficulté.
