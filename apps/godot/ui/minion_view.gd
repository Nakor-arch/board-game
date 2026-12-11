## Serviteur sur le plateau : nom, attaque/vie, Provocation, état prêt / épuisé, surbrillances.
extends PanelContainer

const Theme_ = preload("res://ui/theme.gd")
const Click = preload("res://ui/click.gd")
const Cards = preload("res://engine/cards.gd")

signal clicked(uid: int)

var uid: int = -1
var name_label: Label
var stats_label: Label
var tag_label: Label


func _init() -> void:
	custom_minimum_size = Vector2(64, 78)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	name_label = Theme_.label("", 10)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_label)
	stats_label = Theme_.label("", 20)
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stats_label)
	tag_label = Theme_.label("", 10, Theme_.MUTED)
	tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tag_label)
	gui_input.connect(func(e: InputEvent) -> void:
		if Click.is_press(e):
			clicked.emit(uid))


func update(m: Dictionary, ready: bool, selected: bool, target: bool) -> void:
	uid = m.uid
	var card: Dictionary = Cards.CARDS[m.cardId]
	name_label.text = card.name
	tooltip_text = "%s %d/%d" % [card.name, m.attack + m.bonusAttack, m.health]
	stats_label.text = "%d/%d" % [m.attack + m.bonusAttack, m.health]
	var taunt: bool = m.keywords.has("taunt")
	var tags: PackedStringArray = []
	if taunt:
		tags.append("Prov.")
	if m.exhausted:
		tags.append("épuisé")
	elif ready:
		tags.append("prêt")
	tag_label.text = " ".join(tags)
	var border: Color = Theme_.SELECT if selected else (Theme_.TARGET if target else (Theme_.GOOD if ready else Color("#6b5d45")))
	var s: StyleBoxFlat = Theme_.box(Color("#3b4a5c") if taunt else Theme_.PANEL_LIGHT, border, 4 if (selected or target or ready) else 2, 6)
	add_theme_stylebox_override("panel", s)
	modulate = Color(1, 1, 1, 0.65 if m.exhausted else 1.0)
