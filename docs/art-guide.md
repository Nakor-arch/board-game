# Guide des illustrations HexFight

Les images vont dans `apps/godot/assets/art/` (importées par Godot ; relancer `npm run godot:web` pour l'export web). Sans image, le jeu affiche un substitut (dégradé à la couleur du peuple et symbole) : on peut donc ajouter les illustrations une par une.

| Quoi | Fichier | Taille conseillée |
|---|---|---|
| Illustration d'une carte ou d'un serviteur | `cards/<id-de-carte>.webp` | 512 × 384 px (4:3) |
| Créature d'un serviteur (détourée, fond transparent) | `creatures/<id-de-carte>.webp` | 256 × 256 px |
| Texture de la zone de table d'un peuple | `tables/<id-de-peuple>.webp` | 1024 × 1024 px, carrée : elle recouvre tout le disque de la table et seul le secteur du joueur est visible, fondu dans le bois (mode multiplication : préférer des teintes claires à moyennes) |
| Table ronde : dessus en bois | `table/surface.webp` | 2048 × 2048 px, disque de rayon 900 centré, transparent autour |
| Table ronde : bord | `table/rim.webp` | 2048 × 2048 px, anneau du rayon 880 au rayon 978, centre transparent |
| Table ronde : ombre portée | `table/shadow.webp` | 2048 × 2048 px, ombre noire à fond transparent (affichée à 1,45 × la table) |
| Sol de la pièce (se répète) | `table/room.webp` | 2048 × 2048 px, parquet sans couture |
| Portrait d'un héros / peuple | `peoples/<id-de-peuple>.webp` | 256 × 256 px (carré, rogné en cercle) |
| Dos de carte | `card-back.webp` | 256 × 358 px |

- La **créature** est celle qui se matérialise sur la carte posée sur la table (elle est affichée en rond, rognée au centre) ; l'**illustration de carte** (`cards/`) sert pour la carte en main et pour la carte grisée sur la table. Seuls les serviteurs ont une créature (pas les sorts). **Sans fichier `creatures/<id>.webp`, le jeu affiche un personnage 3D généré en code** (`apps/godot/visual/figure*.gd`, une recette par serviteur dans `figure_recipes.gd`, rendu une fois au démarrage, cadré en buste) ; déposer une illustration la remplace, serviteur par serviteur.
- Format **WebP** uniquement, noms en minuscules comme les ids du moteur (`recrue`, `seigneur-orque`, `rejeton`…).
- Les ids de cartes sont dans `packages/hexfight/src/cards.ts`, ceux des peuples dans `packages/shared/src/peoples.ts` (`sylvains`, `fermiers`, `nains`, `nomades`, `marchands`, `orques`).
- Le centre de l'image doit rester lisible : la zone est rognée (`object-fit: cover`) et, pour les serviteurs du plateau et les portraits, découpée en cercle.
- `npm run art:check` liste les illustrations présentes et celles qui manquent.


## Godot

L'interface Godot charge les illustrations depuis `apps/godot/assets/art/<genre>/<id>.webp` (même nommage que ci-dessus). Les quatre images de la table y sont déjà.
