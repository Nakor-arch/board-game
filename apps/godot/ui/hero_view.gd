## Héros d'un joueur : médaillon + nom.
extends VBoxContainer

const Theme_ = preload("res://ui/theme.gd")
const Medallion = preload("res://ui/medallion.gd")

signal clicked(player_id: String)

var medallion: Medallion
var name_label: Label
var player_id: String:
	get:
		return medallion.player_id


func _init(big: bool = false) -> void:
	add_theme_constant_override("separation", 4)   # la pastille de vie dépasse sous le médaillon
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	medallion = Medallion.new(100.0 if big else 72.0)
	medallion.clicked.connect(func(id: String) -> void: clicked.emit(id))
	add_child(medallion)
	name_label = Theme_.label("", 12)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.custom_minimum_size = Vector2(110 if big else 96, 0)
	add_child(name_label)


func update(p: Dictionary, is_current: bool, is_target: bool) -> void:
	name_label.text = p.name
	medallion.update(p, is_current, is_target)
