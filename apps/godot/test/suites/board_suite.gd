## Géométrie du plateau de cases (mode territoire) : voisinage, distance, capitales.
extends RefCounted

const Board = preload("res://engine/board.gd")


static func run(t) -> void:
	var n: int = Board.count()
	t.ok(n >= 40 and n <= 90, "le plateau compte entre 40 et 90 cases (%d)" % n)
	var sym := true
	var degrees_ok := true
	var dist_ok := true
	for a in n:
		var nb: Array = Board.neighbors(a)
		degrees_ok = degrees_ok and nb.size() >= 2 and nb.size() <= 6
		for b in nb:
			sym = sym and Board.neighbors(b).has(a) and Board.adjacent(a, b) and Board.distance(a, b) == 1
		dist_ok = dist_ok and Board.distance(a, a) == 0
	t.ok(degrees_ok, "chaque case a de 2 à 6 voisines")
	t.ok(sym, "le voisinage est symétrique et à distance 1")
	t.ok(dist_ok, "distance d'une case à elle-même = 0")
	t.ok(Board.distance(0, n - 1) > 5, "les deux extrémités sont éloignées")
	t.eq(Board.seat_positions(2), ["mine", "top"], "sièges à 2")
	t.eq(Board.seat_positions(3), ["mine", "left", "right"], "sièges à 3")
	t.eq(Board.seat_positions(4), ["mine", "top", "left", "right"], "sièges à 4")
	for players in [2, 3, 4]:
		var caps: Array = []
		for i in players:
			caps.append(Board.capital_cell(i, players))
		var distinct := true
		var far := true
		for i in players:
			for j in range(i + 1, players):
				distinct = distinct and caps[i] != caps[j]
				far = far and Board.distance(caps[i], caps[j]) >= 4
		t.ok(distinct, "%d joueurs : capitales distinctes" % players)
		t.ok(far, "%d joueurs : capitales à au moins 4 cases les unes des autres" % players)
