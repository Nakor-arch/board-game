## Carte de ma main, dans le style Magic : titre et coût en haut, illustration, ligne de type, texte en bas, force/vie en bas à droite.
## Jouable (cadre vert), bloquée (raison en infobulle), cible de défausse (cadre rouge) ; sinon le cadre est celui du peuple.
extends PanelContainer

const Theme_ = preload("res://ui/theme.gd")
const Click = preload("res://ui/click.gd")
const Cards = preload("res://engine/cards.gd")
const CardText = preload("res://game/card_text.gd")
const Art = preload("res://ui/art.gd")
const Peoples = preload("res://engine/peoples.gd")

signal clicked(index: int)

const SIZE := Vector2(100, 142)
const INK := Color("#1d1710")

var index: int = -1
var cost_label: Label
var name_label: Label
var type_label: Label
var text_label: Label
var stats_label: Label
var art: Panel               # fenêtre d'illustration
var art_image: TextureRect
var art_glyph: Label
var art_star: Control        # étoile des sorts (sans illustration)
var gem: Panel


func _init() -> void:
	custom_minimum_size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	# titre : nom et gemme de coût
	var title := PanelContainer.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ts: StyleBoxFlat = Theme_.box(Color("#3a3023"), Color("#6b5d45"), 1, 4)
	ts.content_margin_left = 4
	ts.content_margin_right = 2
	ts.content_margin_top = 1
	ts.content_margin_bottom = 1
	title.add_theme_stylebox_override("panel", ts)
	v.add_child(title)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 2)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(th)
	name_label = Theme_.label("", 11)
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(name_label)
	gem = Panel.new()
	gem.custom_minimum_size = Vector2(20, 20)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem.add_theme_stylebox_override("panel", Theme_.box(Color("#1f3a5f"), Color("#facc15"), 2, 10))
	th.add_child(gem)
	cost_label = Theme_.label("", 12, Theme_.SELECT)
	cost_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem.add_child(cost_label)
	# illustration
	art = Panel.new()
	art.custom_minimum_size = Vector2(0, 50)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	v.add_child(art)
	art_image = TextureRect.new()
	art_image.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(art_image)
	art_glyph = Theme_.label("", 30)
	art_glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	art_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_glyph.modulate = Color(1, 1, 1, 0.55)
	art.add_child(art_glyph)
	art_star = Control.new()
	art_star.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_star.draw.connect(_draw_star)
	art.add_child(art_star)
	# ligne de type
	type_label = Theme_.label("", 9, Theme_.MUTED)
	type_label.clip_text = true
	type_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(type_label)
	# texte
	var box := PanelContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs: StyleBoxFlat = Theme_.box(Color("#d9ccaa"), Color("#6b5d45"), 1, 3)
	bs.content_margin_left = 4
	bs.content_margin_right = 4
	bs.content_margin_top = 2
	bs.content_margin_bottom = 2
	box.add_theme_stylebox_override("panel", bs)
	box.clip_contents = true
	v.add_child(box)
	text_label = Theme_.label("", 10, INK)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.add_theme_constant_override("line_spacing", -2)
	text_label.custom_minimum_size = Vector2(SIZE.x - 20.0, 0)   # sans largeur minimale, le texte se coupe à chaque lettre
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text_label)
	# force / vie, par-dessus le coin du texte
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	stats_label = Theme_.label("", 12, Theme_.TEXT)
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats_label.anchor_left = 1.0
	stats_label.anchor_right = 1.0
	stats_label.anchor_top = 1.0
	stats_label.anchor_bottom = 1.0
	stats_label.offset_left = -34.0
	stats_label.offset_top = -18.0
	stats_label.offset_right = 2.0
	stats_label.offset_bottom = 2.0
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ps: StyleBoxFlat = Theme_.box(Color("#2a2118"), Color("#facc15"), 1, 5)
	ps.content_margin_top = 0
	ps.content_margin_bottom = 0
	stats_label.add_theme_stylebox_override("normal", ps)
	overlay.add_child(stats_label)
	gui_input.connect(func(e: InputEvent) -> void:
		if Click.tap(self, e):
			clicked.emit(index))


func _draw_star() -> void:
	var c: Vector2 = art_star.size / 2.0
	var r: float = minf(art_star.size.x, art_star.size.y) * 0.36
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.22, -r * 0.22), c + Vector2(r, 0), c + Vector2(r * 0.22, r * 0.22),
		c + Vector2(0, r), c + Vector2(-r * 0.22, r * 0.22), c + Vector2(-r, 0), c + Vector2(-r * 0.22, -r * 0.22)])
	art_star.draw_colored_polygon(pts, Color(1, 1, 1, 0.5))


## reason : pourquoi la carte ne peut pas être jouée (null si elle le peut).
func update(card_id: String, i: int, playable: bool, reason: Variant, discardable: bool) -> void:
	index = i
	var c: Dictionary = Cards.CARDS[card_id]
	var pc: Color = Theme_.people_color(c.get("peopleId"))
	cost_label.text = str(c.cost)
	name_label.text = c.name
	var minion: bool = c.type == "minion"
	type_label.text = ("Serviteur · %s" % _people_name(c.get("peopleId"))) if minion else "Sort"
	text_label.text = CardText.describe_card(c)
	stats_label.visible = minion
	if minion:
		stats_label.text = "%d/%d" % [c.attack, c.health]
	var tex: Texture2D = Art.texture("cards", card_id)
	art_image.texture = tex
	art_image.visible = tex != null
	art_glyph.text = c.name.left(1)
	art_glyph.visible = tex == null and minion
	art_star.visible = tex == null and not minion
	art_star.queue_redraw()
	art.add_theme_stylebox_override("panel", Theme_.box(pc.darkened(0.6), pc.darkened(0.2), 1, 3))
	tooltip_text = "" if reason == null else str(reason)
	var border: Color = Theme_.TARGET if discardable else (Theme_.GOOD if playable else pc)
	var s: StyleBoxFlat = Theme_.box(Color("#241d14") if playable or discardable else Color("#1e1913"), border, 4 if (playable or discardable) else 3, 8)
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	add_theme_stylebox_override("panel", s)
	modulate = Color(1, 1, 1, 1.0 if (playable or discardable) else 0.78)


static func _people_name(people_id: Variant) -> String:
	if people_id == null or not Peoples.IDENTITY.has(people_id):
		return "neutre"
	return str(Peoples.IDENTITY[people_id].name)
