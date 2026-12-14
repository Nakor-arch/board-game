## Table ronde en bois, en 3D : la scène (`TableScene`) donne le plateau, la lumière, les secteurs de peuple et les figurines ;
## cette vue la place dans la zone et pose par-dessus l'ambiance de chaque secteur (particules 2D).
## Reste derrière sièges, plateaux et main ; ne reçoit aucun clic.
extends Control

const Sectors = preload("res://visual/sectors.gd")
const Theme_ = preload("res://ui/theme.gd")
const Ambient = preload("res://ui/ambient.gd")
const Settings = preload("res://visual/settings.gd")
const TableScene = preload("res://visual/table_scene.gd")

## Marges latérales de la table (sièges de gauche et de droite) : au plus ce nombre de pixels de chaque côté.
const SIDE_MARGIN := 130.0

var scene: TableScene
var clip: Control
var ambient_layer: Control   # ambiances des secteurs, dessinées sur la table inclinée
var sector_nodes: Dictionary = {}   # position -> {people, flash} (flash : 1 à la prise du secteur, retombe à 0)
var density: float = Settings.AMBIENT_DENSITY
var ambient_nodes: Dictionary = {}   # position -> Ambient (créé une fois par peuple de secteur : la phase reste continue)
var area: Rect2 = Rect2()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := ColorRect.new()
	base.color = Color("#17110c")
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	clip = Control.new()   # la table est coupée à sa zone
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	scene = TableScene.new()
	clip.add_child(scene)
	ambient_layer = Control.new()
	ambient_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ambient_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.add_child(ambient_layer)


## `zone` : zone (coordonnées de cet écran) où se trouve la table ; le haut (TOP_STRIP) est laissé à l'avatar d'en face.
func set_layout(zone: Rect2) -> void:
	area = zone
	clip.position = zone.position
	clip.size = zone.size
	scene.position = Vector2.ZERO
	scene.size = zone.size
	var m: float = minf(SIDE_MARGIN, zone.size.x * 0.12)
	scene.set_view(zone.size, Rect2(m, Sectors.TOP_STRIP, zone.size.x - 2.0 * m, zone.size.y - Sectors.TOP_STRIP))
	for amb in ambient_nodes.values():
		amb.projector = _project_canvas
		amb.queue_redraw()


## Point de la toile (fraction 0..1 de son côté, centre 0,5) → pixel de la zone, sur la table inclinée.
func _project_canvas(f: Vector2) -> Vector2:
	var k: float = TableScene.RIM_W / float(Sectors.TABLE.rim_outer) * float(Sectors.TABLE.canvas)
	return scene.project(Vector3((f.x - 0.5) * k, 0.0, (f.y - 0.5) * k))


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or scene == null:
		return
	var m: Vector2 = clip.get_local_mouse_position()
	scene.set_hover(m if Rect2(Vector2.ZERO, clip.size).has_point(m) else null)


## Un secteur change de main : éclat qui retombe sur la nouvelle couleur.
func _flash(pos: String) -> void:
	var tw: Tween = create_tween()
	tw.tween_method(_set_flash.bind(pos), 1.0, 0.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _set_flash(v: float, pos: String) -> void:
	if sector_nodes.has(pos):
		sector_nodes[pos].flash = v
		_push()


## Envoie à la scène les secteurs colorés (couleur du peuple, éclat en cours).
func _push() -> void:
	var out: Array = []
	for sec in Sectors.for_players(_players):
		var e: Dictionary = sector_nodes.get(sec.pos, {})
		if e.is_empty():
			continue
		out.append({"start": sec.start, "width": sec.width, "color": Theme_.people_color(e.people), "flash": e.flash, "people": e.people})
	scene.set_sectors(out)


var _players: int = 2


## assignments : [{pos, people}] — le secteur de chaque joueur (moi : pos "mine").
func update(assignments: Array, player_count: int) -> void:
	_players = player_count
	var secs: Array = Sectors.for_players(player_count)
	var wanted: Dictionary = {}
	for a in assignments:
		wanted[a.pos] = a.people
	for k in sector_nodes.keys():
		if not wanted.has(k) or wanted[k] == null:   # joueur absent ou secteur vacant : plus de couleur
			sector_nodes.erase(k)
			if ambient_nodes.has(k):
				ambient_nodes[k].free()
				ambient_nodes.erase(k)
	for sec in secs:
		if not wanted.has(sec.pos) or wanted[sec.pos] == null:
			continue
		var people: String = wanted[sec.pos]
		var e: Dictionary = sector_nodes.get(sec.pos, {})
		var changed: bool = not e.is_empty() and e.people != people
		if e.is_empty():
			e = {"people": people, "flash": 0.0}
			sector_nodes[sec.pos] = e
		e.people = people
		if changed:
			_flash(sec.pos)
		var amb: Control = ambient_nodes.get(sec.pos)
		if amb != null and (amb.people != people or amb.sector != sec):
			amb.free()
			amb = null
		if amb == null:
			amb = Ambient.new(people, sec, density)
			amb.projector = _project_canvas
			ambient_layer.add_child(amb)
			ambient_nodes[sec.pos] = amb
	_push()
