## Choix des peuples (port de packages/hexfight/src/draft.ts).
extends RefCounted

const DraftOffers = preload("res://engine/draft_offers.gd")
const Game = preload("res://engine/game.gd")
const Util = preload("res://engine/util.gd")


static func choose_people(state: Dictionary, a: Dictionary) -> Dictionary:
	var d: Variant = state.draft
	if state.phase != "draft" or d == null:
		return {"ok": false, "error": "Le choix des peuples est terminé."}
	var chooser: Dictionary = state.players[state.current]
	if not Util.same(chooser.id, a.get("player")):
		return {"ok": false, "error": "Ce n’est pas à vous de choisir."}
	var people: Variant = a.get("peopleId")
	if d.taken.has(people):
		return {"ok": false, "error": "Ce peuple est déjà pris."}
	if not d.offers.has(people):
		return {"ok": false, "error": "Ce peuple ne vous est pas proposé."}
	chooser.peopleId = people
	d.taken.append(people)
	state.log.append("%s choisit %s." % [chooser.name, people])
	if state.current + 1 < state.players.size():
		state.current += 1
		var nxt: Dictionary = DraftOffers.draw_offers(state.rng, d.taken)
		d.offers = nxt.offers
		d.pick = nxt.pick
		state.rng = nxt.rng
	else:
		state.draft = null
		Game.begin_play(state)
	return {"ok": true, "state": state}


static func choose_first_offer(state: Dictionary, player: Variant) -> Dictionary:
	var offer: Variant = null
	if state.draft != null and state.draft.offers.size() > 0:
		offer = state.draft.offers[0]
	if offer == null:
		return {"ok": false, "error": "Le choix des peuples est terminé."}
	return choose_people(state, {"type": "choosePeople", "player": player, "peopleId": offer})
