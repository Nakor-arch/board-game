# Guide des illustrations HexFight

Les images vont dans `apps/web/public/art/` (servies telles quelles). Sans image, le jeu affiche un substitut (dégradé à la couleur du peuple et symbole) : on peut donc ajouter les illustrations une par une.

| Quoi | Fichier | Taille conseillée |
|---|---|---|
| Illustration d'une carte ou d'un serviteur | `cards/<id-de-carte>.webp` | 512 × 384 px (4:3) |
| Créature d'un serviteur (détourée, fond transparent) | `creatures/<id-de-carte>.webp` | 256 × 256 px |
| Texture de la zone de table d'un peuple | `tables/<id-de-peuple>.webp` | 1600 × 900 px (le bord du joueur en haut de l'image est le plus visible, le fond s'estompe vers le centre) |
| Portrait d'un héros / peuple | `peoples/<id-de-peuple>.webp` | 256 × 256 px (carré, rogné en cercle) |
| Dos de carte | `card-back.webp` | 256 × 358 px |

- La **créature** est celle qui se matérialise sur la carte posée sur la table (elle est affichée en rond, rognée au centre) ; l'**illustration de carte** (`cards/`) sert pour la carte en main et pour la carte grisée sur la table. Seuls les serviteurs ont une créature (pas les sorts).
- Format **WebP** uniquement, noms en minuscules comme les ids du moteur (`recrue`, `seigneur-orque`, `rejeton`…).
- Les ids de cartes sont dans `packages/hexfight/src/cards.ts`, ceux des peuples dans `packages/shared/src/peoples.ts` (`sylvains`, `fermiers`, `nains`, `nomades`, `marchands`, `orques`).
- Le centre de l'image doit rester lisible : la zone est rognée (`object-fit: cover`) et, pour les serviteurs du plateau et les portraits, découpée en cercle.
- `npm run art:check` liste les illustrations présentes et celles qui manquent.
