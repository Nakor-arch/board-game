## Accès aux illustrations : res://assets/art/<genre>/<id>.webp, ou null (l'interface affiche alors un substitut).
extends RefCounted

const ROOT := "res://assets/art/"


static func texture(kind: String, id: String) -> Texture2D:
	var path: String = "%s%s/%s.webp" % [ROOT, kind, id]
	if ResourceLoader.exists(path):
		return load(path)
	return null
