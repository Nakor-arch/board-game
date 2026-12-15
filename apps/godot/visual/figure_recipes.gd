## Recettes des personnages : une entrée par serviteur. Un personnage est décrit, pas dessiné :
## `body` (carrure), `head` (coiffe), `gear` (accessoire de la main droite), `scale`, `lean` (penché en avant, Charge).
## Remplacer un personnage par une vraie illustration : déposer `assets/art/creatures/<id>.webp` (elle prime).
extends RefCounted

const BODIES: Array = ["slim", "normal", "broad", "round"]
const HEADS: Array = ["bare", "helmet", "hood", "horns", "hat", "crown", "leaf", "straw"]
const GEAR: Array = ["none", "shield", "axe", "hammer", "staff", "sack", "sword", "lance", "scythe", "bow"]

const DEFAULT := {"body": "normal", "head": "bare", "gear": "none", "scale": 1.0}

const RECIPES := {
	# neutres
	"recrue": {"body": "slim", "head": "bare", "gear": "sword", "scale": 0.85},
	"eclaireur": {"body": "slim", "head": "hood", "gear": "bow", "scale": 0.9},
	"sentinelle": {"body": "normal", "head": "helmet", "gear": "shield", "scale": 0.95},
	"soldat": {"body": "normal", "head": "helmet", "gear": "sword", "scale": 1.0},
	"cavalier": {"body": "normal", "head": "helmet", "gear": "lance", "scale": 1.05, "lean": 0.25},
	"rempart": {"body": "broad", "head": "helmet", "gear": "shield", "scale": 1.1},
	"capitaine": {"body": "broad", "head": "crown", "gear": "sword", "scale": 1.15},
	"colosse": {"body": "broad", "head": "bare", "gear": "hammer", "scale": 1.3},
	"geant": {"body": "round", "head": "bare", "gear": "axe", "scale": 1.4},
	# sylvains
	"rejeton": {"body": "round", "head": "leaf", "gear": "none", "scale": 0.7},
	"dryade": {"body": "slim", "head": "leaf", "gear": "staff", "scale": 0.95},
	"ent": {"body": "broad", "head": "leaf", "gear": "shield", "scale": 1.3},
	"louve-des-bois": {"body": "round", "head": "horns", "gear": "none", "scale": 0.95},
	"druide-ancien": {"body": "normal", "head": "leaf", "gear": "staff", "scale": 1.15},
	# orques
	"berserker": {"body": "broad", "head": "horns", "gear": "axe", "scale": 1.1, "lean": 0.3},
	"brute": {"body": "normal", "head": "horns", "gear": "axe", "scale": 0.95},
	"seigneur-orque": {"body": "broad", "head": "horns", "gear": "hammer", "scale": 1.35},
	# fermiers
	"epouvantail": {"body": "slim", "head": "straw", "gear": "shield", "scale": 1.0},
	"grange": {"body": "broad", "head": "straw", "gear": "shield", "scale": 1.1},
	"vieux-paysan": {"body": "slim", "head": "straw", "gear": "scythe", "scale": 0.85},
	"taureau": {"body": "round", "head": "horns", "gear": "shield", "scale": 1.15},
	"fermier-geant": {"body": "round", "head": "straw", "gear": "scythe", "scale": 1.35},
	# nains
	"forgeron": {"body": "round", "head": "helmet", "gear": "hammer", "scale": 0.9},
	"garde-de-pierre": {"body": "broad", "head": "helmet", "gear": "shield", "scale": 1.0},
	"mineur": {"body": "round", "head": "helmet", "gear": "hammer", "scale": 0.85},
	"bastion": {"body": "broad", "head": "helmet", "gear": "shield", "scale": 1.3},
	# nomades
	"cavalier-des-dunes": {"body": "slim", "head": "hood", "gear": "lance", "scale": 0.95, "lean": 0.3},
	"eclaireur-du-desert": {"body": "slim", "head": "hood", "gear": "bow", "scale": 0.85, "lean": 0.3},
	"chamane": {"body": "slim", "head": "hat", "gear": "staff", "scale": 1.0},
	# marchands
	"colporteur": {"body": "normal", "head": "hat", "gear": "sack", "scale": 0.9},
	"negociant": {"body": "round", "head": "hat", "gear": "sack", "scale": 1.05},
	"garde-du-comptoir": {"body": "broad", "head": "hat", "gear": "shield", "scale": 1.05},
	"mercenaire": {"body": "normal", "head": "helmet", "gear": "sword", "scale": 1.05, "lean": 0.25},
}


## Recette d'une carte ; une carte inconnue reçoit la recette par défaut (jamais de plantage).
static func for_card(card_id: String) -> Dictionary:
	return RECIPES.get(card_id, DEFAULT)
