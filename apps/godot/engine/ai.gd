## IA (port de packages/hexfight/src/ai.ts). Déterministe pour une vue donnée.
## Tous les tris du TS sont stables : ils passent par Util.stable_sort (départage par index d'origine).
extends RefCounted

const Config = preload("res://engine/config.gd")
const Cards = preload("res://engine/cards.gd")
const HeroPowers = preload("res://engine/hero_powers.gd")
const Options = preload("res://engine/options.gd")
const Util = preload("res://engine/util.gd")
const Board = preload("res://engine/board.gd")


static func _strength(m: Dictionary) -> int:
	return m.attack + m.health


static func _enemy_hero_target(view: Dictionary) -> Variant:
	var foes: Array = []
	for p in view.players:
		if p.id != view.me and p.alive:
			foes.append(p)
	foes = Util.stable_sort(foes, func(a, b): return a.hp - b.hp)
	return {"kind": "hero", "player": foes[0].id} if foes.size() > 0 else null


static func _best_minion(board: Array) -> Variant:
	var sorted: Array = Util.stable_sort(board, func(a, b): return _strength(b) - _strength(a))
	return sorted[0] if sorted.size() > 0 else null


static func _target_for(view: Dictionary, me: Dictionary, effect: Variant) -> Variant:
	if effect == null:
		return null
	if effect.kind == "damage" and effect.target == "enemyAny":
		return _enemy_hero_target(view)
	if effect.kind == "buff":
		var best: Variant = _best_minion(me.board)
		return {"kind": "minion", "uid": best.uid} if best != null else null
	if effect.kind == "heal":
		return {"kind": "hero", "player": me.id}
	return null


static func _play_action(view: Dictionary, me: Dictionary) -> Variant:
	var hand: Array = me.hand if me.hand != null else []
	var order: Array = []
	for i in hand.size():
		order.append({"id": hand[i], "i": i})
	order = Util.stable_sort(order, func(a, b): return _cost(b.id) - _cost(a.id))
	for o in order:
		var card: Variant = Cards.CARDS.get(o.id)
		if card == null or card.cost > me.mana:
			continue
		var effect: Variant = card.get("effect") if card.type == "spell" else card.get("battlecry")
		if effect != null and effect.kind == "heal" and me.hp > Config.HERO_HP - 3:
			continue
		var action: Dictionary = {"type": "playCard", "player": me.id, "handIndex": o.i}
		if card.type == "minion":
			var cell: int = _best_cell(view, me, Options.place_cells(view, o.i))
			if cell < 0:
				continue
			action["cell"] = cell
		var target: Variant = _target_for(view, me, effect)
		if target != null:
			action["target"] = target
		if Options.check_action(view, action) == null:
			return action
	return null


## Distance de `cell` à la capitale adverse vivante la plus proche.
static func _front_distance(view: Dictionary, cell: int) -> int:
	var best: int = 1 << 30
	for p in view.players:
		if p.id != view.me and p.alive:
			best = mini(best, Board.distance(cell, p.capital))
	return best


## La case la plus avancée vers l'ennemi (à égalité : la première).
static func _best_cell(view: Dictionary, _me: Dictionary, cells: Array) -> int:
	var best: int = -1
	var best_d: int = 1 << 30
	for c in cells:
		var d: int = _front_distance(view, c)
		if d < best_d:
			best_d = d
			best = c
	return best


static func _cost(id: Variant) -> int:
	var c: Variant = Cards.CARDS.get(id)
	return c.cost if c != null else 0


