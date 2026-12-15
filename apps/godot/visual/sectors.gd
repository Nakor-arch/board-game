## Secteurs de la table carrée et grille hexagonale sur laquelle se posent les serviteurs. Angles en degrés, 0° = haut, sens horaire.
extends RefCounted

## Toile 2048 px ; le bord extérieur de la table est à 978 du centre, le dessus à 900 (demi-côtés d'un carré).
const TABLE := {"canvas": 2048, "rim_outer": 978, "surface": 900}


## Moi toujours en bas ; adversaires : 2 joueurs → haut ; 3 → gauche et droite ; 4 → gauche, haut, droite.
static func for_players(n: int) -> Array:
	if n <= 2:
		return [{"pos": "mine", "start": 90, "width": 180}, {"pos": "top", "start": 270, "width": 180}]
	if n == 3:
		return [{"pos": "mine", "start": 120, "width": 120}, {"pos": "left", "start": 240, "width": 120}, {"pos": "right", "start": 0, "width": 120}]
	return [
		{"pos": "mine", "start": 135, "width": 90}, {"pos": "left", "start": 225, "width": 90},
		{"pos": "top", "start": 315, "width": 90}, {"pos": "right", "start": 45, "width": 90},
	]


## Taille d'un serviteur posé sur la table (le même à tous les nombres de joueurs : une case de la grille).
static func minion_size(_n: int) -> Vector2:
	return Vector2(64, 70)


## Bande, en haut de la zone de la table, laissée à l'avatar du joueur d'en face (la table commence dessous).
const TOP_STRIP := 72.0
## Mise en page de référence : demi-côté du bord de la table = 238 (voir `TableScene.REF_RIM`) ; le dessus fait 900/978 de cela.
const REF_CANVAS := 498.3
## Du haut d'un emplacement de serviteur jusqu'à ses pieds (pixels de référence du nœud).
const FOOT := 30.0
## Grille hexagonale (pointes en haut) : largeur d'une case, en pixels de référence ; environ 7 cases de large et 7 de haut sur le dessus.
const HEX_W := 60.0
const HEX_ROW := HEX_W * 0.8660254   # distance entre deux rangées
## Une case est écartée si elle touche presque la frontière de secteur ou le centre (aucun joueur n'y est chez lui).
const WEDGE_MARGIN := 5.0
const CENTER_HOLE := 36.0


## Demi-côté du dessus de la table, en pixels de référence.
static func surface_half() -> float:
	return float(TABLE.surface) / float(TABLE.rim_outer) * 238.0


## Centres des cases de la grille dont le centre est sur le dessus (celles du bord peuvent être coupées) (pixels de référence, centre de la table en 0,0).
static func grid() -> Array:
	var out: Array = []
	var half: float = surface_half()
	var jmax: int = int(floor(half / HEX_ROW))   # rangées dont le centre est sur le dessus : celles du bord sont coupées par la table
	for j in range(-jmax, jmax + 1):
		var off: float = HEX_W / 2.0 if (j % 2 != 0) else 0.0
		var y: float = j * HEX_ROW
		var imax: int = int(ceil(half / HEX_W)) + 1
		for i in range(-imax, imax + 1):
			var x: float = i * HEX_W + off
			if absf(x) <= half + 0.01:
				out.append(Vector2(x, y))
	return out


## Direction du siège de `pos` vers le centre vue du siège : vecteur unitaire du centre vers le siège.
static func seat_dir(pos: String, n: int) -> Vector2:
	for sec in for_players(n):
		if sec.pos == pos:
			var a: float = deg_to_rad(float(sec.start) + float(sec.width) / 2.0)
			return Vector2(sin(a), -cos(a))
	return Vector2(0, 1)


## Cases où peuvent se poser les serviteurs du joueur de `pos`, de la plus voulue (devant, au milieu) à la moins voulue.
static func cells(pos: String, n: int) -> Array:
	var sec: Dictionary = {}
	for s in for_players(n):
		if s.pos == pos:
			sec = s
	if sec.is_empty():
		return []
	var dir: Vector2 = seat_dir(pos, n)
	var perp := Vector2(-dir.y, dir.x)
	var scored: Array = []
	for c in grid():
		if c.length() < CENTER_HOLE:
			continue
		var ang: float = fposmod(rad_to_deg(atan2(c.x, -c.y)) - float(sec.start), 360.0)
		if ang < WEDGE_MARGIN or ang > float(sec.width) - WEDGE_MARGIN:
			continue
		var lat: float = c.dot(perp)
		scored.append({"c": c, "k": c.dot(dir) * 1.6 + absf(lat) * 0.7 + (0.01 if lat > 0 else 0.0)})
	scored.sort_custom(func(a, b) -> bool: return a.k < b.k)
	return scored.map(func(e) -> Vector2: return e.c)


## Première case du joueur : sert à placer son avatar.
static func anchor(pos: String, n: int) -> Vector2:
	var cs: Array = cells(pos, n)
	return cs[0] if not cs.is_empty() else Vector2.ZERO


## Pieds (centres de cases, pixels de référence, centre de la table en 0,0) des `count` premiers serviteurs d'un plateau.
static func slots(pos: String, n: int, count: int) -> Array:
	return cells(pos, n).slice(0, maxi(count, 0))
