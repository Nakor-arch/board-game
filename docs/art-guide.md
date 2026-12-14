# Guide des illustrations HexFight

Les images vont dans `apps/godot/assets/art/` (importées par Godot ; relancer `npm run godot:web` pour l'export web). Sans image, le jeu affiche un substitut (dégradé à la couleur du peuple et symbole) : on peut donc ajouter les illustrations une par une.

| Quoi | Fichier | Taille conseillée |
|---|---|---|
| Illustration d'une carte ou d'un serviteur | `cards/<id-de-carte>.webp` | 512 × 384 px (4:3) |
| Créature d'un serviteur (détourée, fond transparent) — **non affichée depuis la table 3D** : voir plus bas | `creatures/<id-de-carte>.webp` | 256 × 256 px |
| Texture de la zone de table d'un peuple | `tables/<id-de-peuple>.webp` | 1024 × 1024 px, carrée : elle recouvre tout le disque de la table et seul le secteur du joueur est visible, fondu dans le bois (mode multiplication : préférer des teintes claires à moyennes) |
| Table ronde : dessus en bois | `table/surface.webp` | 2048 × 2048 px, disque de rayon 900 centré, transparent autour |
| Table ronde : bord | `table/rim.webp` | 2048 × 2048 px, anneau du rayon 880 au rayon 978, centre transparent |
| Table ronde : ombre portée | `table/shadow.webp` | 2048 × 2048 px, ombre noire à fond transparent (affichée à 1,45 × la table) |
| Sol de la pièce (se répète) | `table/room.webp` | 2048 × 2048 px, parquet sans couture |
| Portrait d'un héros / peuple | `peoples/<id-de-peuple>.webp` | 256 × 256 px (carré, rogné en cercle) |
| Dos de carte | `card-back.webp` | 256 × 358 px |

- Les serviteurs sont des **figurines 3D posées sur la table** (`apps/godot/visual/figure*.gd`, une recette par serviteur dans `figure_recipes.gd`, scène de table dans `table_scene.gd`). Une illustration `creatures/<id>.webp` n'est plus utilisée ; pour remplacer une figurine par un vrai modèle 3D (généré), il suffit de changer ce que renvoie `Figure.build(card_id)` (un `Node3D` aux pieds sur y = 0, d'environ 1,6 de haut). L'**illustration de carte** (`cards/`) sert pour la carte en main.
- Format **WebP** uniquement, noms en minuscules comme les ids du moteur (`recrue`, `seigneur-orque`, `rejeton`…).
- Les ids de cartes sont dans `packages/hexfight/src/cards.ts`, ceux des peuples dans `packages/shared/src/peoples.ts` (`sylvains`, `fermiers`, `nains`, `nomades`, `marchands`, `orques`).
- Le centre de l'image doit rester lisible : la zone est rognée (`object-fit: cover`) et, pour les serviteurs du plateau et les portraits, découpée en cercle.
- `npm run art:check` liste les illustrations présentes et celles qui manquent.


## Godot

L'interface Godot charge les illustrations depuis `apps/godot/assets/art/<genre>/<id>.webp` (même nommage que ci-dessus). Les quatre images de la table y sont déjà.

## Gabarits de cartes (cadres)

- Le cadre illustré d'une famille se dépose dans `apps/godot/assets/art/frames/<famille>.webp` (serviteurs) et `<famille>_sort.webp` (sorts), portrait 3:4 (768 × 1024). Fournis : les 7 familles pour les serviteurs, `neutre_sort` pour les sorts ; les sorts des peuples utilisent en attendant le cadre serviteur sans force/vie. Chaque gabarit a sa disposition : zones dans `ui/card_frames.gd` (`LAYOUTS`), à ajouter pour tout nouveau fichier.
- Le gabarit est posé sous le texte et l'illustration : fenêtre d'illustration vide au centre, bandeau de titre en haut avec la gemme de coût à droite, bandeau de type, zone de texte clair, deux emplacements en bas à droite (rond = attaque, écu = vie). Les zones sont les fractions de `CardView.FRAME` : à réajuster si un nouveau gabarit a une autre disposition.
- L'illustration d'une carte est `assets/art/cards/<id>.webp` (paysage, d'environ 1,45 : 1 ; elle est recadrée au centre pour remplir la fenêtre). Sentinelle et le gabarit neutre sont les premiers fournis ; les originaux haute définition restent dans `art-source/` (non versionné).
- Pas encore au gabarit : les mini-cartes de la table, les cartes de peuple (draft et accueil), le dos des cartes.

## Modèles 3D des figurines

- Un modèle fourni se dépose dans `apps/godot/assets/models/<id de la carte>.glb` : il remplace la figurine en formes simples de cette carte (`Figure.model`). Premier fourni : `sentinelle.glb`.
- Le modèle est mis à l'échelle à 1,7 unité de haut, posé sur le socle et tourné vers le centre de la table ; il doit regarder vers +Z dans le fichier. L'animation `Idle_7` (en boucle) est jouée si elle existe.
- Poids : des textures 4096² pèsent 46 Mo (export web et mobile). Réduire les textures à 1024² (5,8 Mo pour la Sentinelle) ; l'original reste dans `art-source/` (non versionné).
- Le métal glTF est ramené à un matériau mat (sans reflets d'environnement il apparaît noir sur la table).

## Socles et badges de mots-clés

- Sous chaque serviteur de la table : la pastille d'attaque (`badges/attaque.webp`) et la pastille de vie (`badges/defense.webp`), communes à toutes les familles ; la pastille de vie est aussi sous l'avatar des joueurs ; au survol, l'infobulle donne l'attaque et les points de vie « restants / totaux ». Le nom n'est plus affiché sur la table.
- Badges Provocation et Charge : `assets/art/badges/provocation.webp` et `charge.webp` (256², fond transparent), posés sur le serviteur invoqué (coin haut gauche du socle) et sur la carte (coin bas gauche de l'illustration).

## Pastilles de coût, force et vie

- `assets/art/badges/{mana,force,vie}_<famille>.webp` (256², fond transparent), 21 images découpées dans la planche `art-source/pastille_mana_sante.png` : mana en haut à droite de la carte, force en bas à gauche, vie en bas à droite, avec le chiffre en blanc cerclé de sombre (`CardView`). Les sorts n'ont que le mana. Elles couvrent les gemmes et emplacements dessinés dans les gabarits de cadres ; sans les trois images d'une famille, l'ancien rendu reste.
- Sur la table, seule la pastille de vie est affichée sous le serviteur.
- Un modèle sans squelette ni animation reste figé dans la pose du fichier (une pose en T garde les bras écartés sur la table) : fournir un modèle animé. L'animation de repos est « Idle_7 » ou, à défaut, la première dont le nom commence par « Idle ».

