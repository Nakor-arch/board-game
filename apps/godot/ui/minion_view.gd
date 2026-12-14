## Serviteur sur le plateau : emplacement, pastille attaque/vie, clic et infobulle.
## La figurine est en 3D, dans la scène de la table (`TableScene`) : ce nœud la place (son rectangle dit où elle se pose)
## et lui donne son état (`ring`, `alpha`, `card_id`). Il reste le nœud des animations (élan, matérialisation).
extends PanelContainer

const Theme_ = preload("res://ui/theme.gd")
const Click = preload("res://ui/click.gd")
const Cards = preload("res://engine/cards.gd")

signal clicked(uid: int)

## Hauteur réservée à la figurine, en haut de l'emplacement ; la figurine se pose à `FOOT` depuis le haut.
const FIGURE_ROOM := 46.0
const FOOT := 42.0

var uid: int = -1
var card_id: String = ""
var people_id: Variant = null
var owner_people: Variant = null   # peuple du joueur : la couleur du socle (les serviteurs neutres en prennent une)
var ring: String = ""        # "", "ready", "selected", "target" : anneau au pied de la figurine
var exhausted: bool = false
var stats_label: Label


func _init() -> void:
	custom_minimum_size = Vector2(64, 70)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var spacer := Control.new()   # laisse la place à la figurine 3D, qui est derrière
	spacer.custom_minimum_size = Vector2(0, FIGURE_ROOM)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(spacer)
	stats_label = Theme_.label("", 14)
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill: StyleBoxFlat = Theme_.box(Color(0.08, 0.07, 0.06, 0.82), Color("#6b5d45"), 1, 9)
	pill.content_margin_top = 0
	pill.content_margin_bottom = 0
	stats_label.add_theme_stylebox_override("normal", pill)
	v.add_child(stats_label)
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())   # pas de carte : la figurine est posée sur la table
	gui_input.connect(func(e: InputEvent) -> void:
		if Click.tap(self, e):
			clicked.emit(uid))


func update(m: Dictionary, ready: bool, selected: bool, target: bool) -> void:
	uid = m.uid
	card_id = m.cardId
	var card: Dictionary = Cards.CARDS[m.cardId]
	people_id = card.get("peopleId")
	var attack: int = m.attack + m.bonusAttack
	tooltip_text = "%s %d/%d" % [card.name, attack, m.health]
	stats_label.text = "%d/%d" % [attack, m.health]
	exhausted = m.exhausted
	ring = "selected" if selected else ("target" if target else ("ready" if ready else ""))
	modulate = Color(1, 1, 1, 0.65 if m.exhausted else 1.0)
