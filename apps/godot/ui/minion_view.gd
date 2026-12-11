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
var creature: Panel          # disque de la créature, posé sur le haut de la carte (se matérialise à l'invocation)
var creature_art: TextureRect
var creature_glyph: Label
const DISC := 32.0
const Art = preload("res://ui/art.gd")
const CIRCLE = preload("res://ui/circle_mask.gdshader")


func _init() -> void:
	custom_minimum_size = Vector2(64, 70)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var spacer := Control.new()   # laisse la place au disque de la créature
	spacer.custom_minimum_size = Vector2(0, 16)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(spacer)
	name_label = Theme_.label("", 10)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_label)
	stats_label = Theme_.label("", 15)
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stats_label)
	tag_label = Theme_.label("", 10, Theme_.MUTED)
	tag_label.clip_text = true   # la carte garde sa largeur : l'étiquette ne l'élargit pas
	tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tag_label)
	var overlay := Control.new()   # les enfants d'un conteneur sont redimensionnés : le disque vit dans un calque
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	creature = Panel.new()
	creature.mouse_filter = Control.MOUSE_FILTER_IGNORE
	creature.anchor_left = 0.5
	creature.anchor_right = 0.5
	creature.offset_left = -DISC / 2.0
	creature.offset_right = DISC / 2.0
	creature.offset_top = -14.0
	creature.offset_bottom = DISC - 14.0
	creature.pivot_offset = Vector2(DISC / 2.0, DISC / 2.0)
	overlay.add_child(creature)
	creature_art = TextureRect.new()
	creature_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	creature_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	creature_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	creature_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	creature_art.material = ShaderMaterial.new()
	creature_art.material.shader = CIRCLE
	creature.add_child(creature_art)
	creature_glyph = Theme_.label("", 14)
	creature_glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	creature_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	creature_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	creature_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	creature.add_child(creature_glyph)
	gui_input.connect(func(e: InputEvent) -> void:
		if Click.tap(self, e):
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
	elif m.exhausted:
		tags.append("épuisé")
	elif ready:
		tags.append("prêt")
	tag_label.text = " ".join(tags)   # une seule étiquette courte : la carte est étroite (la bordure verte dit déjà « prêt »)
	var border: Color = Theme_.SELECT if selected else (Theme_.TARGET if target else (Theme_.GOOD if ready else Color("#6b5d45")))
	var s: StyleBoxFlat = Theme_.box(Color("#3b4a5c") if taunt else Theme_.PANEL_LIGHT, border, 4 if (selected or target or ready) else 2, 6)
	s.content_margin_top = 0
	s.content_margin_bottom = 1
	add_theme_stylebox_override("panel", s)
	var tex: Texture2D = Art.texture("creatures", m.cardId)
	creature_art.texture = tex
	creature_art.visible = tex != null
	creature_glyph.text = card.name.left(1)
	creature_glyph.visible = tex == null
	var pc: Color = Theme_.people_color(card.get("peopleId"))
	creature.add_theme_stylebox_override("panel", Theme_.box(pc.darkened(0.55), pc, 3, int(DISC / 2.0)))
	modulate = Color(1, 1, 1, 0.65 if m.exhausted else 1.0)
