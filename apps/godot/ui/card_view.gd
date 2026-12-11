## Carte de ma main : coût, nom, type, attaque/vie, texte ; jouable (vert), bloquée (raison en infobulle), cible de défausse.
extends PanelContainer

const Theme_ = preload("res://ui/theme.gd")
const Click = preload("res://ui/click.gd")
const Cards = preload("res://engine/cards.gd")
const CardText = preload("res://game/card_text.gd")
const Peoples = preload("res://engine/peoples.gd")

signal clicked(index: int)

var index: int = -1
var cost_label: Label
var name_label: Label
var type_label: Label
var text_label: Label


func _init() -> void:
	custom_minimum_size = Vector2(104, 112)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	cost_label = Theme_.label("", 16, Theme_.SELECT)
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cost_label)
	name_label = Theme_.label("", 13)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_label)
	type_label = Theme_.label("", 12, Theme_.MUTED)
	type_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(type_label)
	text_label = Theme_.label("", 10)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(text_label)
	gui_input.connect(func(e: InputEvent) -> void:
		if Click.tap(self, e):
			clicked.emit(index))


## reason : pourquoi la carte ne peut pas être jouée (null si elle le peut).
func update(card_id: String, i: int, playable: bool, reason: Variant, discardable: bool) -> void:
	index = i
	var c: Dictionary = Cards.CARDS[card_id]
	cost_label.text = "◆ %d" % c.cost
	name_label.text = c.name
	type_label.text = ("Serviteur %d/%d" % [c.attack, c.health]) if c.type == "minion" else "Sort"
	text_label.text = CardText.describe_card(c)
	tooltip_text = "" if reason == null else str(reason)
	var border: Color = Theme_.TARGET if discardable else (Theme_.GOOD if playable else Theme_.people_color(c.get("peopleId")))
	add_theme_stylebox_override("panel", Theme_.box(Theme_.PANEL_LIGHT if playable or discardable else Theme_.PANEL, border, 4 if (playable or discardable) else 2))
	modulate = Color(1, 1, 1, 1.0 if (playable or discardable) else 0.75)
