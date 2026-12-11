## Différences visibles entre deux vues et secousse (port de anim.ts).
extends RefCounted


## {changes: [{target, delta, dead}], newMinions: [uid]} : vie/armure gagnées ou perdues, serviteurs détruits ou blessés.
static func diff_views(prev: Dictionary, next: Dictionary) -> Dictionary:
	var changes: Array = []
	var new_minions: Array = []
	for np in next.players:
		var pp: Variant = _find(prev.players, np.id)
		if pp == null:
			continue
		var delta: int = np.hp + np.armor - (pp.hp + pp.armor)
		if delta != 0:
			changes.append({"target": {"kind": "hero", "player": np.id}, "delta": delta, "dead": false})
		for m in np.board:
			if not _has_uid(pp.board, m.uid):
				new_minions.append(m.uid)
	for pp in prev.players:
		var np: Variant = _find(next.players, pp.id)
		for m in pp.board:
			var after: Variant = null
			if np != null:
				for x in np.board:
					if x.uid == m.uid:
						after = x
			if after == null:
				changes.append({"target": {"kind": "minion", "uid": m.uid}, "delta": -m.health, "dead": true})
			elif after.health != m.health:
				changes.append({"target": {"kind": "minion", "uid": m.uid}, "delta": after.health - m.health, "dead": false})
	return {"changes": changes, "newMinions": new_minions}


static func _find(players: Array, id: String) -> Variant:
	for p in players:
		if p.id == id:
			return p
	return null


static func _has_uid(board: Array, uid: int) -> bool:
	for m in board:
		if m.uid == uid:
			return true
	return false


## Intensité (px) de la secousse : plus les dégâts sont forts, plus l'écran tremble.
static func shake_intensity(changes: Array) -> float:
	var dmg: float = -1.0
	var any_dead: bool = false
	var hero_hit: bool = false
	for c in changes:
		if c.delta < 0:
			var v: float = maxf(-c.delta, 3.0) if c.dead else float(-c.delta)
			dmg = maxf(dmg, v)
			any_dead = any_dead or c.dead
			hero_hit = hero_hit or c.target.kind == "hero"
	if dmg < 0.0:
		return 0.0
	return minf(16.0, 4.0 + dmg * 1.4 + (3.0 if any_dead else 0.0) + (2.0 if hero_hit else 0.0))


## Décalages (px) d'une secousse : va-et-vient décroissant, part et revient à zéro.
static func shake_offsets(intensity: float, steps: int = 9) -> Array:
	var f: Array = [Vector2.ZERO]
	for i in range(1, steps + 1):
		var k: float = 1.0 - float(i) / float(steps + 1)
		var sx: float = 1.0 if i % 2 == 1 else -1.0
		var sy: float = -1.0 if i % 3 == 0 else 1.0
		f.append(Vector2(sx * intensity * k, sy * intensity * 0.6 * k * (-1.0 if i % 2 == 1 else 1.0)))
	f.append(Vector2.ZERO)
	return f
