## Rend chaque personnage 3D en une image 256 × 256 à fond transparent, une fois, puis la range dans FigureCache.
## Un seul SubViewport à la fois : aucun coût par serviteur en jeu. Sans affichage (--headless), ne fait rien.
extends Node

const Cards = preload("res://engine/cards.gd")
const Figure = preload("res://visual/figure.gd")
const Cache = preload("res://visual/figure_cache.gd")
const Recipes = preload("res://visual/figure_recipes.gd")
const SIZE := 256

signal finished

var baked: int = 0
var _queue: Array = []
var _running: bool = false


static func available() -> bool:
	return DisplayServer.get_name() != "headless"


static func all_minions() -> Array:
	var out: Array = []
	for id in Cards.CARDS:
		if Cards.CARDS[id].type == "minion":
			out.append(id)
	return out


## Lance (ou complète) le rendu des cartes données ; déjà rendues : ignorées.
func bake(ids: Array) -> void:
	if not available():
		finished.emit()
		return
	for id in ids:
		if not Cache.has(id) and not _queue.has(id):
			_queue.append(id)
	if not _running:
		_run()


func _run() -> void:
	_running = true
	while not _queue.is_empty():
		var id: String = _queue.pop_front()
		var tex: Texture2D = await _render(id)
		if tex != null:
			Cache.put(id, tex)
			baked += 1
	_running = false
	finished.emit()


func _render(card_id: String) -> Texture2D:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#9a97a8")
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 32, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var fig: Node3D = Figure.build(card_id)
	fig.rotation_degrees.y = -22.0   # trois quarts
	vp.add_child(fig)
	# cadrage en buste (tête et épaules) : à la taille du disque, une silhouette en pied serait illisible
	var k: float = float(Recipes.for_card(card_id).get("scale", 1.0))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.45 * (0.6 + 0.4 * k)
	cam.position = Vector3(0.0, 1.0 * k, 4.0)
	vp.add_child(cam)
	cam.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)
