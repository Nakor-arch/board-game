# Boardgame — document de conception (v1)

## Intention et pourquoi
Un jeu de plateau web tour par tour, inspiré de **Catan** (plateau d'hexagones, ressources, échanges) et de **Small World** (peuples à pouvoir spécial, conquête, déclin). Projet personnel : le but est d'avoir un jeu jouable, d'abord seul contre des IA, puis à plusieurs en ligne via un lien d'invitation. Style visuel volontairement basique en v1, étoffé plus tard.

## Objectifs
- Deux modes de jeu :
  - **Solo** : le joueur choisit le nombre d'IA adverses.
  - **En ligne** : un joueur crée une salle, partage un lien d'invitation, les autres rejoignent.
- Boucle de jeu : chacun étend son territoire de son côté ; quand deux joueurs deviennent voisins, ils peuvent **marchander** (échanger des ressources) ou **se battre**.
- Tour par tour strict (un joueur après l'autre).
- Un moteur de règles unique, utilisé à l'identique par le solo, le serveur et les IA.

## Non-objectifs (v1)
- Temps réel ou tours simultanés.
- Style graphique soigné, animations, sons.
- Comptes utilisateurs, classements, persistance longue des parties, matchmaking public.
- IA sophistiquée (bots simples d'abord).
- Mobile natif.

## Anti-objectifs
- Deux jeux différents (un solo, un en ligne) qui divergent : les règles ne doivent exister qu'à un seul endroit.
- Triche possible en ligne : le serveur est l'arbitre (validation des actions, tirage des dés).

## Contraintes
- Web, sans installation côté joueur. TypeScript partout (moteur, serveur, interface) : choix de l'auteur de la conception, non validé explicitement.
- Interface : plateau d'hexagones en SVG ou canvas (au choix du builder), style basique.
- Environnement : macOS, brew pour les outils.

## Approches considérées
- **A. Moteur partagé + serveur léger** (retenue) : module TypeScript pur contenant toutes les règles ; serveur Node + WebSocket pour les salles ; le navigateur utilise le même module en solo. Avantage : mêmes règles partout, testable, IA = joueur comme les autres. Coût : un peu plus de structure initiale.
- B. Tout navigateur + service de salles tiers : rapide, mais triche possible, dépendance externe, dés difficiles à rendre équitables. Écartée.
- C. Solo d'abord, en ligne plus tard sans moteur pensé pour : risque de réécriture. Écartée ; A livre aussi le solo en premier sans ce risque.

Livraison par étapes : (1) moteur + tests, (2) interface solo jouable avec IA, (3) serveur, salles et lien d'invitation.

## Règles proposées pour la v1
Décidées par l'utilisateur : peuples avec pouvoir spécial, plateau d'hexagones produisant des ressources, recrutement de troupes, conquête de cases, déclin d'un peuple pour en choisir un nouveau, échanges et combats entre voisins, tour par tour.

Mes propositions (à ajuster, marquées comme appels de ma part) :
- **Plateau** : hexagones de types variés (forêt, champ, colline, montagne, etc.), chacun produisant une ressource. Les départs sont répartis sur le plateau, à distance les uns des autres.
- **Tour d'un joueur** : production de ses cases → échange éventuel → recrutement → expansion/conquête → fin de tour.
- **Échange** : un joueur propose « je donne X contre Y » à un voisin ; acceptation, refus ou contre-proposition. Réservé aux joueurs dont les territoires se touchent.
- **Combat** : comparaison des troupes engagées de chaque camp plus un dé ; le perdant perd des troupes, le gagnant peut prendre la case. Réservé aux voisins.
- **Déclin** : le joueur met son peuple en déclin (il garde ses cases, mais ne s'étend plus et rapporte moins) et en choisit un nouveau.
- **Victoire** : score après un nombre fixe de tours (style Small World), score = cases + ressources/bâtiments pondérés. Nombre de tours et pondération laissés au builder.
- **Peuples** : 4 à 6 peuples en v1, chacun avec un pouvoir simple.
- **Joueurs** : 2 à 4 (humains + IA).
- **IA** : bots simples jouant un coup légal raisonnable, y compris accepter/refuser des échanges par règle simple.

## Précisions (appels de ma part, issus de la relecture)
- **Expansion** : une case ne peut être prise que si elle est adjacente à son propre territoire. On peut conquérir des cases neutres (coût en troupes) ; les cases d'un voisin s'attaquent par combat. Les cases de départ sont fixes et espacées, générées avec le plateau.
- **Déclin** : le peuple en déclin garde ses cases, qui produisent la moitié des ressources ; ses troupes sont perdues, les ressources déjà accumulées sont conservées. Un seul déclin par tour, et le nouveau peuple démarre sur une case neutre ou libérée.
- **Bâtiments** : hors v1. Le score = nombre de cases + ressources en réserve pondérées (pondération au builder).
- **Absence en ligne (v1)** : timer par tour, puis le tour est passé automatiquement ; une IA peut prendre la place d'un joueur absent. Pas de persistance : un redémarrage du serveur perd les parties.
- **Salle en ligne** : le créateur fixe le nombre de places (2 à 4) et lance la partie. Des places peuvent être des IA, exécutées côté serveur. Peuples attribués par tirage au sort en v1.

## Coffre-fort (décidé par l'utilisateur, détails proposés par moi)
Décidé : chaque joueur a un coffre-fort où il peut cacher une quantité limitée de ressources (invisibles aux autres) ; le reste est visible. Le joueur choisit ce qu'il met en visible ou en caché, pour permettre le bluff.
Mes propositions : capacité de 6 ressources au total ; déplacement libre entre coffre et réserve visible pendant son propre tour ; les adversaires voient le contenu visible mais pas le contenu du coffre (ni même son remplissage exact) ; les ressources du coffre se dépensent et s'échangent normalement (le serveur vérifie que le joueur les possède) ; elles comptent pour le score.
Conséquence technique : le moteur expose une **vue par joueur** (état filtré) en plus de l'état complet ; le serveur n'envoie à chaque client que sa vue, et les IA jouent à partir de leur vue. Un test doit vérifier qu'aucune vue d'un joueur ne contient le coffre d'un autre.

## Chrono de tour (décidé par l'utilisateur)
Chaque joueur a un temps limité pour jouer son tour, selon le niveau de difficulté choisi : **Facile 45 s, Normal 30 s, Rapide 20 s, Hardcore 10 s**.
Mes propositions : le niveau est choisi au lancement (par le joueur en solo, par le créateur de la salle en ligne) et s'applique à tous ; il vaut pour les deux modes ; à la fin du chrono le tour se termine automatiquement, les actions déjà faites restent acquises ; le serveur est la référence du temps en ligne ; le chrono est visible de tous. Ce niveau règle la vitesse, pas la force des IA (qui restent des bots simples en v1). Cela remplace le « timer » générique prévu pour l'absence d'un joueur.

## Hébergement (décidé par l'utilisateur)
v1 : tout tourne en local sur le Mac de l'utilisateur (serveur + client). Le projet sera ensuite déployé sur son serveur personnel. Conséquence : le lien d'invitation fonctionne d'abord sur la machine ou le réseau local ; l'adresse du serveur doit être configurable (pas codée en dur) pour faciliter le passage sur le serveur personnel (idéalement empaquetable simplement, par exemple Docker, au choix du builder).

## Laissé au builder
Équilibrage chiffré (coûts, production, valeurs de score), liste exacte des peuples et pouvoirs, taille du plateau, structure des fichiers, bibliothèque WebSocket, choix SVG/canvas, format des messages réseau, gestion des déconnexions.

## Évolution 2 : plateau construit par les joueurs (décidée par l'utilisateur, 2026-12-09)
Remplace la génération automatique du plateau, le brouillard de guerre et les niveaux de difficulté.

- **Piles** : 3 piles face cachée, terrains mélangés (aléatoire supplémentaire). Les joueurs voient le nombre de cases restantes, pas leur contenu. Mon choix : chaque pile contient 4 cases par joueur (8 à 2 joueurs, 16 à 4), terrains répartis à égalité puis mélangés.
- **Plateau borné** (décidé : 10 cases de haut et de large pour 2 joueurs). Mon choix : 12×12 à 3 joueurs, 14×14 à 4. Grille hexagonale en lignes décalées ; une case ne peut être posée que dans les limites.
- **Départ** (décidé : les joueurs ne se touchent pas au départ). Une case de plaine par joueur, 3 troupes, éloignées (à 2 joueurs : colonne 2/ligne 2 et colonne 7/ligne 7). Plus de brouillard : le plateau est public.
- **Tour en trois étapes**, 10 secondes chacune (décidé), après la production automatique :
  1. **Terraformation** : choisir une pile, la case du dessus se révèle ; on la pose sur une case libre dans les limites et adjacente à n'importe quelle case existante (la nôtre ou celle d'un adversaire). Pose obligatoire.
  2. **Recrutement** : recruter ou non, puis passer.
  3. **Conquête** : prendre une ou plusieurs cases (neutres ou adverses, règles et combats inchangés), puis fin de tour.
- **Chrono** : 10 s par étape, plus de niveaux de difficulté. Mon choix : à l'échéance, terraformation sans pioche → étape sautée ; case piochée non posée → posée au hasard ; recrutement → conquête ; conquête → fin de tour. Piles vides → terraformation sautée.
- Banque, coffre-fort, échanges et déclin restent utilisables pendant le tour, sans chrono propre.
- 12 tours, même score. Les IA suivent les mêmes étapes.
