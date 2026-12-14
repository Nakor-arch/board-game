## Table ronde en bois, en 3D : la scène (`TableScene`) donne le plateau, la lumière, les secteurs de peuple et les figurines ;
## cette vue la place dans la zone et pose par-dessus l'ambiance de chaque secteur (particules 2D).
## Reste derrière sièges, plateaux et main ; ne reçoit aucun clic.
extends Control

const Sectors = preload("res://visual/sectors.gd")
const Theme_ = preload("res://ui/theme.gd")
const Ambient = preload("res://ui/ambient.gd")
const Settings = preload("res://visual/settings.gd")
const TableScene = preload("res://visual/table_scene.gd")

## Épaisseur visible du plateau sous le bord avant (pixels) : réservée au bas de la zone.
const SIDE := 10.0

var scene: TableScene
var clip: Control
var disc: Control            # calque des ambiances, aux dimensions de la toile
var sector_nodes: Dictionary = {}   # position -> {people, flash} (flash : 1 à la prise du secteur, retombe à 0)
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
	clip = Control.new()   # la table est coupée à sa zone
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	scene = TableScene.new()
	clip.add_child(scene)
	disc = Control.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(disc)


## `zone` : zone (coordonnées de cet écran) dont la table occupe le bas, entière ; le haut (TOP_STRIP) est laissé à l'avatar d'en face.
func set_layout(zone: Rect2) -> void:
	area = zone
	diameter = Sectors.disc_diameter(Vector2(zone.size.x, zone.size.y - Sectors.TOP_STRIP - SIDE))
	clip.position = zone.position
	clip.size = zone.size
	scene.position = Vector2.ZERO
	scene.size = zone.size
	disc.size = Vector2(diameter, diameter)
	var visible_d: float = diameter / 1.0469
	disc_center = Vector2(zone.size.x / 2.0, zone.size.y - SIDE - visible_d / 2.0)   # dans le repère de la zone
	disc.position = disc_center - disc.size / 2.0
	scene.set_view(zone.size, disc_center, visible_d)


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
		out.append({"start": sec.start, "width": sec.width, "color": Theme_.people_color(e.people), "flash": e.flash})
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
			disc.add_child(amb)
			ambient_nodes[sec.pos] = amb
	_push()
