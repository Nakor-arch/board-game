## Écran de configuration (port de setup.ts) : nom, nombre d'IA, lancement.
extends CenterContainer

const Theme_ = preload("res://ui/theme.gd")
const Platform = preload("res://ui/platform.gd")
const Peoples = preload("res://engine/peoples.gd")
const PeopleCard = preload("res://ui/people_card.gd")

signal started(cfg: Dictionary)

var name_edit: LineEdit
var ai_option: OptionButton
var start_button: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	apply_safe()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	# bandeau du titre
	var plaque := PanelContainer.new()
	var ps: StyleBoxFlat = Theme_.box(Color("#241d14"), Color("#c9b57a"), 3, 12)
	ps.content_margin_top = 4
	ps.content_margin_bottom = 4
	plaque.add_theme_stylebox_override("panel", ps)
	col.add_child(plaque)
	var title := Theme_.label("HexFight", 44, Color("#f3dfa2"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque.add_child(title)
	# les six peuples, en petites cartes
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for id in Peoples.IDENTITY.keys():
		var c := PeopleCard.new(id, true)
		c.disabled = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.name = "crest-" + id
		row.add_child(c)
	# carte de configuration
	var card := PanelContainer.new()
	var cs: StyleBoxFlat = Theme_.box(Color("#241d14"), Color("#c9b57a"), 3, 12)
	cs.content_margin_left = 14
	cs.content_margin_right = 14
	cs.content_margin_top = 10
	cs.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", cs)
	col.add_child(card)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(Theme_.label("Votre nom", 16))
	name_edit = LineEdit.new()
	name_edit.name = "NameEdit"
	name_edit.text = "Joueur"
	name_edit.max_length = 20
	name_edit.text_submitted.connect(func(_t: String) -> void: submit())
	box.add_child(name_edit)
	box.add_child(Theme_.label("Nombre d'IA adverses", 16))
	ai_option = OptionButton.new()
	ai_option.name = "AiOption"
	for n in [1, 2, 3]:
		ai_option.add_item(str(n), n)
	box.add_child(ai_option)
	var hint := Theme_.label("Chacun pour soi. Chaque étape de votre tour (jeu, combat) dure 15 secondes.", 13, Theme_.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	start_button = Button.new()
	start_button.name = "StartButton"
	start_button.text = "Lancer la partie"
	start_button.custom_minimum_size = Vector2(0, 40)
	start_button.add_theme_color_override("font_color", Color("#f3dfa2"))
	start_button.add_theme_stylebox_override("normal", Theme_.box(Color("#3a2c12"), Color("#c9b57a"), 2, 8))
	start_button.add_theme_stylebox_override("hover", Theme_.box(Color("#4b3a18"), Color("#f3dfa2"), 3, 8))
	start_button.pressed.connect(submit)
	box.add_child(start_button)


func submit() -> void:
	var n: String = name_edit.text.strip_edges()
	started.emit({
		"name": n if n != "" else "Joueur",
		"aiCount": ai_option.get_selected_id(),
		"seed": randi() % 2147483648,
	})


## Marges de zone sûre (encoche, barre de gestes) : le contenu centré reste dans la zone sûre, le fond reste plein écran.
func apply_safe() -> void:
	var m: Dictionary = Platform.margins()
	offset_left = m.left
	offset_top = m.top
	offset_right = -m.right
	offset_bottom = -m.bottom
