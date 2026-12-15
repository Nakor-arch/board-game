## Tours et étapes (port de packages/hexfight/src/turn.ts).
extends RefCounted

const Config = preload("res://engine/config.gd")
const Effects = preload("res://engine/effects.gd")
const Util = preload("res://engine/util.gd")
const Territory = preload("res://engine/territory.gd")


static func start_turn(state: Dictionary) -> void:
	var p: Dictionary = state.players[state.current]
	p.maxMana = mini(Config.MAX_MANA, p.maxMana + 1)
	p.mana = p.maxMana
	p.heroPowerUsed = false
	for m in p.board:
		m.exhausted = false
		m.attacked = false
		m.moved = false
	Territory.start_of_turn(state, p)
	state.phase = "play"
	Effects.draw_card(state, p)
	Effects.remove_dead(state)
	settle(state)


static func _finish_by_limit(state: Dictionary) -> void:
	var alive: Array = []
	for p in state.players:
		if p.alive:
			alive.append(p)
	var index_of := func(x: Dictionary) -> int:
		for i in state.players.size():
			if state.players[i].id == x.id:
				return i
		return -1
	alive = Util.stable_sort(alive, func(a, b):
		var ta: int = Territory.count(state, a.id)
		var tb: int = Territory.count(state, b.id)
		if tb != ta:
			return tb - ta
		if b.hp != a.hp:
			return b.hp - a.hp
		return index_of.call(a) - index_of.call(b))
	state.finished = true
	state.winner = alive[0].id if alive.size() > 0 else null
	state.log.append("Limite de %d tours atteinte : %s l'emporte." % [Config.MAX_ROUNDS, alive[0].name if alive.size() > 0 else "personne"])


## Passe au joueur vivant suivant et démarre son tour.
static func advance_turn(state: Dictionary) -> void:
	if state.finished:
		return
	var out: Dictionary = state.players[state.current]
	for m in out.board:
		m.bonusAttack = 0
	var n: int = state.players.size()
	var k: int = state.current
	while true:
		k = (k + 1) % n
		if state.players[k].alive:
			break
	if k <= state.current:
		state.round += 1
	if state.round > Config.MAX_ROUNDS:
		_finish_by_limit(state)
		return
	state.current = k
	start_turn(state)


## Si le joueur courant a été éliminé, le tour passe au suivant.
static func settle(state: Dictionary) -> void:
	if not state.finished and not state.players[state.current].alive:
		advance_turn(state)


static func next_step(state: Dictionary, _a: Dictionary) -> Dictionary:
	if state.phase == "play":
		state.phase = "combat"
	else:
		advance_turn(state)
	Effects.check_end(state)
	return {"ok": true, "state": state}


static func winner_of(state: Dictionary) -> Variant:
	return state.winner


static func timeout(state: Dictionary, a: Dictionary) -> Dictionary:
	if state.phase == "draft":
		# chargement tardif : draft.gd → game.gd → turn.gd formerait un cycle de preload
		return load("res://engine/draft.gd").choose_first_offer(state, a.get("player"))
	return next_step(state, a)
