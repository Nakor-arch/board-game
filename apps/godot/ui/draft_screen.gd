## Écran de draft (port de renderDraft) : tous les peuples (les six decks) sont proposés, un à choisir ; ceux déjà pris sont grisés.
extends CenterContainer

const Theme_ = preload("res://ui/theme.gd")
const Platform = preload("res://ui/platform.gd")
const Peoples = preload("res://engine/peoples.gd")
const PeopleCard = preload("res://ui/people_card.gd")

const CARD_SIZE := Vector2(190, 330)   # six cartes côte à côte (6 × 190 + 5 × 10 = 1190)

var session
var _box: VBoxContainer
var _title: Label
var _wait: Label
var _choices: GridContainer
var _taken: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	apply_safe()
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	add_child(_box)
	_title = Theme_.label("Choisissez votre peuple", 28)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_title)
	_wait = Theme_.label("En attente des autres joueurs…", 16, Theme_.MUTED)
	_box.add_child(_wait)
	_choices = GridContainer.new()   # six cartes sur une rangée ; trois colonnes sur un écran étroit
	_choices.add_theme_constant_override("h_separation", 10)
	_choices.add_theme_constant_override("v_separation", 10)
	_box.add_child(_choices)
	_taken = Theme_.label("", 14, Theme_.MUTED)
	_box.add_child(_taken)


func bind(s) -> void:
	session = s
	s.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var width: float = get_viewport_rect().size.x if is_inside_tree() else 1280.0
	_choices.columns = 6 if width >= 1240.0 else 3
	var offers: Array = session.view.draft.offers if session.view.draft != null else []
	_wait.visible = offers.is_empty()
	for c in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()
	for id in Peoples.IDS:   # tous les peuples : ceux déjà pris sont grisés
		_choices.add_child(_choice(id, not offers.has(id)))
	var names: PackedStringArray = []
	var taken: Array = session.view.draft.taken if session.view.draft != null else []
	for pid in taken:
		names.append(Peoples.IDENTITY[pid].name)
	_taken.text = ("Déjà pris : " + ", ".join(names)) if names.size() > 0 else ""


func _choice(id: String, unavailable: bool) -> Button:
	var b := PeopleCard.new(id, false, CARD_SIZE)
	b.pressed.connect(func(): session.choose_people(id))
	if unavailable:
		b.disabled = true
		b.modulate = Color(1, 1, 1, 0.4)
	return b


## Marges de zone sûre (encoche, barre de gestes) : le contenu centré reste dans la zone sûre, le fond reste plein écran.
func apply_safe() -> void:
	var m: Dictionary = Platform.margins()
	offset_left = m.left
	offset_top = m.top
	offset_right = -m.right
	offset_bottom = -m.bottom
