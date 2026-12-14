## Serviteur sur le plateau : emplacement, pastille attaque/vie, clic et infobulle.
## La figurine est en 3D, dans la scène de la table (`TableScene`) : ce nœud la place (son rectangle dit où elle se pose)
## et lui donne son état (`ring`, `alpha`, `card_id`). Il reste le nœud des animations (élan, matérialisation).
extends PanelContainer

const Theme_ = preload("res://ui/theme.gd")
const Click = preload("res://ui/click.gd")
const Cards = preload("res://engine/cards.gd")
const Art = preload("res://ui/art.gd")

signal clicked(uid: int)

## Hauteur réservée à la figurine, en haut de l'emplacement ; la figurine se pose à `FOOT` depuis le haut.
const FIGURE_ROOM := 34.0
const FOOT := 30.0   # = Sectors.FOOT

var uid: int = -1
var card_id: String = ""
var people_id: Variant = null
var owner_people: Variant = null   # peuple du joueur : la couleur du socle (les serviteurs neutres en prennent une)
var ring: String = ""        # "", "ready", "selected", "target" : anneau au pied de la figurine
var exhausted: bool = false
var stats_label: Label
var name_label: Label
var plate: PanelContainer
var art_plate: Control        # pastille de vie de la famille (`assets/art/badges/vie_<famille>.webp`) sous la figurine
var plate_tex: TextureRect      # pastille de vie
var attack_tex: TextureRect     # pastille d'attaque, à gauche de celle de vie
var p_attack: Label
var p_health: Label
var badge: TextureRect        # Provocation / Charge (`assets/art/badges/`)
var plain_box: VBoxContainer
const PASTILLE := 26.0      # diamètre de la pastille de vie sous la figurine
var rest_scale: Vector2 = Vector2.ONE   # échelle au repos : la perspective rapetisse les serviteurs du fond de la table


func _init() -> void:
	custom_minimum_size = Vector2(64, 70)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(func() -> void: pivot_offset = size / 2.0)   # l'échelle part du centre
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var spacer := Control.new()   # laisse la place à la figurine 3D, qui est derrière
	spacer.custom_minimum_size = Vector2(0, FIGURE_ROOM)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(spacer)
	plate = PanelContainer.new()   # mini-carte dressée devant la figurine : nom et force/vie
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(plate)
	var pv := VBoxContainer.new()
	plain_box = pv
	pv.add_theme_constant_override("separation", -2)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(pv)
	name_label = Theme_.label("", 9, Theme_.MUTED)
	name_label.clip_text = true
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(name_label)
	stats_label = Theme_.label("", 14)
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(stats_label)
	art_plate = Control.new()   # sans taille minimale : l'emplacement garde sa largeur
	art_plate.custom_minimum_size = Vector2(0, PASTILLE)
	art_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_plate.visible = false
	plate.add_child(art_plate)
	var inner := Control.new()
	inner.set_anchors_preset(Control.PRESET_CENTER_TOP)   # pastille centrée sous la figurine
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_plate.add_child(inner)
	plate_tex = TextureRect.new()
	plate_tex.position = Vector2(1.0, 0)
	plate_tex.size = Vector2(PASTILLE, PASTILLE)
	plate_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(plate_tex)
	p_health = Theme_.label("", 14)
	p_health.position = plate_tex.position
	p_health.size = plate_tex.size
	p_health.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_health.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_health.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	p_health.add_theme_constant_override("outline_size", 4)
	inner.add_child(p_health)
	attack_tex = TextureRect.new()
	attack_tex.position = Vector2(-PASTILLE - 1.0, 0)
	attack_tex.size = Vector2(PASTILLE, PASTILLE)
	attack_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	attack_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	attack_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(attack_tex)
	p_attack = Theme_.label("", 14)
	p_attack.position = attack_tex.position
	p_attack.size = attack_tex.size
	p_attack.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_attack.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p_attack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_attack.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	p_attack.add_theme_constant_override("outline_size", 4)
	inner.add_child(p_attack)
	badge = TextureRect.new()
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2.ZERO
	badge.size = Vector2(28, 28)
	badge.position = Vector2(-PASTILLE - 30.0, -2)   # à gauche des pastilles
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	inner.add_child(badge)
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
	tooltip_text = "%s\nAttaque : %d\nPoints de vie : %d / %d" % [card.name, attack, m.health, m.get("maxHealth", m.health)]
	stats_label.text = "%d/%d" % [attack, m.health]
	exhausted = m.exhausted
	name_label.text = card.name
	var pc: Color = Theme_.people_color(people_id if people_id != null else owner_people)
	var ps: StyleBoxFlat = Theme_.box(Color(0.12, 0.1, 0.07, 0.9), pc, 2, 5)
	ps.content_margin_left = 2
	ps.content_margin_right = 2
	ps.content_margin_top = 1
	ps.content_margin_bottom = 1
	plate.add_theme_stylebox_override("panel", ps)
	var fam: String = people_id if people_id != null else "neutre"
	var ptex: Texture2D = Art.texture("badges", "defense")
	art_plate.visible = ptex != null
	plain_box.visible = ptex == null
	if ptex != null:
		plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		plate_tex.texture = ptex
		p_health.text = str(m.health)
		p_attack.text = str(attack)
		attack_tex.texture = Art.texture("badges", "attaque")
	var kws: Array = card.get("keywords", [])
	var btex: Texture2D = Art.texture("badges", "provocation" if "taunt" in kws else ("charge" if "charge" in kws else ""))
	badge.visible = ptex != null and btex != null
	badge.texture = btex
	ring = "selected" if selected else ("target" if target else ("ready" if ready else ""))
	modulate = Color(1, 1, 1, 0.65 if m.exhausted else 1.0)
