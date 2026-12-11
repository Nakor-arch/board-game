## Accès aux illustrations : res://assets/art/<genre>/<id>.webp, ou null (l'interface affiche alors un substitut).
extends RefCounted

const ROOT := "res://assets/art/"
const FigureCache = preload("res://visual/figure_cache.gd")


static func texture(kind: String, id: String) -> Texture2D:
	var path: String = "%s%s/%s.webp" % [ROOT, kind, id]
	if ResourceLoader.exists(path):
		return load(path)
	if kind == "creatures":   # pas d'illustration fournie : le personnage 3D rendu, s'il existe
		return FigureCache.get_texture(id)
	return null
