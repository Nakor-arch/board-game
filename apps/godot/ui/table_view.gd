## Table ronde en bois : salle, ombre, dessus, secteurs de peuple, bord (port de .hf-disc du web).
## Reste derrière sièges, plateaux et main ; ne reçoit aucun clic.
extends Control

const Art = preload("res://ui/art.gd")
const Sectors = preload("res://visual/sectors.gd")
const Theme_ = preload("res://ui/theme.gd")
const Ambient = preload("res://ui/ambient.gd")
const Settings = preload("res://visual/settings.gd")
const SECTOR_SHADER = preload("res://ui/sector_shader.gdshader")

var room: Control
var clip: Control
var room_texture: Texture2D = Art.texture("table", "room")
var disc: Control
var shadow: TextureRect
var surface: TextureRect
var rim: TextureRect
var sector_nodes: Dictionary = {}   # position -> ColorRect
var diameter: float = 0.0
var density: float = Settings.AMBIENT_DENSITY
var ambient_nodes: Dictionary = {}   # position -> Ambient (créé une fois par peuple de secteur : la phase reste continue)
var area: Rect2 = Rect2()
var disc_center: Vector2 = Vector2.ZERO   # centre de la table, repère de la zone


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := ColorRect.new()
	base.color = Color("#17110c")
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	room = Control.new()   # parquet : la texture est répétée tous les 1024 px (comme le web)
	room.set_anchors_preset(Control.PRESET_FULL_RECT)
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.draw.connect(_draw_room)
	add_child(room)
	clip = Control.new()   # la table est coupée à sa zone (le web : overflow hidden)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	disc = Control.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(disc)
	shadow = _tex("shadow")
	surface = _tex("surface")
	rim = _tex("rim")
	disc.add_child(shadow)   # l'ombre déborde du disque : 1,45 × son diamètre, opacité 0,85
	shadow.modulate.a = 0.85
	surface.set_anchors_preset(Control.PRESET_FULL_RECT)
	disc.add_child(surface)
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	disc.add_child(rim)


func _draw_room() -> void:
	if room_texture == null:
		return
	var x: float = 0.0
	while x < room.size.x:
		var y: float = 0.0
		while y < room.size.y:
			room.draw_texture_rect(room_texture, Rect2(x, y, 1024.0, 1024.0), false)
			y += 1024.0
		x += 1024.0


func _tex(id: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.texture("table", id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## `zone` : zone (coordonnées de cet écran) dont la table occupe le bas, entière ; le haut (TOP_STRIP) est laissé à l'avatar d'en face.
func set_layout(zone: Rect2) -> void:
	area = zone
	diameter = Sectors.disc_diameter(Vector2(zone.size.x, zone.size.y - Sectors.TOP_STRIP))
	clip.position = zone.position
	clip.size = zone.size
	disc.size = Vector2(diameter, diameter)
	var visible_d: float = diameter / 1.0469
	disc_center = Vector2(zone.size.x / 2.0, zone.size.y - visible_d / 2.0)   # dans le repère de la zone
	disc.position = disc_center - disc.size / 2.0
	shadow.size = disc.size * 1.45
	shadow.position = (disc.size - shadow.size) / 2.0
	room.queue_redraw()


## Un secteur change de main : éclat qui retombe sur la nouvelle couleur.
func _flash(n: Control) -> void:
	n.modulate = Color(2.6, 2.6, 2.6)
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "modulate", Color.WHITE, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## assignments : [{pos, people}] — le secteur de chaque joueur (moi : pos "mine").
func update(assignments: Array, player_count: int) -> void:
	var secs: Array = Sectors.for_players(player_count)
	var wanted: Dictionary = {}
	for a in assignments:
		wanted[a.pos] = a.people
	for k in sector_nodes.keys():
		if not wanted.has(k) or wanted[k] == null:   # joueur absent ou secteur vacant : plus de couleur
			sector_nodes[k].free()
			sector_nodes.erase(k)
			if ambient_nodes.has(k):
				ambient_nodes[k].free()
				ambient_nodes.erase(k)
	for sec in secs:
		if not wanted.has(sec.pos) or wanted[sec.pos] == null:
			continue
		var people: String = wanted[sec.pos]
		var n: ColorRect = sector_nodes.get(sec.pos)
		if n == null:
			n = ColorRect.new()
			n.set_anchors_preset(Control.PRESET_FULL_RECT)
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
			n.material = ShaderMaterial.new()
			n.material.shader = SECTOR_SHADER
			disc.add_child(n)
			disc.move_child(n, disc.get_child_count() - 2)  # sous le bord
			sector_nodes[sec.pos] = n
		var changed: bool = n.has_meta("people") and n.get_meta("people") != people
		n.set_meta("people", people)
		var m: ShaderMaterial = n.material
		m.set_shader_parameter("angle_start", float(sec.start))
		m.set_shader_parameter("angle_width", float(sec.width))
		m.set_shader_parameter("radius", float(Sectors.TABLE.surface) / float(Sectors.TABLE.canvas))
		var tex: Texture2D = Art.texture("tables", people)
		m.set_shader_parameter("use_tex", tex != null)
		if tex != null:
			m.set_shader_parameter("zone_tex", tex)
		m.set_shader_parameter("tint", Theme_.people_color(people))
		if changed:
			_flash(n)
		var amb: Control = ambient_nodes.get(sec.pos)
		if amb != null and (amb.people != people or amb.sector != sec):
			amb.free()
			amb = null
		if amb == null:
			amb = Ambient.new(people, sec, density)
			disc.add_child(amb)
			disc.move_child(amb, disc.get_child_count() - 2)  # sous le bord
			ambient_nodes[sec.pos] = amb
