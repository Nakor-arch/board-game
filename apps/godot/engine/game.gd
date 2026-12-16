## Création de partie (port de packages/hexfight/src/game.ts).
extends RefCounted

const Config = preload("res://engine/config.gd")
const Peoples = preload("res://engine/peoples.gd")
const Rng = preload("res://engine/rng.gd")
const DraftOffers = preload("res://engine/draft_offers.gd")
const Decks = preload("res://engine/decks.gd")
const Turn = preload("res://engine/turn.gd")
const Territory = preload("res://engine/territory.gd")


static func _shuffle(state: Dictionary, arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var r: Array = Rng.next_random(state.rng)
		state.rng = r[1]
		var j: int = int(floor(r[0] * (i + 1)))
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## Mélange les decks, distribue les mains et lance le premier tour.
static func begin_play(state: Dictionary) -> void:
	for p in state.players:
		p.deck = Decks.build_deck(p.peopleId)
		_shuffle(state, p.deck)
		p.hand = p.deck.slice(0, Config.START_HAND)
		p.deck = p.deck.slice(Config.START_HAND)
	state.current = 0
	state.round = 1
	Turn.start_turn(state)


## opts : {seed, players: [{id, name, isAI, peopleId?}], draft?}
static func new_game(opts: Dictionary) -> Dictionary:
	var n: int = opts.players.size()
	if n < 2 or n > 4:
		push_error("HexFight se joue de 2 à 4 joueurs.")
		return {}
	var players: Array = []
	for i in n:
		var p: Dictionary = opts.players[i]
		players.append({
			"id": p.id, "name": p.name, "isAI": p.isAI, "peopleId": p.get("peopleId", Peoples.IDS[i]),
			"hp": Config.HERO_HP, "armor": 0, "mana": 0, "maxMana": 0, "deck": [], "hand": [], "board": [], "heroPowerUsed": false, "alive": true,
			"capital": -1, "terraUsed": false,
		})
	var state: Dictionary = {
		"rng": opts.seed, "players": players, "current": 0, "round": 1, "phase": "draft", "draft": null, "nextUid": 1,
		"finished": false, "winner": null, "log": [],
	}
	state["cells"] = Territory.new_cells(players)
	if opts.get("draft", false):
		var first: Dictionary = DraftOffers.draw_offers(state.rng, [])
		state.rng = first.rng
		state.draft = {"offers": first.offers, "taken": [], "pick": first.pick}
	else:
		begin_play(state)
	return state
