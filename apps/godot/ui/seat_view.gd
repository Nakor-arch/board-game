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
func _init(vertical_fan: bool = false) -> void:
	side_fan = vertical_fan
	add_theme_constant_override("separation", 1)
	hero = HeroView.new()
	hero.clicked.connect(func(id: String) -> void: hero_clicked.emit(id))
	add_child(hero)
	fan = VBoxContainer.new() if side_fan else HBoxContainer.new()
	fan.alignment = BoxContainer.ALIGNMENT_CENTER
	fan.add_theme_constant_override("separation", -8 if side_fan else -9)
	fan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(fan)
	info = Theme_.label("", 11, Theme_.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(info)


func update(p: Dictionary, is_current: bool, is_target: bool) -> void:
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
