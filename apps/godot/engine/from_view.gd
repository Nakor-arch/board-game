## Reconstruit un état pour valider la légalité d'actions (port de packages/hexfight/src/fromView.ts) :
## cartes cachées = "?", hasard neutre.
extends RefCounted


static func state_from_view(view: Dictionary) -> Dictionary:
	var copy: Dictionary = view.duplicate(true)
	var players: Array = []
	for p in copy.players:
		var ps: Dictionary = p.duplicate()
		ps.erase("handSize")
		ps.erase("deckSize")
		ps.erase("hand")
		if p.hand != null:
			ps["hand"] = p.hand
		else:
			var h: Array = []
			for i in p.handSize:
				h.append("?")
			ps["hand"] = h
		var d: Array = []
		for i in p.deckSize:
			d.append("?")
		ps["deck"] = d
		players.append(ps)
	var state: Dictionary = copy.duplicate()
	state.erase("me")
	state.erase("players")
	state.erase("draft")
	state["rng"] = 0
	state["players"] = players
	var draft: Variant = copy.draft
	state["draft"] = {"offers": draft.offers, "taken": draft.taken} if draft != null else null
	return state
