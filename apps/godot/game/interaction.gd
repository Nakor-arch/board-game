## Analyse des interactions possibles pour le joueur de la vue (port de packages/hexfight/src/presentation/interaction.ts).
## Résultat : {kind: "direct"} | {kind: "target", targets} | {kind: "discard", indexes} | {kind: "blocked", reason}
extends RefCounted

const Options = preload("res://engine/options.gd")
const HeroPowers = preload("res://engine/hero_powers.gd")


static func is_my_turn(view: Dictionary) -> bool:
	if view.finished or view.phase == "draft":
		return false
	return view.players[view.current].id == view.me


static func _me(view: Dictionary) -> Dictionary:
	for p in view.players:
		if p.id == view.me:
			return p
	return {}


static func candidates(view: Dictionary) -> Array:
	var out: Array = []
	for p in view.players:
		if not p.alive:
			continue
		out.append({"kind": "hero", "player": p.id})
		for m in p.board:
			out.append({"kind": "minion", "uid": m.uid})
	return out


static func _with_target(base: Dictionary, target: Dictionary) -> Dictionary:
	var a: Dictionary = base.duplicate()
	a["target"] = target
	return a


static func _targeted_or_blocked(view: Dictionary, base: Dictionary, reason: String) -> Dictionary:
	var targets: Array = []
	for target in candidates(view):
		if Options.check_action(view, _with_target(base, target)) == null:
			targets.append(target)
	if targets.size() > 0:
		return {"kind": "target", "targets": targets}
	return {"kind": "blocked", "reason": reason}


static func analyze_card(view: Dictionary, hand_index: int) -> Dictionary:
	var base: Dictionary = {"type": "playCard", "player": view.me, "handIndex": hand_index}
	var reason: Variant = Options.check_action(view, base)
	if reason == null:
		return {"kind": "direct"}
	return _targeted_or_blocked(view, base, reason)


static func analyze_hero_power(view: Dictionary) -> Dictionary:
	var me: Dictionary = _me(view)
	var base: Dictionary = {"type": "heroPower", "player": view.me}
	if HeroPowers.HERO_POWERS[me.peopleId].needs == "handCard":
		var indexes: Array = []
		var hand: Array = me.get("hand", [])
		for i in hand.size():
			var a: Dictionary = base.duplicate()
			a["handIndex"] = i
			if Options.check_action(view, a) == null:
				indexes.append(i)
		if indexes.size() > 0:
			return {"kind": "discard", "indexes": indexes}
		var a0: Dictionary = base.duplicate()
		a0["handIndex"] = 0
		var r: Variant = Options.check_action(view, a0)
		return {"kind": "blocked", "reason": r if r != null else "Pouvoir indisponible."}
	var reason: Variant = Options.check_action(view, base)
	if reason == null:
		return {"kind": "direct"}
	return _targeted_or_blocked(view, base, reason)


static func attack_options(view: Dictionary, uid: int) -> Array:
	var out: Array = []
	for target in Options.attack_targets(view, uid):
		if Options.check_action(view, {"type": "attack", "player": view.me, "attacker": uid, "target": target}) == null:
			out.append(target)
	return out


static func ready_attackers(view: Dictionary) -> Array:
	if view.phase != "combat" or not is_my_turn(view):
		return []
	var out: Array = []
	for m in _me(view).board:
		if not m.exhausted and not m.attacked and m.attack + m.bonusAttack > 0 and attack_options(view, m.uid).size() > 0:
			out.append(m.uid)
	return out
