## Éclair qui s'abat du ciel sur un point : tracé en ligne brisée (cœur blanc-bleu, halo), branches, onde d'impact.
## `strength` (0..1) règle l'intensité : l'animation (scintillement puis extinction) est pilotée par `FxLayer`.
extends Control

const SEGMENTS := 11

var target: Vector2 = Vector2.ZERO   # point d'impact, dans le repère de ce nœud
var top: Vector2 = Vector2.ZERO      # point de départ, en haut
var strength: float = 0.0:
	set(v):
		strength = v
		queue_redraw()
var impact: float = 0.0:   # 0..1 : progression de l'onde d'impact
	set(v):
		impact = v
		queue_redraw()
var _main: PackedVector2Array = PackedVector2Array()
var _branches: Array = []


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Trace l'éclair du haut vers l'impact ; `seed` fixe le dessin (reproductible).
func strike(from_top: Vector2, to: Vector2, seed_value: int = 1) -> void:
	top = from_top
	target = to
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_main = _path(from_top, to, rng, 1.0)
	_branches = []
	for i in range(2, SEGMENTS - 2):
		if rng.randf() < 0.45:
			var side: float = 1.0 if rng.randf() < 0.5 else -1.0
			var end: Vector2 = _main[i] + Vector2(side * rng.randf_range(35.0, 80.0), rng.randf_range(40.0, 90.0))
			_branches.append(_path(_main[i], end, rng, 0.5))
	queue_redraw()


static func _path(a: Vector2, b: Vector2, rng: RandomNumberGenerator, amp: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var dir: Vector2 = b - a
	var perp: Vector2 = Vector2(-dir.y, dir.x).normalized()
	var n: int = SEGMENTS
	for i in n + 1:
		var f: float = float(i) / n
		var jitter: float = 0.0 if i == 0 or i == n else rng.randf_range(-1.0, 1.0) * 22.0 * amp
		pts.append(a + dir * f + perp * jitter)
	return pts


func _draw() -> void:
	if _main.is_empty():
		return
	var s: float = clampf(strength, 0.0, 1.0)
	if s > 0.0:
		draw_polyline(_main, Color(0.45, 0.6, 1.0, 0.18 * s), 22.0, true)
		draw_polyline(_main, Color(0.6, 0.75, 1.0, 0.4 * s), 11.0, true)
		draw_polyline(_main, Color(0.92, 0.96, 1.0, s), 4.0, true)
		draw_polyline(_main, Color(1, 1, 1, s), 1.6, true)
		for br in _branches:
			draw_polyline(br, Color(0.6, 0.75, 1.0, 0.45 * s), 5.0, true)
			draw_polyline(br, Color(1, 1, 1, 0.9 * s), 1.4, true)
		draw_circle(target, 26.0 * s, Color(0.7, 0.82, 1.0, 0.35 * s))
		draw_circle(target, 11.0 * s, Color(1, 1, 1, 0.8 * s))
	if impact > 0.0 and impact < 1.0:   # onde et étincelles
		var a: float = 1.0 - impact
		draw_arc(target, 14.0 + 60.0 * impact, 0.0, TAU, 40, Color(0.75, 0.85, 1.0, 0.8 * a), 3.0, true)
		for i in 9:
			var ang: float = TAU * i / 9.0 + 0.3
			draw_line(target + Vector2(cos(ang), sin(ang)) * (10.0 + 30.0 * impact), target + Vector2(cos(ang), sin(ang)) * (16.0 + 55.0 * impact), Color(1, 0.95, 0.7, a), 2.0)
