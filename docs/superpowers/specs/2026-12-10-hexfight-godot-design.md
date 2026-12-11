# HexFight sous Godot — design

Statut : approuvé le 2026-12-10. **Étape 1 (moteur et parité) terminée le 2026-12-11** (voir `apps/godot/README.md`) ; **étape 2 (interface jouable) terminée le 2026-12-11** ; **étape 3 (parité visuelle) terminée le 2026-12-11** ; **étape 4 (intégration web et nettoyage) terminée le 2026-12-11** (export Web ≈ 38 Mo de wasm, ≈ 9,7 Mo en gzip, pck ≈ 8 Mo) ; **étape 5 (mobile) livrée pour Android sur émulateur le 2026-12-11** (APK ≈ 35 Mo) ; restent à faire : mesures de fluidité sur appareil réel et export iOS (prérequis Apple) — ordre inversé le 2026-12-11 à la demande du propriétaire : le web d'abord, le mobile ensuite. Remplace l'interface web de HexFight (voir `2026-12-10-hexfight-design.md`, qui reste la référence des **règles**).

## Intention

Passer HexFight (jeu de cartes façon Hearthstone, 2 à 4 joueurs, six peuples) sur Godot pour deux raisons données par le propriétaire :
1. **un style visuel plus poussé** (animations, particules, shaders, table ronde en bois) que ce que le CSS permet confortablement ;
2. **une application mobile** (Android et iOS).

Le jeu doit rester jouable sur le web : le site garde SmallCatan et la page d'accueil, et HexFight y est servi par l'export Web de Godot.

## Objectifs, non-objectifs, anti-objectifs

- **Objectifs** : moteur de règles porté à l'identique ; interface Godot qui reprend tout ce qui existe aujourd'hui (draft, table ronde avec secteurs de peuple, médaillon, main, pouvoir et infobulle, chronos de 15 s, lecture lente des actions de l'IA, matérialisation des serviteurs, déplacement à l'attaque, secousse, ambiances) ; export Web, Android, iOS.
- **Non-objectifs (cette étape)** : mode en ligne (étape 4 de la feuille de route, hors périmètre) ; SmallCatan sous Godot ; publication sur les stores (comptes, signature, fiches) ; sons et musique ; tutoriel ; nouvelles règles ou nouvelles cartes.
- **Anti-objectifs** : deux jeux de règles qui divergent ; changer une règle pendant le portage ; un site cassé ou sans HexFight pendant la transition.

## Contraintes

