## Écran de draft (port de renderDraft) : trois peuples proposés, un à choisir.
extends CenterContainer

const Theme_ = preload("res://ui/theme.gd")
const Platform = preload("res://ui/platform.gd")
const Peoples = preload("res://engine/peoples.gd")
const HeroPowers = preload("res://engine/hero_powers.gd")
const Decks = preload("res://engine/decks.gd")
const Cards = preload("res://engine/cards.gd")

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
	var ident: Dictionary = Peoples.IDENTITY[id]
	var power: Dictionary = HeroPowers.HERO_POWERS[id]
	var own: PackedStringArray = []
	for c in Decks.PEOPLE_DECKS[id]:
		if Cards.CARDS[c].peopleId == id and not own.has(Cards.CARDS[c].name):
			own.append(Cards.CARDS[c].name)
	var b := Button.new()
	b.name = "choose-" + id
	b.custom_minimum_size = Vector2(280, 210)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = false
	b.text = "%s\n%s\n\nPouvoir : %s — %s\n\nCartes : %s" % [ident.name, ident.theme, power.name, power.description, ", ".join(own)]
	b.add_theme_color_override("font_color", Theme_.TEXT)
	b.add_theme_stylebox_override("normal", Theme_.box(Theme_.PANEL, Theme_.people_color(id), 3))
	b.add_theme_stylebox_override("hover", Theme_.box(Theme_.PANEL_LIGHT, Theme_.people_color(id), 4))
	b.pressed.connect(func(): session.choose_people(id))
	return b


## Marges de zone sûre (encoche, barre de gestes) : le contenu centré reste dans la zone sûre, le fond reste plein écran.
func apply_safe() -> void:
	var m: Dictionary = Platform.margins()
	offset_left = m.left
	offset_top = m.top
	offset_right = -m.right
	offset_bottom = -m.bottom
