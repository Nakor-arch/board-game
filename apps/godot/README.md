# HexFight sous Godot

Projet Godot 4.7.2 de HexFight. **Étape 1 : le moteur de règles et l'IA**, portés en GDScript à l'identique du moteur TypeScript (`packages/hexfight`), avec une preuve de parité. **Étape 2 : une interface jouable** (configuration, draft, partie complète contre 1 à 3 IA, chronos de 15 s, pouvoir avec infobulle, fin de partie). **Étape 3 : la parité visuelle** avec l'interface web (table,  médaillon, animations, ambiances). voir `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md`.

## Prérequis

- Godot 4.7.2 (`brew install --cask godot`, binaire `godot` dans le PATH).
- Node et `npm install` à la racine du dépôt (génération des références).

## Commandes (depuis la racine du dépôt)

| Commande | Effet |
|---|---|
| `npm run godot:golden` | (archive) Régénère les références TypeScript dans `apps/godot/test/golden/` : seules `static.json`, `canonical-vectors.json`, `visual.json` servent encore |
| `godot --path apps/godot` | Lance le jeu dans une fenêtre (1280 × 720, paysage) |
| `godot --path apps/godot -s res://tools/shots.gd -- /dossier` | Captures d'écran de l'écran de partie (2, 3, 4 joueurs, ciblage, fin), draft et configuration |
| `npm run godot:web` | Exporte la **version web allégée** dans `apps/web/public/hexfight/` (ignoré par git) : l'export part d'une copie du projet dont les textures lourdes sont réduites (`scripts/lighten-assets.py` : textures 3D à 1024 px, cartes à 640 px de large ; les sources restent intactes) ; wasm ≈ 38 Mo, pck ≈ 57 Mo ; le site le sert sur `#/hexfight` |
| `npm run godot:desktop [mac\|windows\|all]` | Exporte le **client lourd** en pleine qualité dans `apps/godot/build/desktop/` (ignoré par git) : `HexFight-macOS.zip` (universel x86_64 + arm64, signature ad hoc, non notarisé : au premier lancement, clic droit › Ouvrir) ≈ 167 Mo et `HexFight-windows/HexFight.exe` (x86_64, pck embarqué, non signé) ≈ 214 Mo. Demande les modèles d'export macOS et Windows de Godot (Éditeur › Gérer les modèles d'export). Windows n'est pas testé ici (exécutable vérifié seulement comme PE x86-64) |
| `npm run godot:android` / `godot:android:run` | Exporte l'APK de debug (`apps/godot/build/hexfight-debug.apk`, ≈ 35 Mo, arm64, rendu Compatibilité) ; avec `run`, l'installe et le lance sur l'appareil ou l'émulateur connecté. `scripts/android-env.sh` vérifie le SDK/JDK et règle l'éditeur Godot (sauvegarde `editor_settings-4.7.tres.avant-hexfight`) ; les licences Android restent à accepter par l'utilisateur (`sdkmanager --licenses`) |
| `npm run godot:ios` | Exporte le projet Xcode (`apps/godot/build/ios/`). **Non exécuté à ce jour** : Xcode, les modèles d'export iOS de Godot et `HEXFIGHT_IOS_TEAM_ID` (identifiant d'équipe Apple, jamais versionné) sont requis ; le script le vérifie et s'arrête sinon |
| `npm run godot:import` | Importe les images (nécessaire avant les tests ; lancé par `godot:test`) |
| `godot --path apps/godot -s res://tools/anim_shots.gd -- /dossier` | Séquence de captures pendant une attaque |
| `npm run godot:test` | Lance toutes les suites actives de `test/suites/` |
| `npm run godot:test -- -- territory data` | Ne lance que certaines suites (`territory`, `board`, `interface`, `board_ui`, `data`, `util`…) |

## Mode territoire (moteur de référence)

