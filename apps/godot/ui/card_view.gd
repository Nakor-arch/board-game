## Carte de ma main, dans le style Magic : titre et coût en haut, illustration, ligne de type, texte en bas, force/vie en bas à droite.
## Jouable (cadre vert), bloquée (raison en infobulle), cible de défausse (cadre rouge) ; sinon le cadre est celui du peuple.
extends PanelContainer

const Theme_ = preload("res://ui/theme.gd")
const Click = preload("res://ui/click.gd")
const Cards = preload("res://engine/cards.gd")
const CardText = preload("res://game/card_text.gd")
const Art = preload("res://ui/art.gd")
const Peoples = preload("res://engine/peoples.gd")
const Frames = preload("res://ui/card_frames.gd")

signal clicked(index: int)

const SIZE := Vector2(118, 158)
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
var plain: Control           # habillage de secours (sans gabarit de cadre pour cette famille)
var framed: Control          # habillage avec le gabarit illustré de la famille (`assets/art/frames/<famille>.webp`)
var f_frame: TextureRect
var f_art: TextureRect
var f_name: Label
var f_cost: Label
var f_type: Label
var f_text: Label
var f_attack: Label
var f_health: Label
var f_outline: Panel
var f_pm: TextureRect   # pastilles de la famille : mana (haut droite), force (bas gauche), vie (bas droite)
var f_pa: TextureRect
var f_ph: TextureRect
var f_badge: TextureRect   # Provocation / Charge, posé sur le coin de l'illustration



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
	plain = Control.new()
	plain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plain)
	for k in [v, overlay]:
		remove_child(k)
		plain.add_child(k)
	_build_framed()
	gui_input.connect(func(e: InputEvent) -> void:
		if Click.tap(self, e):
			clicked.emit(index))


func _pastille() -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.visible = false
	framed.add_child(t)
	return t


