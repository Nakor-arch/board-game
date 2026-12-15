## Decks imposés par peuple (port de packages/hexfight/src/decks.ts).
extends RefCounted

## 15 cartes neutres (le jeu n'en a que 13 différentes : doublons voulus) + 15 cartes de peuple (5 exemplaires de chacune des 3 cartes propres).
const CORE: Array = [
	"recrue", "recrue", "eclaireur", "eclaireur", "sentinelle", "soldat", "soldat", "cavalier", "rempart",
	"capitaine", "colosse", "geant", "eclair", "bandage", "inspiration",
]
const SIGNATURE_COPIES := 5

const SIGNATURE := {
	"orques": ["berserker", "hurlement", "seigneur-orque"],
	"fermiers": ["epouvantail", "moisson", "fermier-geant"],
	"nains": ["forgeron", "garde-de-pierre", "eboulement"],
	"nomades": ["cavalier-des-dunes", "chamane", "mirage"],
	"marchands": ["colporteur", "negociant", "lingot"],
	"sylvains": ["dryade", "ent", "floraison"],
}

static var PEOPLE_DECKS: Dictionary = _build()


static func _build() -> Dictionary:
	var out: Dictionary = {}
	for p in SIGNATURE:
		var own: Array = []
		for c in SIGNATURE[p]:
			for i in SIGNATURE_COPIES:
				own.append(c)
		out[p] = CORE + own
	return out


static func build_deck(people_id: String) -> Array:
	return PEOPLE_DECKS[people_id].duplicate()
