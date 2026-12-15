## Decks imposés par peuple (port de packages/hexfight/src/decks.ts).
extends RefCounted

## 15 cartes neutres (le jeu n'en a que 13 différentes : doublons voulus) + 15 cartes de peuple (ses cartes propres en 2 à 4 exemplaires, voir SIGNATURE).
const CORE: Array = [
	"recrue", "recrue", "eclaireur", "eclaireur", "sentinelle", "soldat", "soldat", "cavalier", "rempart",
	"capitaine", "colosse", "geant", "eclair", "bandage", "inspiration",
]
## Cartes propres de chaque peuple, avec leur nombre d'exemplaires dans le deck (15 par peuple).
const SIGNATURE := {
	"orques": [["berserker", 4], ["hurlement", 3], ["seigneur-orque", 4], ["brute", 4]],
	"fermiers": [["epouvantail", 2], ["moisson", 2], ["fermier-geant", 2], ["taureau", 3], ["grange", 3], ["vieux-paysan", 3]],
	"nains": [["forgeron", 3], ["garde-de-pierre", 3], ["eboulement", 2], ["mineur", 3], ["bastion", 2], ["rune-de-pierre", 2]],
	"nomades": [["cavalier-des-dunes", 4], ["chamane", 4], ["mirage", 3], ["eclaireur-du-desert", 4]],
	"marchands": [["colporteur", 3], ["negociant", 3], ["lingot", 3], ["garde-du-comptoir", 3], ["mercenaire", 3]],
	"sylvains": [["dryade", 3], ["ent", 2], ["floraison", 2], ["racines", 2], ["druide-ancien", 2], ["louve-des-bois", 4]],
}

static var PEOPLE_DECKS: Dictionary = _build()


static func _build() -> Dictionary:
	var out: Dictionary = {}
	for p in SIGNATURE:
		var own: Array = []
		for entry in SIGNATURE[p]:
			for i in entry[1]:
				own.append(entry[0])
		out[p] = CORE + own
	return out


static func build_deck(people_id: String) -> Array:
	return PEOPLE_DECKS[people_id].duplicate()
