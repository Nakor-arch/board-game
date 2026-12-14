## Secteurs de la table ronde (port de tableLayout.ts). Angles en degrés, 0° = haut, sens horaire.
extends RefCounted

## Toile 2048 px, bord extérieur r = 978, dessus r = 900 (voir assets/art/table/).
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


## Taille d'un serviteur posé sur la table (plus petit à 3 et 4 joueurs, où les secteurs sont plus étroits).
static func minion_size(n: int) -> Vector2:
	return Vector2(64, 70) if n <= 2 else Vector2(50, 67)


## Bande, en haut de la zone de la table, laissée à l'avatar du joueur d'en face (la table commence dessous).
const TOP_STRIP := 72.0
## Mise en page de référence : table dont le bord a 238 de rayon (toile de 498 ; voir `TableScene.REF_RIM`).
const REF_CANVAS := 498.3
## Du haut d'un emplacement de serviteur jusqu'à ses pieds (pixels de référence).
const FOOT := 30.0
const MINION_GAP := 4.0
const ROW_GAP := 18.0     # entre deux rangées : la place du disque de créature, qui déborde au-dessus de la carte
const OVERHANG := 14.0    # débord du disque au-dessus de la première rangée

## Où poser le plateau de chaque joueur : angle du secteur (0° = haut, sens horaire), distance du centre
## (fraction du rayon du dessus) et serviteurs par rangée. Réglé pour que 5 serviteurs tiennent dans la table
## sans se chevaucher (simulé et vérifié par les tests, pour une table d'environ 480 de diamètre).
const BOARDS := {
	2: {"mine": [180, 0.42, 4], "top": [0, 0.42, 4]},
	3: {"mine": [180, 0.52, 5], "left": [300, 0.5, 3], "right": [60, 0.5, 3]},
	4: {"mine": [180, 0.58, 5], "top": [0, 0.58, 5], "left": [270, 0.44, 3], "right": [90, 0.44, 3]},
}


static func surface_radius(canvas_diameter: float) -> float:
	return canvas_diameter / 2.0 * float(TABLE.surface) / (float(TABLE.canvas) / 2.0)


## Nombre de serviteurs par rangée pour une position.
static func per_row(pos: String, n: int) -> int:
	return int(BOARDS[clampi(n, 2, 4)][pos][2])


## Rectangle (autour de `center`, le centre du disque) du plateau d'un joueur pour `count` serviteurs.
## `canvas_diameter` : diamètre de la toile du disque (`disc_diameter`).
static func board_rect(pos: String, n: int, center: Vector2, canvas_diameter: float, count: int) -> Rect2:
	var spec: Array = BOARDS[clampi(n, 2, 4)][pos]
	var ms: Vector2 = minion_size(n)
	var cols: int = mini(maxi(count, 0), int(spec[2]))
	var rows: int = ceili(count / float(spec[2])) if count > 0 else 0
	var size := Vector2(cols * ms.x + maxi(cols - 1, 0) * MINION_GAP, (rows * ms.y + maxi(rows - 1, 0) * ROW_GAP + OVERHANG) if rows > 0 else 0.0)
	var a: float = deg_to_rad(float(spec[0]))
	var c: Vector2 = center + Vector2(sin(a), -cos(a)) * float(spec[1]) * surface_radius(canvas_diameter)
	return Rect2(c - size / 2.0, size)


## Pieds de chaque serviteur d'un plateau de `count` serviteurs (centre de chaque emplacement, au niveau des pieds), relatifs
## au centre de la table, dans la mise en page de référence ; mêmes rangées que le plateau (`board_rect`), centrées.
static func slots(pos: String, n: int, count: int) -> Array:
	var out: Array = []
	if count <= 0:
		return out
	var cols: int = per_row(pos, n)
	var ms: Vector2 = minion_size(n)
	var rect: Rect2 = board_rect(pos, n, Vector2.ZERO, REF_CANVAS, count)
	for i in count:
		var row: int = i / cols
		var in_row: int = mini(cols, count - row * cols)
		var row_w: float = in_row * ms.x + (in_row - 1) * MINION_GAP
		var x0: float = rect.position.x + (rect.size.x - row_w) / 2.0
		out.append(Vector2(x0 + (i % cols) * (ms.x + MINION_GAP) + ms.x / 2.0, rect.position.y + OVERHANG + row * (ms.y + ROW_GAP) + FOOT))
	return out
