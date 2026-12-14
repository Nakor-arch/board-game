## Écran de draft (port de renderDraft) : trois peuples proposés, un à choisir.
extends CenterContainer

const Theme_ = preload("res://ui/theme.gd")
const Platform = preload("res://ui/platform.gd")
const Peoples = preload("res://engine/peoples.gd")
const PeopleCard = preload("res://ui/people_card.gd")

var session
var _box: VBoxContainer
var _title: Label
var _wait: Label
var _choices: HBoxContainer
var _taken: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	apply_safe()
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	add_child(_box)
	_title = Theme_.label("Choisissez votre peuple", 28)
	_box.add_child(_title)
	_wait = Theme_.label("En attente des autres joueurs…", 16, Theme_.MUTED)
	_box.add_child(_wait)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 14)
	_box.add_child(_choices)
	_taken = Theme_.label("", 14, Theme_.MUTED)
	_box.add_child(_taken)


func bind(s) -> void:
	session = s
	s.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var offers: Array = session.view.draft.offers if session.view.draft != null else []
	_wait.visible = offers.is_empty()
	for c in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()
	for id in offers:
		_choices.add_child(_choice(id))
	var names: PackedStringArray = []
	var taken: Array = session.view.draft.taken if session.view.draft != null else []
	for pid in taken:
		names.append(Peoples.IDENTITY[pid].name)
	_taken.text = ("Déjà pris : " + ", ".join(names)) if names.size() > 0 else ""


func _choice(id: String) -> Button:
	var b := PeopleCard.new(id)
	b.pressed.connect(func(): session.choose_people(id))
	return b


## Marges de zone sûre (encoche, barre de gestes) : le contenu centré reste dans la zone sûre, le fond reste plein écran.
func apply_safe() -> void:
	var m: Dictionary = Platform.margins()
	offset_left = m.left
	offset_top = m.top
	offset_right = -m.right
	offset_bottom = -m.bottom