static func _hero_power_action(view: Dictionary, me: Dictionary) -> Variant:
	if me.heroPowerUsed:
		return null
	var needs: String = HeroPowers.HERO_POWERS[me.peopleId].needs
	var action: Variant = null
	if needs == "none":
		action = {"type": "heroPower", "player": me.id}
	elif needs == "friendlyMinion":
		var pool: Array = []
		for m in me.board:
			if me.peopleId != "nomades" or m.exhausted:
				pool.append(m)
		var best: Variant = _best_minion(pool)
		if best != null:
			action = {"type": "heroPower", "player": me.id, "target": {"kind": "minion", "uid": best.uid}}
	elif needs == "friendlyAny":
		if me.hp <= Config.HERO_HP - 2:
			action = {"type": "heroPower", "player": me.id, "target": {"kind": "hero", "player": me.id}}
	elif needs == "handCard":
		var hand: Array = me.hand if me.hand != null else []
		if hand.size() > 1:
			var idx: int = 0
			for i in hand.size():
				if _cost(hand[i]) < _cost(hand[idx]):
					idx = i
			action = {"type": "heroPower", "player": me.id, "handIndex": idx}
	if action != null and Options.check_action(view, action) == null:
		return action
	return null


static func _minion_of(view: Dictionary, t: Dictionary) -> Variant:
	if t.kind != "minion":
		return null
	for p in view.players:
		for x in p.board:
			if x.uid == t.uid:
				return x
	return null


static func _hero_hp(view: Dictionary, t: Dictionary) -> float:
	if t.kind != "hero":
		return INF
	for p in view.players:
		if p.id == t.player:
			return float(p.hp)
	return INF


static func _combat_action(view: Dictionary, me: Dictionary) -> Variant:
	for m in me.board:
		var power: int = m.attack + m.bonusAttack
		if m.exhausted or m.attacked or power <= 0:
			continue
		var targets: Array = Options.attack_targets(view, m.uid)
		var kills: Array = []
		var heroes: Array = []
		var rest: Array = []
		for t in targets:
			var x: Variant = _minion_of(view, t)
			if x != null and x.health <= power and x.attack + x.bonusAttack < m.health:
				kills.append(t)
			elif t.kind == "hero":
				heroes.append(t)
			else:
				rest.append(t)
		kills = Util.stable_sort(kills, func(a, b): return _strength(_minion_of(view, b)) - _strength(_minion_of(view, a)))
		heroes = Util.stable_sort(heroes, func(a, b): return signi(int(_hero_hp(view, a) - _hero_hp(view, b))))
		for target in kills + heroes + rest:
			var action: Dictionary = {"type": "attack", "player": me.id, "attacker": m.uid, "target": target}
			if Options.check_action(view, action) == null:
				return action
	return _move_action(view, me)


## Avance un serviteur prêt vers la capitale adverse la plus proche (il ne quitte pas une case qu'il est en train de convertir).
static func _move_action(view: Dictionary, me: Dictionary) -> Variant:
	for m in me.board:
		if m.exhausted or m.moved:
			continue
		if view.cells[m.cell].kind == "terraforming":
			continue
		var here: int = _front_distance(view, m.cell)
		if here <= 1:
			continue
		var best: int = -1
		var best_d: int = here
		for c in Options.move_cells(view, m.uid):
			var d: int = _front_distance(view, c)
			if d < best_d:
				best_d = d
				best = c
		if best >= 0:
			return {"type": "move", "player": me.id, "uid": m.uid, "cell": best}
	return null


## Une action à la fois pour view.me. Toute action renvoyée est légale.
static func choose_action(view: Dictionary) -> Dictionary:
	var me: Dictionary = {}
	for p in view.players:
		if p.id == view.me:
			me = p
	if view.phase == "draft":
		var offer: Variant = null
		if view.draft != null and view.draft.offers.size() > 0:
			offer = view.draft.get("pick") if view.draft.get("pick") != null and view.draft.offers.has(view.draft.get("pick")) else view.draft.offers[0]
		if offer != null:
			return {"type": "choosePeople", "player": me.id, "peopleId": offer}
		return {"type": "timeout", "player": me.id}
	var found: Variant = null
	if view.phase == "play":
		found = _play_action(view, me)
		if found == null:
			found = _hero_power_action(view, me)
	else:
		found = _combat_action(view, me)
	return found if found != null else {"type": "nextStep", "player": me.id}
