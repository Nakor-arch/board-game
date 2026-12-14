## Ambiance d'un secteur : particules propres au peuple (feuilles, grains, étincelles, sable, pièces, braises).
## Dessinées en code (aucune image) dans un seul contrôle ; les positions viennent de Particles.for_sector.
extends Control

const Particles = preload("res://visual/particles.gd")
const Settings = preload("res://visual/settings.gd")

var people: String = ""
var sector: Dictionary = {}
var particles: Array = []
var diameter: float = 0.0
var clock_ms: float = 0.0
var projector: Callable = Callable()   # (fraction de la toile) -> pixel : place les particules sur la table inclinée


func _init(people_id: String, sec: Dictionary, density: float = Settings.AMBIENT_DENSITY) -> void:
	people = people_id
	sector = sec
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not Settings.reduced_motion():
		particles = Particles.for_sector(people_id, sec, density)


func _ready() -> void:
	set_process(not particles.is_empty())


func _process(delta: float) -> void:
	clock_ms += delta * 1000.0
	queue_redraw()


## Avancement (0 à 1) d'une particule à l'instant courant.
func progress(p: Dictionary) -> float:
	return fposmod(clock_ms + p.offsetMs, float(p.durMs)) / float(p.durMs)


func _draw() -> void:
	var d: float = size.x
	for p in particles:
		var u: float = progress(p)
		var at: Vector2
		if projector.is_valid():
			at = projector.call(Vector2(p.left, p.top) / 100.0) + Vector2(p.dx, p.dy) * u
		else:
			at = Vector2(p.left / 100.0 * d + p.dx * u, p.top / 100.0 * d + p.dy * u)
		var fade: float = sin(PI * u)
		_shape(at, p, u, fade)


func _shape(at: Vector2, p: Dictionary, u: float, fade: float) -> void:
	var s: float = float(p.size)
	match people:
		"sylvains":   # feuille qui tombe en tournant
			var a: float = deg_to_rad(p.rot * u)
			var pts := PackedVector2Array()
			for k in 10:
				var th: float = TAU * k / 10.0
				pts.append(at + Vector2(cos(th) * s * 0.5, sin(th) * s * 0.25).rotated(a))
			draw_colored_polygon(pts, Color(0.35, 0.65, 0.25, 0.8 * fade))
		"fermiers":   # grain porté par le vent
			draw_circle(at, s * 0.45, Color(0.89, 0.72, 0.25, 0.75 * fade))
		"nains":      # étincelle de forge
			draw_circle(at, s * 0.5, Color(1.0, 0.7, 0.2, 0.9 * (1.0 - u)))
		"nomades":    # poussière de sable
			draw_circle(at, s * 0.45, Color(0.9, 0.8, 0.6, 0.55 * fade))
		"marchands":  # scintillement d'une pièce : étoile à quatre branches
			var k: float = s * (0.25 + 0.5 * fade)
			var star := PackedVector2Array([at + Vector2(0, -k), at + Vector2(k * 0.25, -k * 0.25), at + Vector2(k, 0), at + Vector2(k * 0.25, k * 0.25),
				at + Vector2(0, k), at + Vector2(-k * 0.25, k * 0.25), at + Vector2(-k, 0), at + Vector2(-k * 0.25, -k * 0.25)])
			draw_colored_polygon(star, Color(1.0, 0.88, 0.35, 0.9 * fade))
		"orques":     # braise
			draw_circle(at, s * 0.5, Color(1.0, 0.35, 0.12, 0.8 * fade))
