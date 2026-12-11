## Particularités de l'appareil : écran tactile et zones sûres (encoche, coins arrondis, barre de gestes).
## Sur ordinateur et dans le web : pas de marge, pas de mode tactile (rien ne change).
##
## Zone sûre : l'interface a besoin de 1280 × 720 unités *dans* la zone sûre. `fit` calcule l'échelle qui fait tenir
## ces unités dans la zone sûre de l'écran, la taille de vue qui en découle (décor plein écran) et les marges en unités.
extends RefCounted

const BASE := Vector2(1280, 720)

## Surcharges pour les tests (null = valeur réelle). `forced_safe` est en unités de la vue.
static var forced_touch: Variant = null
static var forced_safe: Variant = null
static var forced_min_target: Variant = null
static var _scale: float = 1.0
static var _margins: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}


static func is_touch() -> bool:
	if forced_touch != null:
		return forced_touch
	return OS.has_feature("mobile") and DisplayServer.is_touchscreen_available()


## Taille minimale d'une cible tactile, en unités de la vue : 7 mm à l'écran (70 unités si la densité est inconnue).
static func min_target() -> float:
	if forced_min_target != null:
		return forced_min_target
	var dpi: float = float(DisplayServer.screen_get_dpi())
	if dpi <= 0.0 or _scale <= 0.0:
		return 70.0
	return clampf(7.0 / 25.4 * dpi / _scale, 40.0, 120.0)


## Marges de la zone sûre, en unités de la vue : {left, top, right, bottom}.
static func margins() -> Dictionary:
	return forced_safe if forced_safe != null else _margins


## `win` et `safe` en pixels de l'appareil. Renvoie {scale, size (taille de vue en unités), margins (unités)}.
static func fit(win: Vector2, safe: Dictionary) -> Dictionary:
	# une zone sûre qui mange la moitié de la fenêtre est incohérente (fenêtre partagée, valeur erronée) : on l'ignore
	if safe.left + safe.right >= win.x * 0.5 or safe.top + safe.bottom >= win.y * 0.5:
		safe = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var usable_w: float = maxf(1.0, win.x - safe.left - safe.right)
	var usable_h: float = maxf(1.0, win.y - safe.top - safe.bottom)
	var s: float = maxf(0.25, minf(usable_w / BASE.x, usable_h / BASE.y))
	return {
		"scale": s,
		"size": win / s,
		"margins": {"left": safe.left / s, "top": safe.top / s, "right": safe.right / s, "bottom": safe.bottom / s},
	}


## Marges de la zone sûre `area` (repère de l'écran) vues depuis une fenêtre {position, taille} : seule la part de la zone
## sûre qui rogne réellement la fenêtre compte (une fenêtre décalée ne compte pas deux fois l'encoche).
static func safe_in_window(area: Rect2, win_pos: Vector2, win_size: Vector2) -> Dictionary:
	return {
		"left": maxf(0.0, area.position.x - win_pos.x),
		"top": maxf(0.0, area.position.y - win_pos.y),
		"right": maxf(0.0, (win_pos.x + win_size.x) - area.end.x),
		"bottom": maxf(0.0, (win_pos.y + win_size.y) - area.end.y),
	}


## Zone sûre de l'appareil en pixels, relative à la fenêtre (zéros hors mobile).
static func safe_px() -> Dictionary:
	var zero := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if not OS.has_feature("mobile"):
		return zero
	var area: Rect2 = Rect2(DisplayServer.get_display_safe_area())
	if area.size == Vector2.ZERO:
		return zero
	return safe_in_window(area, Vector2(DisplayServer.window_get_position()), Vector2(DisplayServer.window_get_size()))


## À appeler quand la fenêtre change : met à jour les marges et renvoie la taille de vue voulue (ZERO = ne rien changer).
static func update(win_px: Vector2) -> Vector2i:
	if not OS.has_feature("mobile") or win_px.x <= 0.0 or win_px.y <= 0.0:
		return Vector2i.ZERO
	var f: Dictionary = fit(win_px, safe_px())
	_margins = f.margins
	_scale = f.scale
	return Vector2i(roundi(f.size.x), roundi(f.size.y))
