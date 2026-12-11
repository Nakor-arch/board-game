## Decks imposés par peuple (port de packages/hexfight/src/decks.ts).
extends RefCounted

const CORE: Array = [
	"recrue", "recrue", "eclaireur", "eclaireur", "sentinelle", "soldat", "soldat", "cavalier", "rempart",
	"capitaine", "colosse", "geant", "eclair", "eclair", "bandage", "inspiration", "renfort",
]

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
		out[p] = CORE + SIGNATURE[p]
	return out


static func build_deck(people_id: String) -> Array:
	return PEOPLE_DECKS[people_id].duplicate()
