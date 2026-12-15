## Place d'un adversaire : héros, dos de cartes de sa main (éventail) et taille du deck.
extends VBoxContainer

const Theme_ = preload("res://ui/theme.gd")
const HeroView = preload("res://ui/hero_view.gd")
const MAX_BACKS := 10

signal hero_clicked(player_id: String)

var hero: HeroView
var fan: BoxContainer
var info: Label
var side_fan: bool = false


## vertical : éventail en colonne (sièges de gauche et de droite).
## `compact` : héros à gauche, éventail et taille du deck à droite (joueur d'en face : peu de hauteur).
func _init(vertical_fan: bool = false, compact: bool = false) -> void:
	side_fan = vertical_fan
	add_theme_constant_override("separation", 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero = HeroView.new()
	hero.clicked.connect(func(id: String) -> void: hero_clicked.emit(id))
	fan = VBoxContainer.new() if side_fan else HBoxContainer.new()
	fan.alignment = BoxContainer.ALIGNMENT_CENTER
	fan.add_theme_constant_override("separation", -8 if side_fan else -9)
	fan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	info = Theme_.label("", 11, Theme_.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if compact:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		row.add_child(hero)
		var side := VBoxContainer.new()
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(side)
		side.add_child(fan)
		side.add_child(info)
	else:
		add_child(hero)
		add_child(fan)
		add_child(info)


func update(p: Dictionary, is_current: bool, is_target: bool, extra: String = "") -> void:
	hero.update(p, is_current, is_target)
	var n: int = mini(p.handSize, MAX_BACKS)
	while fan.get_child_count() > n:
		var c: Node = fan.get_child(fan.get_child_count() - 1)
		fan.remove_child(c)
		c.queue_free()
	while fan.get_child_count() < n:
		var back := Panel.new()
		back.custom_minimum_size = Vector2(30, 18) if side_fan else Vector2(18, 26)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_theme_stylebox_override("panel", Theme_.box(Color("#3b2a5a"), Color("#c9b57a"), 1, 3))
		fan.add_child(back)
	info.text = "Main %d · Deck %d" % [p.handSize, p.deckSize]
	if extra != "":
		info.text += "\n" + extra
