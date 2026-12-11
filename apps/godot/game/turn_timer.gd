## Chrono d'une étape : décompte par secondes entières (arrondi au supérieur), avancé à la main par `tick`.
extends RefCounted

signal ticked(left: int)
signal expired

var seconds: int
var left: int
var running: bool = false
var _elapsed: float = 0.0


func _init(duration: int) -> void:
	seconds = duration
	left = duration


func start() -> void:
	_elapsed = 0.0
	left = seconds
	running = true
	ticked.emit(left)


func stop() -> void:
	running = false


func tick(delta: float) -> void:
	if not running:
		return
	_elapsed += delta
	var now: int = maxi(0, ceili(seconds - _elapsed - 0.000001))
	if now == left:
		return
	left = now
	ticked.emit(left)
	if left <= 0:
		running = false
		expired.emit()