Le jeu se joue désormais sur un **plateau de cases hexagonales** (hexagone de rayon 4 : 61 cases, `engine/board.gd` et `Sectors.BOARD_RADIUS`) : le moteur Godot est **la référence** ; le moteur TypeScript (`packages/hexfight`) reste en archive, sans parité. Règles complètes : `docs/superpowers/specs/2026-12-15-territoire-regles-design.md` (plan : `docs/superpowers/plans/2026-12-15-territoire.md`).

- Chaque joueur a une **capitale** (30 PV) sur son secteur ; on pose une créature sur une case neutre voisine de son territoire pour la **terraformer** (convertie au début du tour suivant si la créature vit ; une nouvelle terraformation par tour) ou sur une de ses cases terraformées.
- Les créatures avancent d'**une case** par tour (étape de combat) et attaquent **au contact** ; elles contre-attaquent, pas les capitales. Entrer sur une case neutre ou ennemie vide lance sa terraformation.
- **Provocation** : tant qu'un joueur a une créature à Provocation, un **mur** protège tout son territoire (cases terraformées, en terraformation, capitale) : aucune créature ennemie n'y entre ni n'y terraforme. Toute attaque contre ce joueur (sa capitale ou ses créatures) doit viser une de ses Provocations, même éloignée, pour qui touche son territoire ou ses créatures ; l'attaquant choisit parmi elles. Provocation morte : le mur tombe. Les sorts et cris de guerre l'ignorent.
- Une case isolée (toutes ses voisines terraformées) prend la couleur du peuple qui l'entoure ; entre deux peuples, elle devient neutre.
- **Nourriture** (10) : une créature en occupe 1 (coût 1 à 3) ou 2 (coût 4 et plus) tant qu'elle vit.
- **Paliers de territoire** : 4 cases (+1/+1 aux créatures de peuple), 7 (+2/+2, nourriture 2 → 1), 10 (aucun effet pour l'instant).
- Fin : capitale à 0 PV = éliminé (ses cases redeviennent neutres) ; dernier en vie gagne ; à la manche 20, le plus grand territoire, puis les PV de capitale.
- Decks de 30 cartes : 15 neutres + 15 du peuple (5 exemplaires de chacune de ses 3 cartes).

Fichiers : `engine/board.gd` (géométrie), `engine/territory.gd` (cases, pose, déplacement, conversion, case isolée), `engine/food.gd`, `engine/tiers.gd`, `engine/options.gd` (`place_cells`, `move_cells`, `attack_targets`), `engine/ai.gd`, `game/interaction.gd` + `game/session.gd` (modes `placeCell` et `attack` avec `cells`, `click_cell`), `visual/table_top.gdshader` (une texture de données par case, `TableScene.set_cells`).

Tests : `test/suites/territory_suite.gd` (moteur, IA, parties scriptées), `board_suite.gd`, `interface_suite.gd`, `board_ui_suite.gd` (écran, clics, parties jouées aux clics). Les suites d'interface de l'ancien mode (autoplay, fx, interaction, mobile, session, table, ui) sont **en attente** dans `test/pending/` (hors lancement) : elles supposent l'ancien plateau en ligne et sont à réécrire.

## Fiabilité des tests

Le lanceur capte les erreurs d'exécution GDScript (`Logger`) : une erreur dans le moteur, qui interrompt la fonction et renvoie `null`, est comptée comme un **échec** de la suite. Toute donnée venue du dehors (action, JSON) se lit avec `Util.field` / `Util.same` (jamais d'accès direct `a.cle` ni de `==` entre types inconnus), et `apply_action` convertit d'abord les flottants entiers en entiers.

## Règles à respecter

- Le moteur Godot est la référence des règles : on modifie le moteur et ses tests ici ; le TypeScript n'est plus tenu à jour.
- État de jeu = `Dictionary`/`Array` JSON-compatibles ; une valeur `undefined` du TS est une **clé absente** (jamais `null`) ; les tris du TS sont stables, donc `Util.stable_sort` ; les entiers 32 bits de l'aléa sont masqués (`& 0xFFFFFFFF`).
- Pas de `class_name` : chaque module est chargé par `preload("res://engine/xxx.gd")` (fonctions `static`). `turn.gd` charge `draft.gd` à l'exécution pour éviter un cycle de `preload`.
- Les scripts de `engine/` n'utilisent aucun nœud ni scène : ils servent aussi à un futur serveur.

