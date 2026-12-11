## Images des personnages rendus (une par serviteur), remplies par FigureBaker ; consultées par Art.texture.
extends RefCounted

static var _textures: Dictionary = {}


static func get_texture(card_id: String) -> Texture2D:
	return _textures.get(card_id)


static func put(card_id: String, tex: Texture2D) -> void:
	_textures[card_id] = tex


static func has(card_id: String) -> bool:
	return _textures.has(card_id)


static func clear() -> void:
	_textures.clear()
