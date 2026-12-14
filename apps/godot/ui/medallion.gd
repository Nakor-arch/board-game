## Médaillon rond d'un héros : portrait (ou initiale sur la couleur du peuple), vie, armure, mana, cadre d'état.
extends Control

const Theme_ = preload("res://ui/theme.gd")
const Click = preload("res://ui/click.gd")
const Art = preload("res://ui/art.gd")
const Peoples = preload("res://engine/peoples.gd")
const CIRCLE = preload("res://ui/circle_mask.gdshader")

signal clicked(player_id: String)

var player_id: String = ""
var ring_color: Color = Theme_.MUTED
var fill_color: Color = Theme_.PANEL
var alive: bool = true
var portrait: TextureRect
var initial_label: Label
var hp_label: Label
var armor_label: Label
var mana_label: Label
var dead_label: Label


func _init(diameter: float = 84.0) -> void:
	custom_minimum_size = Vector2(diameter, diameter)
	mouse_filter = Control.MOUSE_FILTER_STOP
	portrait = TextureRect.new()
	portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.offset_left = 5
	portrait.offset_top = 5
	portrait.offset_right = -5
	portrait.offset_bottom = -5
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.material = ShaderMaterial.new()
	portrait.material.shader = CIRCLE
	add_child(portrait)
	initial_label = Theme_.label("", int(diameter * 0.4))
	initial_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	initial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initial_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(initial_label)
	hp_label = _hp_pastille()
	armor_label = _badge(Color("#64748b"), Vector2(1.0, 0.0))
	mana_label = _badge(Color("#1d4ed8"), Vector2(1.0, 1.0))
	dead_label = Theme_.label("éliminé", 11, Theme_.ERROR)
	dead_label.set_anchors_preset(Control.PRESET_CENTER)
	dead_label.position = Vector2(diameter / 2.0 - 22.0, diameter / 2.0 - 8.0)
	dead_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dead_label)
	gui_input.connect(func(e: InputEvent) -> void:
		if Click.tap(self, e):
			clicked.emit(player_id))


## Pastille de vie sous l'avatar (`assets/art/badges/defense.webp`), à cheval sur le bas du médaillon ; sans image, l'ancienne pastille d'angle.
func _hp_pastille() -> Label:
	var tex: Texture2D = Art.texture("badges", "defense")
	if tex == null:
		return _badge(Color("#b91c1c"), Vector2(0.0, 1.0))
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.anchor_left = 0.5
	t.anchor_right = 0.5
	t.anchor_top = 1.0
	t.anchor_bottom = 1.0
	t.offset_left = -17.0
	t.offset_right = 17.0
	t.offset_top = -26.0
	t.offset_bottom = 8.0
	add_child(t)
	var l := Theme_.label("", 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.anchor_left = 0.5
	l.anchor_right = 0.5
	l.anchor_top = 1.0
	l.anchor_bottom = 1.0
	l.offset_left = -17.0
	l.offset_right = 17.0
	l.offset_top = -26.0
	l.offset_bottom = 8.0
	add_child(l)
	return l


## Pastille d'angle : `corner` (0 ou 1, 0 ou 1) = coin du médaillon.
func _badge(color: Color, corner: Vector2) -> Label:
	var l := Theme_.label("", 12)
	l.add_theme_stylebox_override("normal", Theme_.box(color, Color("#f1e8d6"), 1, 10))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.anchor_left = corner.x
	l.anchor_right = corner.x
	l.anchor_top = corner.y
	l.anchor_bottom = corner.y
	l.offset_left = -22.0 if corner.x == 1.0 else 0.0
	l.offset_right = 0.0 if corner.x == 1.0 else 22.0
	l.offset_top = -16.0 if corner.y == 1.0 else -4.0
	l.offset_bottom = 4.0 if corner.y == 1.0 else 16.0
	add_child(l)
	return l


func _draw() -> void:
	var c: Vector2 = size / 2.0
	var r: float = minf(size.x, size.y) / 2.0
	draw_circle(c, r, ring_color)
	draw_circle(c, r - 4.0, fill_color)


func update(p: Dictionary, is_current: bool, is_target: bool) -> void:
	player_id = p.id
	alive = p.alive
	var people: Variant = p.get("peopleId")
	var ident: String = Peoples.IDENTITY[people].name if people != null else ""
	tooltip_text = "%s — %s" % [p.name, ident]
	var tex: Texture2D = Art.texture("peoples", people) if people != null else null
	portrait.texture = tex
	portrait.visible = tex != null
	initial_label.text = ident.left(1)
	initial_label.visible = tex == null
	fill_color = Theme_.people_color(people).darkened(0.55) if alive else Color("#201a14")
	ring_color = Theme_.TARGET if is_target else (Theme_.SELECT if is_current else Theme_.people_color(people))
	hp_label.text = str(p.hp)
	armor_label.text = str(p.armor)
	armor_label.visible = p.armor > 0
	mana_label.text = "%d/%d" % [p.mana, p.maxMana]
	dead_label.visible = not alive
	modulate = Color(1, 1, 1, 1.0 if alive else 0.55)
	queue_redraw()
