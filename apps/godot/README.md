# HexFight sous Godot

Projet Godot 4.7.2 de HexFight. **Étape 1 terminée : le moteur de règles et l'IA**, portés en GDScript à l'identique du moteur TypeScript (`packages/hexfight`), avec une preuve de parité. L'interface Godot est l'étape suivante (voir `docs/superpowers/specs/2026-12-10-hexfight-godot-design.md`).

## Prérequis

- Godot 4.7.2 (`brew install --cask godot`, binaire `godot` dans le PATH).
- Node et `npm install` à la racine du dépôt (génération des références).

## Commandes (depuis la racine du dépôt)

| Commande | Effet |
|---|---|
| `npm run godot:golden` | Régénère les parties de référence dans `apps/godot/test/golden/` à partir du moteur TS |
| `npm run godot:test` | Lance toutes les suites de parité dans Godot (environ 45 s) |
| `npm run godot:test -- -- replay view` | Ne lance que certaines suites (`replay`, `view`, `ai`, `refusals`, `data`, `util`) |

## Ce que la parité vérifie

À partir de 50 parties de référence (2, 3 et 4 joueurs, 8 graines, avec et sans draft, plus 2 parties où tout le monde passe jusqu'à la limite de manches), le moteur GDScript doit donner **exactement** :

- les mêmes états à chaque pas (empreinte FNV-1a de l'encodage canonique, états complets comparés sur 3 parties) ;
- la même vue **du joueur courant** à chaque pas, les mêmes cibles d'attaque, le même verdict de `check_action` sur l'action jouée ;
- la même décision de l'IA à chaque pas ;
- les mêmes refus d'actions illégales (message à l'octet près) et les mêmes états pour les mutations acceptées ;
- le même traitement des actions **mal formées** (champ manquant, type inattendu, nombres flottants du JSON) : cas fabriqués dans `malformed.json`. Quand le TS lève une exception (par exemple une attaque sans cible), le port refuse proprement avec « Cible introuvable. » ; ces cas ne sont pas comparés.

## Fiabilité des tests

Le lanceur capte les erreurs d'exécution GDScript (`Logger`) : une erreur dans le moteur, qui interrompt la fonction et renvoie `null`, est comptée comme un **échec** de la suite. Toute donnée venue du dehors (action, JSON) se lit avec `Util.field` / `Util.same` (jamais d'accès direct `a.cle` ni de `==` entre types inconnus), et `apply_action` convertit d'abord les flottants entiers en entiers.

## Règles à respecter

- **Un écart de comportement est un bug du port.** On ne corrige jamais la référence pour faire passer un test.
- Une règle ne change **jamais d'abord ici** : on modifie le moteur TS (avec ses tests), puis `npm run godot:golden`, puis on met le port à jour jusqu'à ce que `npm run godot:test` repasse.
- État de jeu = `Dictionary`/`Array` JSON-compatibles ; une valeur `undefined` du TS est une **clé absente** (jamais `null`) ; les tris du TS sont stables, donc `Util.stable_sort` ; les entiers 32 bits de l'aléa sont masqués (`& 0xFFFFFFFF`).
- Pas de `class_name` : chaque module est chargé par `preload("res://engine/xxx.gd")` (fonctions `static`). `turn.gd` charge `draft.gd` à l'exécution pour éviter un cycle de `preload`.
- Les scripts de `engine/` n'utilisent aucun nœud ni scène : ils servent aussi à un futur serveur.

## Structure

- `engine/` — le moteur (un fichier par module TS : `cards`, `decks`, `effects`, `turn`, `actions`, `view`, `ai`…) plus `util.gd` (encodage canonique, empreinte, tri stable).
- `test/run.gd` — lanceur ; `test/suites/*_suite.gd` — suites ; `test/golden/` — références générées (ne pas modifier à la main).