- Godot **4.7.2** (déjà installé, modèles d'export présents). GDScript typé ; pas de C# (l'export iOS de Godot 4 ne le gère pas).
- Mobile : **paysage uniquement** pour la première version (table ronde, jusqu'à 4 joueurs).
- Les règles et les 6 decks/pouvoirs de `packages/hexfight` sont la vérité : le port doit donner **exactement** les mêmes états pour les mêmes actions et la même graine.
- Langue de l'interface : français. Mêmes durées : 15 s par étape (jeu, combat).
- Les illustrations gardent le même pipeline (images remplaçables, substitut quand une image manque).

## Approches considérées

| | Description | Avantages | Inconvénients |
|---|---|---|---|
| **A. Port du moteur en GDScript** (retenue) | Les règles sont réécrites en GDScript, sans dépendance ; le moteur TS reste comme référence de test | Solo hors ligne sur mobile, une seule base côté client | Risque de dérive entre les deux moteurs, couvert par des tests de parité |
| B. Moteur TS derrière un serveur | Godot est un client léger, tout passe par le réseau | Une seule implémentation des règles | Pas de jeu hors ligne, serveur obligatoire dès le solo |
| C. Garder le web, l'emballer en app (WebView) | Rien à réécrire | Peu de travail | Ne répond pas à la demande de style ni de performance |

Choix du propriétaire : **A**, HexFight seulement, remplacement complet de l'interface web.

## Décisions

1. **Emplacement** : projet Godot dans `apps/godot/` (moteur dans `apps/godot/engine/`, scènes et scripts d'interface dans `apps/godot/ui/`, illustrations dans `apps/godot/assets/art/`). Les images de `apps/web/public/art/` y ont été déplacées au moment du remplacement.
2. **Données** : l'état de jeu est fait de `Dictionary` et `Array` JSON-compatibles (comme en TS), pas de classes. Cela rend la comparaison avec le moteur TS triviale et prépare la sérialisation réseau.
3. **Aléa** : mulberry32 recopié à l'identique (mêmes graines, mêmes tirages). Les entiers GDScript font 64 bits : tous les calculs 32 bits sont masqués (`& 0xFFFFFFFF`) ; `Math.imul` est calculé par moitiés de 16 bits, pour ne jamais déborder d'un entier signé 64 bits.
4. **Structure du moteur** : un fichier GDScript par module TS (`cards`, `decks`, `effects`, `game`, `turn`, `actions`, `options`, `view`, `draft`, `hero_powers`, `hero_power_use`, `ai`, `config`) plus `rng` et `peoples` de `packages/shared`. Mêmes noms de fonctions en `snake_case`.
5. **Parité** : un script TS génère des parties de référence (2, 3 et 4 joueurs, nombreuses graines, IA contre IA, y compris le draft) dans `apps/godot/test/golden/*.json` : à chaque étape, l'action, l'état complet, la vue du joueur humain, la liste des options, le choix de l'IA et les refus avec leur message. Un lanceur de tests Godot en ligne de commande (`godot --headless`) rejoue tout avec le moteur GDScript et exige l'égalité exacte. Ce lot est le critère d'achèvement du moteur.
6. **Architecture de l'interface** : même découpage qu'aujourd'hui — un contrôleur (moteur, IA, enregistrement des étapes), une lecture qui rejoue les étapes une à une en verrouillant l'interface, des vues qui se redessinent à partir d'une vue de jeu. Dans Godot, les nœuds sont mis à jour plutôt que reconstruits à chaque changement, ce qui supprime les redémarrages d'animation.
7. **Rendu** : la table ronde utilise les images existantes (`table/surface`, `rim`, `shadow`, `room`). Les secteurs de peuple sont des shaders ou des masques ; les ambiances sont des systèmes de particules ; les animations (matérialisation, déplacement, secousse, nombres flottants) utilisent des `Tween`. Les valeurs de rythme restent regroupées en un seul endroit.
8. **Entrées** : souris et tactile (un appui = un clic ; le survol d'une seconde de l'infobulle devient un appui long sur mobile).
9. **Web** : export Web de Godot copié dans `apps/web/public/hexfight/` par un script (dossier ignoré par git, produit au build). La route `#/hexfight` du site y mène. Export mono-thread pour fonctionner sans en-têtes serveur particuliers.
10. **Transition** : l'interface web actuelle reste en ligne tant que la version Godot n'a pas atteint la parité visuelle ; elle est alors supprimée (code, tests, images déplacées, README et guide des illustrations mis à jour). Le moteur TS (`packages/hexfight`) reste : référence de test et futur serveur en ligne.

## Ordre du travail

1. **Moteur** : port complet en GDScript + génération des parties de référence + lanceur de parité. Terminé quand la parité est exacte sur toutes les parties.
2. **Interface jouable** : écran de configuration, draft, table, main, jeu complet contre les IA, chronos, pouvoir et infobulle, fin de partie. Version sobre mais complète.
3. **Parité visuelle** : table ronde et secteurs, médaillon et bas d'écran en trois colonnes, lecture lente avec matérialisation, déplacement à l'attaque, secousse, ambiances.
4. **Intégration web et nettoyage** : export Web servi par le site, suppression de l'ancienne interface, documentation.
5. **Mobile** : disposition et zones tactiles, export Android puis iOS, essais sur appareil.

Chaque étape est livrable et testable seule ; les étapes 2 à 5 auront chacune leur plan.

## Appels du réalisateur (relecture du design par un développeur extérieur)

À corriger si le propriétaire n'est pas d'accord :
- **Tri stable** : `sort_custom` de GDScript n'est pas stable alors que `Array.sort` de JS l'est, et les égalités sont fréquentes dans l'IA (coûts, points de vie, forces égaux). Le port utilise un tri stable maison (départage par l'index d'origine). Sans cela l'IA diverge.
- **Nombres JSON** : le chargeur JSON de Godot renvoie des flottants ; les références sont converties en entiers au chargement et comparées par sérialisation canonique (clés triées), pas par `==` de dictionnaire.
- **Clés absentes** : une valeur `undefined` côté TS (par exemple `target`) devient une clé **absente** côté GDScript, jamais `null`. Les `null` explicites du moteur (`winner`, `draft`, `hand`…) restent `null`.
- **Défauts connus du moteur TS** (voir « Statut » du design des règles) : portés tels quels, sans correction ; ils se corrigent dans le moteur TS d'abord, puis les références sont régénérées.
- **Logique hors moteur** : le contrôleur et l'analyse des cibles de l'interface web contiennent de la logique de jeu (remplacement d'une action d'IA refusée par `timeout`, budget de 5000 actions, constitution des joueurs, cibles et défausses possibles, attaquants prêts). Elle est **portée dans Godot** (contrôleur et analyse d'interaction), avec ses propres tests, plutôt que déplacée dans le moteur TS.
- **Refus testés** : les références contiennent, en plus des parties, un jeu fixe d'actions illégales (index hors limites ou non entier, mauvais joueur, mauvaise étape, cible invalide, mana insuffisant…) et des mutations tirées d'une graine ; les messages d'erreur et le journal sont comparés **à l'octet près** (apostrophes typographiques comprises).
- **Modules** : `fromView` est porté (nécessaire à `checkAction`) ; le fichier `index` (simple réexport) ne l'est pas.

## Laissé au réalisateur

Choix des nœuds et des scènes, organisation interne des scripts d'interface, choix entre shader et masque pour les secteurs, réglages de particules, gabarits des boutons tactiles, détails du script d'export Web.

## Risques connus

- **Dérive des règles** : contrée par les parties de référence ; toute évolution des règles passe d'abord par le moteur TS, puis régénère les références.
- **Poids de l'export Web** (plusieurs dizaines de Mo) : à mesurer à l'étape 4 ; acceptable tant que le chargement reste raisonnable.
- **iOS** : l'export nécessite Xcode et un compte développeur Apple pour installer sur appareil ; Android nécessite le SDK et un JDK (installables avec brew). Ces prérequis sont à valider avant l'étape 5.
- **Tests d'interface** : les tests jsdom de l'interface web ne se transposent pas ; l'interface Godot est vérifiée par des tests de logique (contrôleur, lecture) et par captures d'écran en ligne de commande.
