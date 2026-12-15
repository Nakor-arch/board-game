## Plateau de cases hexagonales du mode territoire : géométrie pure (voisinage, distance, capitales), sans état de partie.
## Les cases sont celles de `Sectors.grid()` (pointes en haut), dans le même ordre : l'indice d'une case sert partout.
extends RefCounted

const Sectors = preload("res://visual/sectors.gd")

static var _centers: Array = []
static var _neighbors: Array = []


static func _build() -> void:
	if not _centers.is_empty():
		return
	_centers = Sectors.grid()
	for a in _centers.size():
		var nb: Array = []
		for b in _centers.size():
			if a != b and _centers[a].distance_to(_centers[b]) < Sectors.HEX_W * 1.1:
				nb.append(b)
		_neighbors.append(nb)


static func count() -> int:
	_build()
	return _centers.size()


## Centre de la case, en pixels de référence (centre de la table en 0,0).
static func center(i: int) -> Vector2:
	_build()
	return _centers[i]


static func neighbors(i: int) -> Array:
	_build()
	return _neighbors[i]


static func adjacent(a: int, b: int) -> bool:
	return neighbors(a).has(b)


## Nombre de pas hexagonaux entre deux cases (parcours en largeur).
static func distance(a: int, b: int) -> int:
	if a == b:
		return 0
	var seen: Dictionary = {a: 0}
	var queue: Array = [a]
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		for nb in neighbors(cur):
			if not seen.has(nb):
				seen[nb] = seen[cur] + 1
				if nb == b:
					return seen[nb]
				queue.append(nb)
	return -1


## Sièges autour de la table : le joueur 0 en bas, puis (même ordre que l'écran) `positions_for(n - 1)`.
static func seat_positions(n: int) -> Array:
	var opp: Array = ["top"] if n <= 2 else (["left", "right"] if n == 3 else ["top", "left", "right"])
	return ["mine"] + opp


## Case de capitale du joueur d'indice `index` : la plus reculée (vers son siège) et la plus centrée de son secteur.
static func capital_cell(index: int, n: int) -> int:
	_build()
	var pos: String = seat_positions(n)[index]
	var sec: Dictionary = {}
	for s in Sectors.for_players(n):
		if s.pos == pos:
			sec = s
	var dir: Vector2 = Sectors.seat_dir(pos, n)
	var perp := Vector2(-dir.y, dir.x)
	var best: int = -1
	var best_k: float = -INF
	for i in _centers.size():
		var c: Vector2 = _centers[i]
		if c.length() < Sectors.CENTER_HOLE:
			continue
		var ang: float = fposmod(rad_to_deg(atan2(c.x, -c.y)) - float(sec.start), 360.0)
		if ang < Sectors.WEDGE_MARGIN or ang > float(sec.width) - Sectors.WEDGE_MARGIN:
			continue
		var k: float = c.dot(dir) * 1.6 - 0.7 * absf(c.dot(perp)) - (0.01 if c.dot(perp) > 0.0 else 0.0)
		if k > best_k:
			best_k = k
			best = i
	return best
