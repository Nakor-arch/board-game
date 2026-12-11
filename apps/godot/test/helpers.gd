## Fabrication d'états de test (équivalent de apps/web/test/hexfight/helpers.ts).
extends RefCounted

const Game = preload("res://engine/game.gd")
const Cards = preload("res://engine/cards.gd")
const View = preload("res://engine/view.gd")


## n joueurs : « human » puis « ai0 »… ; people : peuples imposés (optionnel). Pas de draft : la partie est lancée.
static func mk_state(n: int = 2, people: Array = []) -> Dictionary:
	var players: Array = []
	for i in n:
		var p: Dictionary = {"id": "human" if i == 0 else "ai%d" % (i - 1), "name": "Moi" if i == 0 else "IA %d" % i, "isAI": i > 0}
		if i < people.size():
			p["peopleId"] = people[i]
		players.append(p)
	return Game.new_game({"seed": 1, "players": players})


static func mk(uid: int, card_id: String = "soldat", overrides: Dictionary = {}) -> Dictionary:
	var c: Dictionary = Cards.CARDS[card_id]
	var m: Dictionary = {
		"uid": uid, "cardId": card_id, "attack": c.attack, "health": c.health, "maxHealth": c.health,
		"keywords": c.get("keywords", []).duplicate(), "exhausted": false, "attacked": false, "bonusAttack": 0,
	}
	m.merge(overrides, true)
	return m


static func v(state: Dictionary) -> Dictionary:
	return View.view_for(state, "human")
