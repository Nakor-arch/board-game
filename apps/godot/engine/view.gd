## Vue d'un joueur (port de packages/hexfight/src/view.ts) : mains et decks adverses retirés, hasard masqué.
extends RefCounted


static func view_for(state: Dictionary, me: String) -> Dictionary:
	var copy: Dictionary = state.duplicate(true)
	var chooser: Variant = null
	if copy.current >= 0 and copy.current < copy.players.size():
		chooser = copy.players[copy.current].id
	var players: Array = []
	for p in copy.players:
		var pv: Dictionary = p.duplicate()
		pv.erase("deck")
		pv.erase("hand")
		pv["handSize"] = p.hand.size()
		pv["deckSize"] = p.deck.size()
		pv["hand"] = p.hand if p.id == me else null
		players.append(pv)
	var view: Dictionary = copy.duplicate()
	view.erase("rng")
	view.erase("players")
	view.erase("draft")
	view["players"] = players
	view["me"] = me
	var draft: Variant = copy.draft
	if draft != null:
		view["draft"] = {"offers": draft.offers if chooser == me else [], "taken": draft.taken, "pick": draft.get("pick") if chooser == me else null}
	else:
		view["draft"] = null
	return view