func _on_pastille(l: Label) -> void:   # chiffre blanc cerclé de sombre, posé sur la pastille
	l.add_theme_color_override("font_color", Color("#ffffff"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_font_size_override("font_size", 13)


func _place(c: Control, r: Rect2) -> void:
	c.anchor_left = r.position.x
	c.anchor_top = r.position.y
	c.anchor_right = r.position.x + r.size.x
	c.anchor_bottom = r.position.y + r.size.y
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


func _fl(size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Theme_.label("", size, color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_framed() -> void:
	framed = Control.new()
	framed.set_anchors_preset(Control.PRESET_FULL_RECT)
	framed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	framed.visible = false
	add_child(framed)
	f_art = TextureRect.new()   # sous le cadre : la fenêtre du gabarit est pleine, l'illustration est posée dessus (voir `_place`)
	f_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	f_art.clip_contents = true
	f_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f_frame = TextureRect.new()
	f_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	f_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f_frame.stretch_mode = TextureRect.STRETCH_SCALE
	f_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	framed.add_child(f_frame)
	framed.add_child(f_art)
	f_pm = _pastille()
	f_pa = _pastille()
	f_ph = _pastille()
	f_name = _fl(10, Color("#1d1710"))
	f_name.add_theme_constant_override("outline_size", 0)
	framed.add_child(f_name)
	f_cost = _fl(13, Color("#1d1710"), HORIZONTAL_ALIGNMENT_CENTER)
	framed.add_child(f_cost)
	f_type = _fl(8, Color("#1d1710"))
	framed.add_child(f_type)
	f_text = _fl(9, INK)
	f_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	f_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	f_text.add_theme_constant_override("line_spacing", -2)
	f_text.clip_text = true
	framed.add_child(f_text)
	f_attack = _fl(12, Color("#1d1710"), HORIZONTAL_ALIGNMENT_CENTER)
	framed.add_child(f_attack)
	f_health = _fl(12, Color("#1d1710"), HORIZONTAL_ALIGNMENT_CENTER)
	framed.add_child(f_health)
	f_badge = TextureRect.new()
	f_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	f_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f_badge.visible = false
	framed.add_child(f_badge)
	f_outline = Panel.new()   # liseré d'état (jouable, cible de défausse) par-dessus le gabarit
	f_outline.set_anchors_preset(Control.PRESET_FULL_RECT)
	f_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	framed.add_child(f_outline)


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
	var shade: float = 1.0 if (playable or discardable) else 0.72   # assombrie, jamais transparente : les cartes de l'éventail se chevauchent
	modulate = Color(shade, shade, shade, 1.0)
	_update_framed(c, tex, playable, discardable)


## Le gabarit illustré de la famille (voir `card_frames.gd`) remplace l'habillage de secours quand il existe.
func _update_framed(c: Dictionary, art_tex: Texture2D, playable: bool, discardable: bool) -> void:
	var minion: bool = c.type == "minion"
	var fr: Dictionary = Frames.for_card(c.get("peopleId"), not minion)
	framed.visible = not fr.is_empty()
	plain.visible = fr.is_empty()
	if fr.is_empty():
		return
	var lay: Dictionary = fr.layout
	f_frame.texture = fr.texture
	_place(f_art, lay.art)
	_place(f_name, lay.title)
	_place(f_cost, lay.gem)
	_place(f_type, lay.type)
	_place(f_text, lay.text)
	f_name.add_theme_color_override("font_color", lay.ink)
	f_type.add_theme_color_override("font_color", lay.ink)
	var fam: String = c.get("peopleId") if c.get("peopleId") != null else "neutre"
	var tm: Texture2D = Art.texture("badges", "mana_" + fam)
	var ta: Texture2D = Art.texture("badges", "force_" + fam)
	var tv: Texture2D = Art.texture("badges", "vie_" + fam)
	var pastilles: bool = tm != null and ta != null and tv != null
	f_pm.visible = pastilles
	f_pa.visible = pastilles and minion
	f_ph.visible = pastilles and minion
	f_cost.add_theme_color_override("font_color", Color("#1d1710") if lay.stat_ink == Frames.DARK else Color("#f3dfa2"))
	var mr := Rect2(0.76, 0.03, 0.2, 0.15)    # ronds de 24 px environ sur la carte de la main
	var ar := Rect2(0.03, 0.815, 0.22, 0.165)
	var hr := Rect2(0.69, 0.80, 0.29, 0.19)   # plus large : couvre l'emplacement dessiné dans le gabarit
	if pastilles:
		f_pm.texture = tm
		f_pa.texture = ta
		f_ph.texture = tv
		_place(f_pm, mr)
		_place(f_pa, ar)
		_place(f_ph, hr)
		_place(f_cost, mr)
		for l in [f_cost, f_attack, f_health]:
			_on_pastille(l)
	f_attack.add_theme_color_override("font_color", lay.stat_ink)
	f_health.add_theme_color_override("font_color", lay.stat_ink)
	if pastilles:
		for l in [f_cost, f_attack, f_health]:
			_on_pastille(l)
	var kws: Array = Cards.CARDS[c.id].get("keywords", []) if minion else []
	var btex: Texture2D = Art.texture("badges", "provocation" if "taunt" in kws else ("charge" if "charge" in kws else ""))
	f_badge.visible = btex != null
	f_badge.texture = btex
	_place(f_badge, Rect2(lay.art.position.x - 0.03, lay.art.position.y + lay.art.size.y - 0.2, 0.27, 0.21))
	f_art.texture = art_tex
	f_art.visible = art_tex != null
	f_name.text = c.name
	f_cost.text = str(c.cost)
	f_type.text = type_label.text
	f_text.text = text_label.text
	var slots: Array = lay.stats if minion else []
	if pastilles:
		slots = [ar, hr]   # force à gauche, vie à droite : toujours deux pastilles
	f_attack.visible = minion and slots.size() >= 1
	f_health.visible = minion and slots.size() == 2
	if f_attack.visible:
		_place(f_attack, slots[0])
		f_attack.text = ("%d/%d" % [c.attack, c.health]) if slots.size() == 1 else str(c.attack)
	if f_health.visible:
		_place(f_health, slots[1])
		f_health.text = str(c.health)
	var line: Color = Theme_.TARGET if discardable else (Theme_.GOOD if playable else Color(0, 0, 0, 0))
	var os := StyleBoxFlat.new()
	os.bg_color = Color(0, 0, 0, 0)
	os.border_color = line
	os.set_border_width_all(4 if line.a > 0.0 else 0)
	os.set_corner_radius_all(8)
	f_outline.add_theme_stylebox_override("panel", os)
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())   # le gabarit fait le cadre


static func _people_name(people_id: Variant) -> String:
	if people_id == null or not Peoples.IDENTITY.has(people_id):
		return "neutre"
	return str(Peoples.IDENTITY[people_id].name)