## Parité visuelle avec l'ancienne interface web (étape 3)

L'interface web d'origine a été supprimée à l'étape 4 ; ce tableau garde la trace de ce qui a été repris et des écarts (le code d'origine est dans l'historique git, avant le commit « Suppression de l'ancienne interface web de HexFight »).

| Élément | Web | Godot |
|---|---|---|
| Table ronde (salle, ombre, dessus, bord) | `.hf-disc`, images `table/*.webp` | identique : mêmes images, même formule de diamètre (`Sectors.disc_diameter`) |
| Secteurs de peuple | CSS conique, multiplication, opacité 0,62 | shader `sector_shader.gdshader` : bords adoucis sur 8°, centre effacé, multiplication, opacité 0,5 au lieu de 0,62 (teinte plate tant que `tables/<peuple>.webp` n'existe pas) |
| Médaillon du héros | portrait + pastilles | `Medallion` : disque (portrait ou initiale), pastilles vie / armure / mana, cadre d'état ; écart : initiale tant qu'il n'y a pas de portrait |
| Bas d'écran en trois colonnes | `.hf-dock` | identique (médaillon + nom + deck / phases + chrono + main / pouvoir + étape) |
| Éventail de cartes adverses | dos pivotés | dos en ligne (haut) ou en colonne (côtés) ; écart : pas de rotation |
| Rythme de la lecture | `PACE` | identique (`game/pace.gd`) |
| Élan et retour à l'attaque | `lunge` / `settleBack` | `FxLayer` (mêmes durées, échelle ×1,25) |
| Secousse de l'écran | `shake` | `FxLayer`, mêmes décalages (`shake_offsets` comparés au TS) |
| Nombres flottants | `floatAt` | `FxLayer` ; écart : « ✖ » à la place de l'émoji d'explosion |
| Matérialisation / sort lancé | `castEl`, apparition CSS (cartes jouées) | `FxLayer` (fondu + échelle ; carte affichée au centre pour un sort) ; écart : tout serviteur nouveau apparaît ainsi, même invoqué par un pouvoir |
| Ambiances par peuple | particules CSS, masquées au secteur | `Ambient` (dessin en code) ; positions de départ identiques (comparées au TS) ; écarts : pas de découpe au secteur (quelques particules dérivent hors du dessus), opacité en sinus |
| Mouvement réduit | `prefers-reduced-motion` | `Settings.reduced_motion()` (variable `HEXFIGHT_REDUCED_MOTION=1`) |
| Journal, infobulle, chrono | oui | oui (étape 2) |

Les calculs purs (secteurs, particules, différences de vues, secousse) sont comparés au TypeScript (`visual.json`, `diff` de chaque pas des parties complètes). Le reste (rendu) se vérifie par captures : `tools/shots.gd` et `tools/anim_shots.gd`.

## Architecture de l'interface

- `game/` — **logique sans nœuds**, testable en ligne de commande : `controller.gd` (état, IA, frames), `interaction.gd` (ce que chaque carte/pouvoir/serviteur permet), `card_text.gd`, `pace.gd` (rythme du rejeu), `turn_timer.gd`, `session.gd` (tout l'état d'interface : mode de ciblage, verrouillage pendant le rejeu, erreur, chrono). Le temps n'avance que par `session.pump(delta)`.
- `visual/` — calculs visuels purs (secteurs, particules, différences de vues, secousse, réglages), sans nœuds.
- `ui/` — nœuds construits **en code** : `table_view.gd` (table ronde), `medallion.gd`, `fx_layer.gd` (animations), `ambient.gd` (particules), `app.gd` (enchaîne configuration → draft → partie), `setup_screen.gd`, `draft_screen.gd`, `game_screen.gd` et ses vues (`hero_view`, `minion_view`, `card_view`, `seat_view`, `tooltip`). Ils n'ont aucune logique de jeu : ils affichent la session et lui transmettent les clics. `sync.gd` met les nœuds à jour par clé (les animations de l'étape 3 s'y accrochent).
- Écarts assumés avec le web : le chrono est suspendu pendant le rejeu de mes propres actions (le web le laisse courir et peut perdre une expiration) ; les messages d'erreur s'effacent après 3 s ; l'appui long de l'infobulle ne concerne que le tactile.
- Les illustrations se chargent par `ui/art.gd` depuis `res://assets/art/<genre>/<id>.webp` ; sans fichier, un substitut est affiché.
- Comportement de référence : l'ancienne interface web (historique git) pour l'interface, `packages/hexfight` pour les règles et les calculs de présentation (`packages/hexfight/src/presentation/`). L'analyse des interactions est comparée au TypeScript sur les 50 parties (`analysisHash`), les textes de cartes aussi (`cardTexts`).

## Structure

- `engine/` — le moteur (un fichier par module TS : `cards`, `decks`, `effects`, `turn`, `actions`, `view`, `ai`…) plus `util.gd` (encodage canonique, empreinte, tri stable).
- `game/`, `ui/`, `main.tscn`, `tools/` — l'interface (voir ci-dessus).
- `test/run.gd` — lanceur ; `test/suites/*_suite.gd` — suites ; `test/golden/` — références générées (ne pas modifier à la main).


## Mobile (étape 5)

- **Android** : `bash scripts/android-env.sh` vérifie le SDK/JDK et règle Godot ; `npm run godot:android:run` installe et lance l'APK de debug (arm64, ≈ 35 Mo, rendu Compatibilité = OpenGL ES) sur l'appareil ou l'émulateur connecté (AVD `hexfight` : `avdmanager`, image `android-34;google_apis;arm64-v8a`). Essais faits sur émulateur 2400×1080 uniquement.
- **Écrans** : `window/stretch/aspect="expand"` (la hauteur de référence reste 720, la largeur s'étend : 20:9 plein écran sans bandes). `ui/platform.gd` lit la zone sûre de l'appareil (encoche, barre de gestes), calcule l'échelle qui y fait tenir 1280 × 720 unités (`Platform.fit`) et fournit les marges ; le décor reste plein écran. Sur ordinateur et dans le web, la zone sûre est nulle, mais l'étape a quand même changé quelques détails : marges latérales de l'écran de partie 4 → 12 unités, `aspect` keep → expand (une fenêtre plus large que 16:9 étend la vue au lieu d'ajouter des bandes noires), clic au relâchement sur un écran tactile, icône du projet.
- **Toucher** : au toucher, un clic part au **relâchement** (un glissement ne joue rien ; au-delà de 0,8 s ce n'est plus un clic, `ui/click.gd`) ; un appui qui rate tout vise le contrôle le plus proche dans une zone de 7 mm (`visual/touch_assist.gd`, `Platform.min_target()`).
- **Cycle de vie** : `Session.set_paused` et `FxLayer.set_paused` (arrière-plan ou confirmation : chrono, rejeu et animations s'arrêtent), images bornées à 0,25 s (le chrono ne perd pas d'un coup le temps d'une absence), bouton Retour = confirmation « Quitter la partie ? » (sur l'accueil : quitter), écran maintenu allumé en partie.
- **Limites connues** : pas de mesure de fluidité sur appareil réel (à faire : 4 joueurs avec ambiances, densité par défaut `Settings.AMBIENT_DENSITY`) ; pas de clavier virtuel testé ; iOS : script écrit, jamais exécuté  ; `com.hexfight.game` est un identifiant provisoire ; pas de portrait ni de publication sur les stores ; les dialogues et boutons natifs hors de l'aide au toucher mesurent environ 3 à 5 mm sur un téléphone (« Passer au combat », « Annuler »).

## Personnages 3D des serviteurs

Chaque serviteur a une figurine assemblée en code (`visual/figure.gd`, une recette par serviteur dans `visual/figure_recipes.gd` : carrure, coiffe, accessoire, échelle, penchant ; couleur d'accent = celle du peuple, gris pour les neutres). Elle est posée sur la table 3D (voir ci-dessous) sur un socle de la couleur du peuple du joueur. Pour la remplacer par un vrai modèle (généré), il suffit de changer ce que renvoie `Figure.build(card_id)`. En `--headless` rien n'est rendu : les tests couvrent les recettes, la construction et le placement, pas l'apparence (captures : `tools/shots.gd`).

## La table de jeu

- La table, qui **épouse le contour des cases** (hexagone en dents de scie, `visual/table_shape.gd`), est **entière** à l'écran, quadrillée en **cases hexagonales** (`Sectors.grid`, largeur `HEX_W`, purement visuelle : les règles ne changent pas), et chaque serviteur **se pose au centre d'une case** de la zone de son joueur (`Sectors.cells` : cases du secteur, de la plus avancée et centrée à la moins voulue ; `GameScreen._cells_for` : un serviteur garde sa case tant qu'il est en jeu, une recrue prend la première libre ; vérifié par `test/suites/table_suite.gd`). Avatars, mains, pouvoir et commandes sont **autour** de la table, jamais dessus (l'avatar d'en face peut seulement mordre sur le bord).
- **Conquête** : quand un joueur est éliminé, son secteur prend la couleur du peuple de celui qui a joué l'action fatale (`visual/territory.gd`, suivi par `Session.sector_owner`) ; si ce vainqueur est éliminé à son tour, tous ses secteurs passent à son vainqueur. Un éclat marque le changement. Sans vainqueur connu (partie reprise avec un joueur déjà éliminé), le secteur est vacant, sans couleur. Le moteur n'enregistre pas l'auteur du coup fatal : l'interface le déduit de l'action (`frame.player`), le moteur et les fichiers de référence ne changent pas.
- **Table 3D, vue « assis à la table »** (`visual/table_scene.gd`, `visual/table_top.gdshader`, vue par `ui/table_view.gd`) : un `SubViewport` 3D derrière l'interface — plateau en bois (dessus marqueté, bord, tranche, pied), parquet, soleil avec ombres, figurines des serviteurs. La caméra est inclinée de 60° (`TILT_DEG`) avec une vraie perspective (`DIST_RATIO`) : la table hexagonale apparaît en perspective, le joueur d'en face est au fond, les serviteurs du fond sont plus petits. La mise en page de `Sectors` reste en « pixels de référence » (table de 313 de rayon, centre → sommet) ; `TableScene.ref_to_world` la pose sur la table, `project` / `plane_point` / `screen_scale_at` la projettent à l'écran sans passer par la caméra (testable sans rendu). `set_view(taille, cible)` cadre l'emprise de la table (`rim_box`) dans la zone. Chaque case d'un secteur reçoit la **tuile de son peuple** (planche `assets/art/table/hex_tiles.webp` : 4 colonnes = base, variantes 1 et 2, rare ; une rangée par peuple dans l'ordre de `TableScene.TILE_ROWS` ; variante tirée au hasard de la case, la rare étant peu fréquente) ; après une conquête, la case prend la tuile du peuple vainqueur. Le centre et les cases hors secteur gardent le bois. Le **bord** de la table est un anneau qui suit ce contour (une arête par côté de case, angles vifs) dont le dessus, la face extérieure et la face intérieure portent la bande de bordure du peuple dont le secteur couvre le milieu du côté (planche `border_strips.webp` : une rangée par peuple puis le neutre ; neutre si le milieu tombe entre deux secteurs ; `visual/rim_top.gdshader`, pas de pièces d'angle ; l'anneau est reconstruit quand les peuples changent). **Animations des héros** (`visual/hero_figure.gd`) : un héros fourni joue `idle` (en boucle, par défaut), `death` (le joueur perd : il tombe puis disparaît), `stomp` (il perd une créature : il tape du pied) `cheer` (il en tue une : il lève les bras) et `point` (le joueur pose une créature depuis sa main : le héros se tourne vers la case, `TableScene.hero_point`, la désigne puis reprend sa place ; fichier `hero-<peuple>_point.anim`, sinon il se penche) ; `TableScene.hero_event` / `hero_point` les déclenchent depuis `FxLayer`. Les animations sont reconnues par leur nom dans le modèle ou lues dans `assets/models/anims/hero-<peuple>_<genre>.anim` (extraites d'un FBX d'animation par `tools/extract_anim.gd`, sans maillage ni textures, ou **reportées d'un héros sur un autre** par `tools/retarget_anim.gd` : la rotation de chaque os est recalculée dans le repère du modèle relativement à sa pose de repos, ce qui marche même entre squelettes différents ; les animations de l'orque (`art-source/hero_orque_3d.zip` : inactif, mort, taper du pied, deux danses de victoire tirées au hasard, désigner du doigt) ont ainsi été reportées sur les cinq autres héros) ; sans animation, un mouvement de remplacement (chute, sauts, trépignement) les remplace. **Rotation** : on tourne la table librement en faisant glisser (bouton gauche depuis un point sans case ni figurine, bouton droit ou du milieu, un doigt sur tactile), à la molette, avec les flèches gauche/droite (30°) ou les boutons ◀ ▶ ; `TableScene.set_spin` tourne le plateau, `ref_to_world` / `world_to_ref` / `cell_at` en tiennent compte, serviteurs, héros et avatars suivent ; le bouton « Recentrer » remet son côté en bas. La grille hexagonale et les secteurs de peuple sont dessinés par le shader du dessus (au plus 4 secteurs, éclat de la conquête) ; la case sous la souris s'éclaircit (`TableScene.set_hover`) ; les ambiances (particules 2D) sont projetées sur la table (`Ambient.projector`).
- **Les serviteurs restent des nœuds 2D** (`ui/minion_view.gd` : emplacement, pastille attaque/vie, clic, infobulle, animations d'élan et de matérialisation) ; `GameScreen._place_minions` pose chaque nœud sur son emplacement (`Sectors.slots`, pieds sur la table, à l'échelle de la perspective : `rest_scale`, dessinés du fond vers l'avant), puis à chaque image `_follow_minions` pose la figurine 3D au pied du nœud, avec l'anneau de leur état (vert = prêt, jaune = sélectionné, rouge = cible) et la transparence (épuisé, matérialisation). Provocation : le bouclier de la figurine.
- **Limites** : la table 3D n'est pas mesurée sur appareil réel (ombres et anti-crénelage 2× en rendu Compatibilité) ; les textures de secteur par peuple (`assets/art/tables/`) ne sont plus utilisées (teinte seulement) ; le haut de la zone (`Sectors.TOP_STRIP`) est laissé à l'avatar d'en face et les côtés (`TableView.SIDE_MARGIN`) aux sièges de gauche et de droite.
- **Cartes** (`ui/card_view.gd`, style Magic) : titre et gemme de coût en haut, fenêtre d'illustration (`assets/art/cards/<id>.webp` si elle existe ; sinon l'initiale du serviteur ou une étoile pour les sorts, aux couleurs du peuple), ligne de type, texte sur fond clair, force/vie en bas à droite ; cadre vert = jouable, rouge = cible de défausse. La main est disposée en éventail (`GameScreen._fan_hand` : arc, cartes inclinées, plus serrées à mesure qu'elle grossit) ; au survol de la souris, la carte se redresse, grossit et passe devant les autres (le geste mobile reste à définir). Sur la table, chaque serviteur porte sous sa figurine deux pastilles (`badges/attaque.webp`, `badges/defense.webp` = vie) ; la même pastille de vie est sous l'avatar de chaque joueur.
