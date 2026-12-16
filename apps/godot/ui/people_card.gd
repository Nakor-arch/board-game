## Carte de peuple (draft, accueil), dans le style Magic : nom et emblème en haut, illustration, ligne de pouvoir, texte, cartes du peuple.
## C'est un bouton : `pressed` choisit le peuple.
extends Button

const Theme_ = preload("res://ui/theme.gd")
const Peoples = preload("res://engine/peoples.gd")
const HeroPowers = preload("res://engine/hero_powers.gd")
const Decks = preload("res://engine/decks.gd")
const Cards = preload("res://engine/cards.gd")
const Art = preload("res://ui/art.gd")

const SIZE := Vector2(236, 330)
const INK := Color("#1d1710")

var people_id: String = ""


func _init(id: String = "sylvains", compact: bool = false, size: Vector2 = Vector2.ZERO) -> void:
	people_id = id
	var ident: Dictionary = Peoples.IDENTITY[id]
	var power: Dictionary = HeroPowers.HERO_POWERS[id]
	var pc: Color = Theme_.people_color(id)
	name = "choose-" + id
	custom_minimum_size = size if size != Vector2.ZERO else (Vector2(110, 150) if compact else SIZE)
	focus_mode = Control.FOCUS_NONE
	var frame: StyleBoxFlat = Theme_.box(Color("#241d14"), pc, 4, 12)
	var frame_hover: StyleBoxFlat = Theme_.box(Color("#2c2318"), pc.lightened(0.25), 5, 12)
	for st in ["normal", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, frame)
	add_theme_stylebox_override("hover", frame_hover)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 7
	v.offset_top = 7
	v.offset_right = -7
	v.offset_bottom = -7
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	# titre
	var title := PanelContainer.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ts: StyleBoxFlat = Theme_.box(Color("#3a3023"), Color("#6b5d45"), 1, 5)
	ts.content_margin_top = 2
	ts.content_margin_bottom = 2
	title.add_theme_stylebox_override("panel", ts)
	v.add_child(title)
	var tl := Theme_.label(ident.name, 12 if compact else 18)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(tl)
	# illustration : l'emblème du peuple (initiale sur fond de sa couleur), en attendant une illustration
	var art := Panel.new()
	art.custom_minimum_size = Vector2(0, 52 if compact else (80 if custom_minimum_size.x < 220.0 else 104))
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	art.add_theme_stylebox_override("panel", Theme_.box(pc.darkened(0.55), pc.darkened(0.15), 2, 4))
	v.add_child(art)
	var tex: Texture2D = Art.texture("peoples", id)
	if tex != null:
		var img := TextureRect.new()
		img.texture = tex
		img.set_anchors_preset(Control.PRESET_FULL_RECT)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.add_child(img)
	else:
		var g := Theme_.label(ident.name.left(1), 36 if compact else 72, Color(1, 1, 1, 0.6))
		g.set_anchors_preset(Control.PRESET_FULL_RECT)
		g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.add_child(g)
	if compact:
		return
	# ligne de type
	var type_l := Theme_.label("Peuple · Pouvoir : %s" % power.name, 10, Theme_.MUTED)
	type_l.clip_text = true
	type_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(type_l)
	# texte
	var box := PanelContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.clip_contents = true
	var bs: StyleBoxFlat = Theme_.box(Color("#d9ccaa"), Color("#6b5d45"), 1, 4)
	bs.content_margin_left = 6
	bs.content_margin_right = 6
	bs.content_margin_top = 4
	bs.content_margin_bottom = 4
	box.add_theme_stylebox_override("panel", bs)
	v.add_child(box)
	var own: PackedStringArray = []
	for c in Decks.PEOPLE_DECKS[id]:
		if Cards.CARDS[c].peopleId == id and not own.has(Cards.CARDS[c].name):
			own.append(Cards.CARDS[c].name)
	var txt := Theme_.label("%s\n\n%s\n\nCartes : %s" % [ident.theme, power.description, ", ".join(own)], 10 if custom_minimum_size.x < 220.0 else 11, INK)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size = Vector2(custom_minimum_size.x - 40.0, 0)
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(txt)
