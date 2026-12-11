## Aide au toucher : un doigt est plus gros qu'une souris. Calcul pur (sans nœud) du contrôle visé quand l'appui tombe
## à côté de tout : chaque cible est élargie (sans changer son dessin) jusqu'à `min_size` dans chaque dimension ;
## parmi celles qui contiennent le point, la plus proche de sa vraie surface l'emporte (ex æquo : la plus petite).
extends RefCounted


## Renvoie l'indice de la cible visée dans `rects`, ou -1.
static func pick(point: Vector2, rects: Array, min_size: float) -> int:
	var best: int = -1
	var best_dist: float = INF
	var best_area: float = INF
	for i in rects.size():
		var r: Rect2 = rects[i]
		var grown: Rect2 = r.grow_individual(maxf(0.0, (min_size - r.size.x) / 2.0), maxf(0.0, (min_size - r.size.y) / 2.0), maxf(0.0, (min_size - r.size.x) / 2.0), maxf(0.0, (min_size - r.size.y) / 2.0))
		if not grown.has_point(point):
			continue
		var d: float = _distance(point, r)
		var area: float = r.size.x * r.size.y
		if d < best_dist - 1e-6 or (absf(d - best_dist) <= 1e-6 and area < best_area):
			best = i
			best_dist = d
			best_area = area
	return best


static func _distance(p: Vector2, r: Rect2) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy: float = maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dy).length()
