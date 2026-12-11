## Écran de configuration (port de setup.ts) : nom, nombre d'IA, lancement.
extends CenterContainer

const Theme_ = preload("res://ui/theme.gd")
const Platform = preload("res://ui/platform.gd")

signal started(cfg: Dictionary)

var name_edit: LineEdit
var ai_option: OptionButton
var start_button: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	apply_safe()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	box.add_child(Theme_.label("HexFight", 40))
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
