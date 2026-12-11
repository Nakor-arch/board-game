## Héros d'un joueur : nom, peuple, vie, armure, mana, état (tour en cours, cible, éliminé).
extends PanelContainer

const Theme_ = preload("res://ui/theme.gd")
const Click = preload("res://ui/click.gd")
const Peoples = preload("res://engine/peoples.gd")

signal clicked(player_id: String)

var player_id: String = ""
var name_label: Label
var stats_label: Label
var dead_label: Label


func _init(big: bool = false) -> void:
	custom_minimum_size = Vector2(120, 96) if big else Vector2(112, 78)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	name_label = Theme_.label("", 13)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_label)
	stats_label = Theme_.label("", 13)
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stats_label)
	dead_label = Theme_.label("éliminé", 13, Theme_.ERROR)
	dead_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(dead_label)
	gui_input.connect(func(e: InputEvent) -> void:
		if Click.is_press(e):
			clicked.emit(player_id))


func update(p: Dictionary, is_current: bool, is_target: bool) -> void:
	player_id = p.id
	name_label.text = p.name
	var people: Variant = p.get("peopleId")
	var ident: String = Peoples.IDENTITY[people].name if people != null else ""
	tooltip_text = "%s — %s" % [p.name, ident]
	stats_label.text = "PV %d  Arm. %d\nMana %d/%d" % [p.hp, p.armor, p.mana, p.maxMana]
	dead_label.visible = not p.alive
	var border: Color = Theme_.TARGET if is_target else (Theme_.SELECT if is_current else Theme_.people_color(people))
	add_theme_stylebox_override("panel", Theme_.box(Theme_.PANEL if p.alive else Color("#201a14"), border, 4 if (is_target or is_current) else 2))
	modulate = Color(1, 1, 1, 1.0 if p.alive else 0.55)
