## Cartes (port de packages/hexfight/src/cards.ts). Mêmes clés que `CardDef` ; une clé optionnelle non définie est absente.
extends RefCounted

static var list: Array = _build()
static var CARDS: Dictionary = _index(list)


static func _index(cards: Array) -> Dictionary:
	var out: Dictionary = {}
	for c in cards:
		out[c["id"]] = c
	return out


static func _minion(cards: Array, id: String, card_name: String, cost: int, attack: int, health: int, people_id: Variant, extra: Dictionary = {}) -> void:
	var c: Dictionary = {"id": id, "name": card_name, "cost": cost, "attack": attack, "health": health, "peopleId": people_id, "type": "minion"}
	c.merge(extra)
	cards.append(c)


static func _spell(cards: Array, id: String, card_name: String, cost: int, people_id: Variant, effect: Dictionary) -> void:
	cards.append({"id": id, "name": card_name, "cost": cost, "peopleId": people_id, "type": "spell", "effect": effect})


static func _build() -> Array:
	var cards: Array = []
	_minion(cards, "recrue", "Recrue", 1, 1, 2, null)
	_minion(cards, "eclaireur", "Éclaireur", 2, 2, 2, null)
	_minion(cards, "sentinelle", "Sentinelle", 2, 1, 3, null, { "keywords": ["taunt"] })
	_minion(cards, "soldat", "Soldat", 3, 3, 3, null)
	_minion(cards, "cavalier", "Cavalier", 4, 4, 2, null, { "keywords": ["charge"] })
	_minion(cards, "rempart", "Rempart", 4, 2, 6, null, { "keywords": ["taunt"] })
	_minion(cards, "capitaine", "Capitaine", 5, 5, 4, null)
	_minion(cards, "colosse", "Colosse", 6, 6, 7, null)
	_minion(cards, "geant", "Géant", 7, 8, 8, null)
	_spell(cards, "eclair", "Éclair", 2, null, { "kind": "damage", "amount": 3, "target": "enemyAny" })
	_spell(cards, "bandage", "Bandage", 1, null, { "kind": "heal", "amount": 3, "target": "friendlyAny" })
	_spell(cards, "inspiration", "Inspiration", 3, null, { "kind": "draw", "amount": 2 })
	_spell(cards, "renfort", "Renfort", 2, null, { "kind": "buff", "attack": 2, "health": 2, "target": "friendlyMinion" })
	_minion(cards, "rejeton", "Rejeton", 0, 1, 1, "sylvains", { "token": true })
	_minion(cards, "berserker", "Berserker", 3, 3, 3, "orques", { "keywords": ["charge"] })
	_spell(cards, "hurlement", "Hurlement", 1, "orques", { "kind": "buff", "attack": 3, "health": 0, "target": "friendlyMinion" })
	_minion(cards, "seigneur-orque", "Seigneur orque", 5, 6, 5, "orques", { "battlecry": { "kind": "damage", "amount": 3, "target": "enemyAny" } })
	_minion(cards, "epouvantail", "Épouvantail", 2, 2, 4, "fermiers", { "keywords": ["taunt"] })
	_spell(cards, "moisson", "Moisson", 2, "fermiers", { "kind": "heal", "amount": 5, "target": "friendlyAny" })
	_minion(cards, "fermier-geant", "Fermier géant", 5, 4, 7, "fermiers", { "battlecry": { "kind": "heal", "amount": 3, "target": "friendlyAny" } })
	_minion(cards, "forgeron", "Forgeron", 3, 2, 4, "nains", { "battlecry": { "kind": "armor", "amount": 1 } })
	_minion(cards, "garde-de-pierre", "Garde de pierre", 5, 4, 5, "nains", { "keywords": ["taunt"] })
	_spell(cards, "eboulement", "Éboulement", 4, "nains", { "kind": "damage", "amount": 3, "target": "allEnemyMinions" })
	_minion(cards, "cavalier-des-dunes", "Cavalier des dunes", 2, 2, 2, "nomades", { "keywords": ["charge"] })
	_minion(cards, "chamane", "Chamane", 3, 3, 3, "nomades", { "battlecry": { "kind": "draw", "amount": 1 } })
	_spell(cards, "mirage", "Mirage", 1, "nomades", { "kind": "draw", "amount": 1 })
	_minion(cards, "colporteur", "Colporteur", 2, 2, 2, "marchands", { "battlecry": { "kind": "draw", "amount": 1 } })
	_minion(cards, "negociant", "Négociant", 4, 3, 4, "marchands", { "battlecry": { "kind": "draw", "amount": 1 } })
	_spell(cards, "lingot", "Lingot", 1, "marchands", { "kind": "draw", "amount": 1 })
	_minion(cards, "dryade", "Dryade", 2, 2, 3, "sylvains", { "battlecry": { "kind": "summon", "cardId": "rejeton", "count": 1 } })
	_minion(cards, "ent", "Ent", 5, 4, 7, "sylvains", { "keywords": ["taunt"] })
	_spell(cards, "floraison", "Floraison", 2, "sylvains", { "kind": "summon", "cardId": "rejeton", "count": 2 })
	# cartes ajoutées avec le mode territoire (après la liste d'origine : son ordre reste celui de la référence)
	_spell(cards, "racines", "Racines", 1, "sylvains", { "kind": "summon", "cardId": "rejeton", "count": 1 })
	_minion(cards, "druide-ancien", "Druide ancien", 5, 4, 6, "sylvains", { "battlecry": { "kind": "summon", "cardId": "rejeton", "count": 2 } })
	_minion(cards, "taureau", "Taureau", 4, 4, 5, "fermiers", { "keywords": ["taunt"] })
	_minion(cards, "mineur", "Mineur", 2, 2, 3, "nains", { "battlecry": { "kind": "armor", "amount": 1 } })
	_minion(cards, "bastion", "Bastion", 6, 3, 9, "nains", { "keywords": ["taunt"], "battlecry": { "kind": "armor", "amount": 2 } })
	_spell(cards, "rune-de-pierre", "Rune de pierre", 2, "nains", { "kind": "buff", "attack": 0, "health": 3, "target": "friendlyMinion" })
	_minion(cards, "eclaireur-du-desert", "Éclaireur du désert", 1, 2, 1, "nomades", { "keywords": ["charge"], "battlecry": { "kind": "draw", "amount": 1 } })
	_minion(cards, "garde-du-comptoir", "Garde du comptoir", 3, 2, 5, "marchands", { "keywords": ["taunt"], "battlecry": { "kind": "draw", "amount": 1 } })
	_minion(cards, "mercenaire", "Mercenaire", 4, 5, 3, "marchands", { "keywords": ["charge"] })
	_minion(cards, "brute", "Brute", 2, 3, 2, "orques")
	_minion(cards, "louve-des-bois", "Louve des bois", 3, 3, 3, "sylvains", { "deathrattle": { "kind": "summon", "cardId": "rejeton", "count": 1 } })
	_minion(cards, "grange", "Grange", 3, 1, 6, "fermiers", { "keywords": ["taunt"], "deathrattle": { "kind": "heal", "amount": 5, "target": "ownHero" } })
	_minion(cards, "vieux-paysan", "Vieux paysan", 1, 2, 3, "fermiers", { "keywords": ["lifesteal"] })
	return cards
