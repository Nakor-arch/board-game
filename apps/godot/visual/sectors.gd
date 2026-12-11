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


## Diamètre affiché du disque (bord compris) dans une zone : même formule que `.hf-disc`.
static func disc_diameter(area: Vector2) -> float:
	var t: float = minf(area.x - 16.0, 1.12 * area.y)
	return t * 1.0469
