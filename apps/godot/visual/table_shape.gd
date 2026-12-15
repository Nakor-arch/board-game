## Forme de la table : le contour des cases du plateau (en dents de scie), le dessus, le bord et la jupe qui le suivent.
## Tout est en unités « toile » du dessus (centre de la table en 0,0 ; x à droite, z vers le bas de l'écran).
extends RefCounted

const Board = preload("res://engine/board.gd")
const Sectors = preload("res://visual/sectors.gd")


## Contour extérieur des cases (boucle de points, sens trigonométrique dans le plan (x, z)).
static func outline() -> PackedVector2Array:
	var k: float = float(Sectors.TABLE.rim_outer) / 313.0   # pixels de référence → unités toile
	var r: float = Sectors.HEX_W / sqrt(3.0)
	var ids: Dictionary = {}     # sommet arrondi -> point
	var edges: Dictionary = {}   # arête (clé triée) -> {a, b, n}
	for i in Board.count():
		var c: Vector2 = Board.center(i)
		var vs: Array = []
		for j in 6:
			var a: float = deg_to_rad(60.0 * j - 30.0)
			var v := Vector2(c.x + r * cos(a), c.y + r * sin(a))
			var key := Vector2i(int(round(v.x * 10.0)), int(round(v.y * 10.0)))
			ids[key] = v
			vs.append(key)
		for j in 6:
			var a2: Vector2i = vs[j]
			var b2: Vector2i = vs[(j + 1) % 6]
			var ek: String = "%s_%s" % [str(minv(a2, b2)), str(maxv(a2, b2))]
			if edges.has(ek):
				edges[ek].n += 1
			else:
				edges[ek] = {"a": a2, "b": b2, "n": 1}
	var next: Dictionary = {}
	var first: Variant = null
	for e in edges.values():
		if e.n == 1:
			next[e.a] = e.b
			if first == null:
				first = e.a
	var out := PackedVector2Array()
	if first == null:
		return out
	var cur: Variant = first
	for _i in next.size():
		out.append(ids[cur] * k)
		cur = next[cur]
		if cur == first:
			break
	if area(out) < 0.0:
		out.reverse()
	return out


static func minv(a: Vector2i, b: Vector2i) -> Vector2i:
	return a if (a.x < b.x or (a.x == b.x and a.y <= b.y)) else b


static func maxv(a: Vector2i, b: Vector2i) -> Vector2i:
	return b if minv(a, b) == a else a


## Aire signée du polygone (positive quand il tourne dans le sens trigonométrique du plan (x, z)).
static func area(p: PackedVector2Array) -> float:
	var s: float = 0.0
	for i in p.size():
		var q: Vector2 = p[(i + 1) % p.size()]
		s += p[i].x * q.y - q.x * p[i].y
	return s / 2.0


## Polygone (sens positif) décalé de `d` vers l'extérieur : chaque sommet suit la bissectrice (angle vif, sans arrondi).
static func offset(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = p.size()
	for i in n:
		var prev: Vector2 = p[(i + n - 1) % n]
		var cur: Vector2 = p[i]
		var nxt: Vector2 = p[(i + 1) % n]
		var d1: Vector2 = (cur - prev).normalized()
		var d2: Vector2 = (nxt - cur).normalized()
		var n1 := Vector2(d1.y, -d1.x)   # normale extérieure d'un polygone positif
		var n2 := Vector2(d2.y, -d2.x)
		out.append(cur + (n1 + n2) * d / (1.0 + n1.dot(n2)))
	return out


static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Prisme dont le dessus (y1) suit `poly` : dessus triangulé et flancs jusqu'à y0.
static func prism(poly: PackedVector2Array, y0: float, y1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		var tri: Array = [_v3(poly[idx[i]], y1), _v3(poly[idx[i + 1]], y1), _v3(poly[idx[i + 2]], y1)]
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]).y > 0.0:   # faces horaires vues du dessus
			tri = [tri[0], tri[2], tri[1]]
		for v in tri:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	walls(st, poly, y0, y1, 1.0)
	return st.commit()


## Flancs verticaux le long de `poly` (normales vers l'extérieur si `side` = 1, vers l'intérieur si −1).
static func walls(st: SurfaceTool, poly: PackedVector2Array, y0: float, y1: float, side: float) -> void:
	var n: int = poly.size()
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var d: Vector2 = (b - a).normalized()
		var nm := Vector3(d.y, 0.0, -d.x) * side
		var quad: Array = [_v3(a, y1), _v3(b, y1), _v3(b, y0), _v3(a, y0)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			var t: Array = [quad[tri[0]], quad[tri[1]], quad[tri[2]]]
			if (t[1] - t[0]).cross(t[2] - t[0]).dot(nm) > 0.0:
				t = [t[0], t[2], t[1]]
			for v in t:
				st.set_normal(nm)
				st.add_vertex(v)


## Milieu et rangée de chaque arête de `poly`, pour choisir la bande de bordure : [{mid}].
static func edge_mids(poly: PackedVector2Array) -> Array:
	var out: Array = []
	for i in poly.size():
		out.append((poly[i] + poly[(i + 1) % poly.size()]) / 2.0)
	return out


## Bord : anneau entre `inner` et son décalage `outer` (mêmes indices), de y0 à y1. Pour le shader du bord :
## UV.x = abscisse le long du bord, UV.y = 0 côté extérieur → 1 côté intérieur (dessus) ou 0 en haut → 1 en bas (flancs) ; COLOR.r = rangée / 16.
static func ring(inner: PackedVector2Array, outer: PackedVector2Array, y0: float, y1: float, rows: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = inner.size()
	var s: float = 0.0
	for i in n:
		var j: int = (i + 1) % n
		var len_i: float = inner[i].distance_to(inner[j])
		var col := Color(float(rows[i]) / 16.0, 0.0, 0.0)
		# dessus
		_emit(st, [_v3(inner[i], y1), _v3(inner[j], y1), _v3(outer[j], y1), _v3(outer[i], y1)],
				[Vector2(s, 1.0), Vector2(s + len_i, 1.0), Vector2(s + len_i, 0.0), Vector2(s, 0.0)], Vector3.UP, col)
		# flanc extérieur
		var d: Vector2 = (outer[j] - outer[i]).normalized()
		_emit(st, [_v3(outer[i], y1), _v3(outer[j], y1), _v3(outer[j], y0), _v3(outer[i], y0)],
				[Vector2(s, 0.0), Vector2(s + len_i, 0.0), Vector2(s + len_i, 1.0), Vector2(s, 1.0)], Vector3(d.y, 0.0, -d.x), col)
		# flanc intérieur
		var di: Vector2 = (inner[j] - inner[i]).normalized()
		_emit(st, [_v3(inner[i], y1), _v3(inner[j], y1), _v3(inner[j], y0), _v3(inner[i], y0)],
				[Vector2(s, 0.0), Vector2(s + len_i, 0.0), Vector2(s + len_i, 1.0), Vector2(s, 1.0)], Vector3(-di.y, 0.0, di.x), col)
		s += len_i
	return st.commit()


static func _emit(st: SurfaceTool, quad: Array, uvs: Array, nm: Vector3, col: Color) -> void:
	for tri in [[0, 1, 2], [0, 2, 3]]:
		var ids: Array = tri
		if (quad[ids[1]] - quad[ids[0]]).cross(quad[ids[2]] - quad[ids[0]]).dot(nm) > 0.0:
			ids = [tri[0], tri[2], tri[1]]
		for i in ids:
			st.set_normal(nm)
			st.set_color(col)
			st.set_uv(uvs[i])
			st.add_vertex(quad[i])
