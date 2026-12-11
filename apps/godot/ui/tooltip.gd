## Infobulle du pouvoir de héros : apparaît après 1 s de survol de la souris, ou après un appui long (tactile).
## Le temps avance par `tick(delta)` (appelé par l'écran de partie).
extends PanelContainer

const Theme_ = preload("res://ui/theme.gd")

const HOVER_DELAY := 1.0
const LONG_PRESS := 0.5
const GRACE := 0.3

var title_label: Label
var desc_label: Label
var once_label: Label
var why_label: Label
var shown: bool = false
var _hover: bool = false
var _pressing: bool = false
var _t: float = 0.0
var _long_press_used: bool = false
var _grace: float = -1.0   # après le relâchement, le clic qui suit dispose de ce délai pour consommer l'appui long


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	add_theme_stylebox_override("panel", Theme_.box(Color("#14110c"), Theme_.SELECT, 2, 6))
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(240, 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	title_label = Theme_.label("", 14)
	desc_label = Theme_.label("", 13)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	once_label = Theme_.label("Une fois par tour.", 12, Theme_.MUTED)
	why_label = Theme_.label("", 12, Theme_.ERROR)
	why_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l in [title_label, desc_label, once_label, why_label]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)


func set_content(power_name: String, cost: int, description: String, reason: String) -> void:
	title_label.text = "%s — %d mana" % [power_name, cost]
	desc_label.text = description
	why_label.text = reason
	why_label.visible = reason != ""


func hover_enter() -> void:
	hide_now()
	_hover = true
	_t = 0.0


func hover_exit() -> void:
	_hover = false
	_pressing = false
	hide_now()


## `touch` : appui tactile (émulé en clic par Godot) ; seul un appui tactile devient un appui long.
func press_begin(touch: bool = true) -> void:
	_long_press_used = false
	if not touch:
		return
	_pressing = true
	_t = 0.0


func press_end() -> void:
	_pressing = false
	if _long_press_used:
		_grace = GRACE
	if shown:
		hide_now()


## Vrai (une seule fois) si le dernier appui était un appui long : le clic qui suit ne doit pas utiliser le pouvoir.
func consume_long_press() -> bool:
	var r: bool = _long_press_used
	_long_press_used = false
	return r


func hide_now() -> void:
	shown = false
	visible = false
	_t = 0.0


func tick(delta: float) -> void:
	if _grace >= 0.0:
		_grace -= delta
		if _grace < 0.0:
			_long_press_used = false   # relâché ailleurs que sur le bouton : pas de clic à ignorer
	if shown or not (_hover or _pressing):
		return
	_t += delta
	var limit: float = LONG_PRESS if _pressing else HOVER_DELAY
	if _t >= limit:
		shown = true
		visible = true
		if _pressing:
			_long_press_used = true
