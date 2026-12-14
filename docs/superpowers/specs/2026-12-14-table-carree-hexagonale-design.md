# Table carrée à cases hexagonales — conception (affichage seulement)

## But
La table ronde rendait mal. La table devient **carrée**, son dessus est **quadrillé en cases hexagonales**, et chaque créature se pose sur **une case**. Le jeu ne change pas : la grille est purement visuelle (le moteur, les règles, les parties de référence et les tests de parité sont intacts).

## Choix
- **Table** : plateau carré (mêmes textures de bois, recadrées sur le centre de la marqueterie), bord en quatre barres, même caméra inclinée à 60°. Le joueur est assis en bas de l'écran.
- **Grille** : cases pointes en haut, `Sectors.HEX_W` de large (≈ 7 cases de côté), tracées par le shader du dessus (`table_top.gdshader`) : trait sombre, case sous la souris éclaircie. Pas de pièces 3D par case (léger pour le mobile et le web).
- **Territoires** : toujours des secteurs en angle (`Sectors.for_players`), teints par le shader, conquête et éclat inchangés. Les cases à la frontière entre deux secteurs et au centre ne sont à personne.
- **Placement** : `Sectors.cells(pos, n)` liste les cases du secteur de chaque joueur, de la plus avancée et centrée à la moins voulue ; `GameScreen._cells_for` assigne une case à chaque serviteur (uid) et la lui garde tant qu'il est en jeu.
- **Figurines** : posées au centre de la case, tournées vers le centre de la table ; pastilles d'attaque et de vie sous la figurine ; échelle `NODE_K` réglée pour que la figurine tienne dans une case.

## Écartés
- Dalles 3D par case : plus de relief, mais des dizaines d'objets en plus à dessiner (risqué sur mobile).
- Grille dessinée en 2D par-dessus : ne suit pas la perspective.

## Limites
- À 3 et 4 joueurs, les serviteurs se serrent près du centre (les zones latérales sont étroites) ; la perspective fait se recouvrir les figurines de rangées voisines.
- Les ambiances de peuple (particules) restent dans un disque inscrit au dessus carré.
