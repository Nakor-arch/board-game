# Table 3D et serviteurs en figurines — design (approuvé le 2026-12-14)

**But** : plus de réalisme. La table ronde devient une scène 3D (bois, épaisseur, lumière, ombres) ; les serviteurs sont des figurines 3D posées dessus.

**Approches considérées** : (A) vue de dessus avec léger angle, interface 2D inchangée ; (B) vue très inclinée, tout reprojeté ; (C) = A + serviteurs en 3D. Choix : **C**, caméra inclinée d'environ 32° (réglable).

**Parti pris**
- `SubViewport` 3D derrière l'interface (remplace salle, ombre, dessus, bord en images). Caméra en perspective ; la table est étirée en profondeur de 1/cos(inclinaison) pour paraître ronde à l'écran : la géométrie de `Sectors` (plateaux, avatars) reste valable.
- Projection écran→table calculée en code (`visual/table_scene.gd`, fonctions pures testables sans rendu).
- Secteurs de peuple : shader spatial sur le dessus, avec éclat à la conquête.
- Serviteurs : `MinionView` (2D) reste le nœud de mise en page, de clic, d'infobulle et d'animation (élan, matérialisation) ; il devient transparent, avec une pastille attaque/vie. La figurine 3D suit son rectangle chaque image. Anneau au pied : prêt (vert), sélectionné, cible. Épuisé : figurine atténuée. Mort : la figurine s'efface.
- Nom : infobulle. Étiquettes Prov./épuisé/prêt : portées par la figurine (bouclier de recette, atténuation, anneau).
- Les rendus en image des figurines (`FigureBaker`) restent pour la main et le draft.

**Hors périmètre** : textures de secteur par peuple (`assets/art/tables`, absentes), animations de figurines, figurines générées (leur remplacement viendra plus tard).
