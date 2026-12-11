## Place d'un adversaire : héros, dos de cartes de sa main (nombre) et taille du deck.
extends VBoxContainer

const Theme_ = preload("res://ui/theme.gd")
const HeroView = preload("res://ui/hero_view.gd")

signal hero_clicked(player_id: String)

var hero: HeroView
var info: Label


func _init() -> void:
	add_theme_constant_override("separation", 2)
	hero = HeroView.new()
	hero.clicked.connect(func(id: String) -> void: hero_clicked.emit(id))
	hero.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(hero)
	info = Theme_.label("", 12, Theme_.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(info)


func update(p: Dictionary, is_current: bool, is_target: bool) -> void:
	hero.update(p, is_current, is_target)
	info.text = "Main %d · Deck %d" % [p.handSize, p.deckSize]
