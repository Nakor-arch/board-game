## Écran de partie : sièges, plateaux, ma zone (héros | phase + main | pouvoir + étape), journal, fin de partie.
## Il n'a aucune logique de jeu : il affiche la session et lui transmet les clics.
extends Control

const Theme_ = preload("res://ui/theme.gd")
const Sync = preload("res://ui/sync.gd")
const HeroView = preload("res://ui/hero_view.gd")
const MinionView = preload("res://ui/minion_view.gd")
const CardView = preload("res://ui/card_view.gd")
const SeatView = preload("res://ui/seat_view.gd")
const Interaction = preload("res://game/interaction.gd")
const HeroPowers = preload("res://engine/hero_powers.gd")
const Peoples = preload("res://engine/peoples.gd")
const Config = preload("res://engine/config.gd")
const Tooltip = preload("res://ui/tooltip.gd")
const Click = preload("res://ui/click.gd")
const TableView = preload("res://ui/table_view.gd")
const Board = preload("res://engine/board.gd")
const Stats = preload("res://game/stats.gd")
const FxLayer = preload("res://ui/fx_layer.gd")
const Platform = preload("res://ui/platform.gd")
const TouchAssist = preload("res://visual/touch_assist.gd")
const Medallion = preload("res://ui/medallion.gd")
const Sectors = preload("res://visual/sectors.gd")

const SPIN_STEP := 30.0     # degrés par appui sur un bouton ou une flèche
const SPIN_WHEEL := 10.0    # degrés par cran de molette
const SIDE_MARGIN := 12.0   # les pastilles des médaillons latéraux dépassent un peu du bord
const EDGE_MARGIN := 4.0

signal replay_requested

var session

var head_label: Label
var error_label: Label
var log_button: Button
var recenter_button: Button
var _spin_drag: Dictionary = {}   # glisser pour tourner la table : {last (écran), start, active, touch}
var log_panel: PanelContainer
var log_label: Label
var zones: Dictionary = {}      # position -> {root, seat, board}
var my_board: Control
var my_hero: HeroView
var my_name: Label
var my_deck: Label
var step_labels: Dictionary = {}
var timer_label: Label
var hint_label: Label
var hand_box: Control   # la main en éventail : les cartes sont placées à la main (`_fan_hand`)
var hand_hover: Control = null

## Éventail : écart d'angle entre deux cartes (degrés, plafonné pour toute la main), chute des cartes des bords, mise en avant au survol.
const FAN_STEP := 4.5
const FAN_MAX := 40.0
const FAN_DROP := 1.0
const FAN_DROP_MAX := 24.0
const HOVER_SCALE := 1.3
const HOVER_LIFT := 66.0
var power_button: Button
var step_button: Button
var cancel_button: Button
var help_label: Label
var end_panel: PanelContainer
var end_label: Label
var replay_button: Button
var dead_banner: Label
var tip: Tooltip
var table_view: TableView
var world: Control
var content: MarginContainer
var fx
var table_zone: Control


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# `world` regroupe tout ce qui tremble à l'impact (table, sièges, plateaux, main) ; les surcouches restent fixes.
	world = Control.new()
	world.set_anchors_preset(Control.PRESET_FULL_RECT)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(world)
	table_view = TableView.new()
	world.add_child(table_view)
	var margin := MarginContainer.new()
	content = margin
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	apply_safe()
	world.add_child(margin)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 4)
	margin.add_child(main)

	var head := HBoxContainer.new()   # en-tête : par-dessus la zone de la table (il n'y prend pas de place)
	head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(head)
	head_label = Theme_.label("", 15)
	head.add_child(head_label)
	var sp := Control.new()
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE   # sinon il avale les appuis que l'aide au toucher doit recevoir
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	error_label = Theme_.label("", 14, Theme_.ERROR)
	head.add_child(error_label)
	log_button = Button.new()
	log_button.text = "Journal"
	log_button.toggle_mode = true
	log_button.toggled.connect(func(on: bool) -> void: log_panel.visible = on)
	head.add_child(log_button)
	for step in [["◀", -SPIN_STEP, "Tourner la table vers la gauche (flèche gauche)"], ["▶", SPIN_STEP, "Tourner la table vers la droite (flèche droite)"]]:
		var b := Button.new()
		b.text = step[0]
		b.tooltip_text = step[1 + 1]
		b.pressed.connect(func() -> void: set_spin(table_view.scene.spin_deg + float(step[1])))
		head.add_child(b)
	recenter_button = Button.new()
	recenter_button.text = "Recentrer"
	recenter_button.tooltip_text = "Remet votre côté de la table en bas"
	recenter_button.visible = false
	recenter_button.pressed.connect(func() -> void: set_spin(0.0))
	head.add_child(recenter_button)
	head.move_child(recenter_button, log_button.get_index())

	# zone de la table : la table ronde, entière, et sur elle les plateaux ; avatars autour (placés par `_layout_table`)
	table_zone = Control.new()
	table_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(table_zone)
	table_zone.resized.connect(_layout_table)
	for pos in ["top", "left", "right"]:
		zones[pos] = _make_zone(pos)
		table_zone.add_child(zones[pos].board)
		table_zone.add_child(zones[pos].seat)
	my_board = _make_board()
	table_zone.add_child(my_board)

	# ma zone : trois colonnes
	var dock := HBoxContainer.new()
	dock.add_theme_constant_override("separation", 10)
	main.add_child(dock)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(130, 0)
	my_hero = HeroView.new(true)
	left.add_child(my_hero)
	my_name = Theme_.label("", 13)
	left.add_child(my_name)
	my_deck = Theme_.label("", 12, Theme_.MUTED)
	left.add_child(my_deck)
	dock.add_child(left)
	var centre := VBoxContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.add_theme_constant_override("separation", 2)
	dock.add_child(centre)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	centre.add_child(bar)
	for ph in ["play", "combat"]:
		var l := Theme_.label("Jeu" if ph == "play" else "Combat", 14, Theme_.MUTED)
		step_labels[ph] = l
		bar.add_child(l)
	timer_label = Theme_.label("", 16, Theme_.SELECT)
	bar.add_child(timer_label)
	hint_label = Theme_.label("", 13, Theme_.MUTED)
	bar.add_child(hint_label)
	hand_box = Control.new()
	hand_box.custom_minimum_size = Vector2(0, CardView.SIZE.y)
	hand_box.resized.connect(func() -> void: _fan_hand(0))
	centre.add_child(hand_box)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(170, 0)
	right.add_theme_constant_override("separation", 6)
	dock.add_child(right)
	power_button = Button.new()
	power_button.name = "PowerButton"
	power_button.pressed.connect(func() -> void:
		tip.hide_now()
		if tip.consume_long_press():
			return
		session.click_power())
	power_button.mouse_entered.connect(func() -> void: tip.hover_enter())
	power_button.mouse_exited.connect(func() -> void: tip.hover_exit())
	power_button.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				tip.press_begin(e.device == InputEvent.DEVICE_ID_EMULATION)
			else:
				tip.press_end())
	right.add_child(power_button)
	step_button = Button.new()
	step_button.name = "StepButton"
	step_button.pressed.connect(func() -> void: session.click_step())
	right.add_child(step_button)
	cancel_button = Button.new()
	cancel_button.name = "CancelButton"
	cancel_button.text = "Annuler"
	cancel_button.pressed.connect(func() -> void: session.cancel())
	right.add_child(cancel_button)
	help_label = Theme_.label("", 12, Theme_.MUTED)
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(help_label)

	# surcouches : journal, fin de partie, élimination
	log_panel = PanelContainer.new()
	log_panel.mouse_filter = Control.MOUSE_FILTER_STOP   # un panneau ouvert couvre ce qu'il y a dessous, aussi pour l'aide au toucher
	log_panel.visible = false
	log_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	log_panel.position = Vector2(900, 36)
	log_panel.custom_minimum_size = Vector2(360, 0)
	log_label = Theme_.label("", 12)
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_panel.add_child(log_label)
	add_child(log_panel)
	dead_banner = Theme_.label("Vous êtes éliminé : les IA terminent la partie.", 15, Theme_.ERROR)
	dead_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	dead_banner.position = Vector2(440, 34)
	add_child(dead_banner)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	end_panel = PanelContainer.new()
	end_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	end_panel.add_theme_stylebox_override("panel", Theme_.box(Theme_.PANEL, Theme_.SELECT, 4, 12))
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 12)
	end_panel.add_child(ev)
	end_label = Theme_.label("", 28)
	ev.add_child(end_label)
	replay_button = Button.new()
	replay_button.name = "ReplayButton"
	replay_button.text = "Rejouer"
	replay_button.pressed.connect(func() -> void: replay_requested.emit())
	ev.add_child(replay_button)
	end_panel.visible = false
	cc.add_child(end_panel)
	tip = Tooltip.new()
	add_child(tip)


## Plateau d'un joueur : un calque (aux dimensions de la zone de la table) dont `_place_minions` pose les serviteurs.
func _make_board() -> Control:
	var board := Control.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return board


func _make_zone(pos: String) -> Dictionary:
	var seat := SeatView.new(pos != "top", pos == "top")
	seat.visible = false
	var board: Control = _make_board()
	board.visible = false
	return {"root": seat, "seat": seat, "board": board}


func _process(delta: float) -> void:
	tip.tick(delta)
	if table_view != null:
		table_view.scene.set_pulse(Time.get_ticks_msec() / 1000.0)
	_follow_minions()
	if tip.shown:
		tip.reset_size()
		tip.global_position = Vector2(power_button.global_position.x + power_button.size.x - tip.size.x, power_button.global_position.y - tip.size.y - 6)


## Les figurines 3D se posent là où sont les serviteurs (qui bougent : élan, matérialisation).
func _follow_minions() -> void:
	if session == null or table_view == null or not is_visible_in_tree():
		return
	var items: Array = []
	var boards: Array = [my_board]
	for z in zones.values():
		if z.board.visible:
			boards.append(z.board)
	for b in boards:
		for n in b.get_children():
			if n is MinionView and n.card_id != "" and not n.is_queued_for_deletion():
				items.append(_figure_item(n))
	table_view.scene.sync_minions(items)


## Où et comment dessiner la figurine d'un serviteur : au pied de son emplacement (repère de la zone de la table).
func _figure_item(n: MinionView) -> Dictionary:
	var sc: float = n.scale.x
	var rel: float = n.scale.x / n.rest_scale.x
	var center: Vector2 = n.global_position + n.size * sc / 2.0   # coin visible (le pivot est déjà pris en compte)
	var top: float = center.y - n.size.y * sc / 2.0
	var body: CanvasItem = n.get_child(0) if n.get_child_count() > 0 else null
	var alpha: float = n.modulate.a * n.self_modulate.a * (body.modulate.a if body != null else 1.0)
	var foot: Vector2 = Vector2(center.x, top + MinionView.FOOT * sc) - world.global_position - table_view.area.position
	return {"uid": n.uid, "card_id": n.card_id, "people": n.people_id, "owner_people": n.owner_people, "foot": foot, "scale": rel, "alpha": alpha, "ring": n.ring}


## Marges du contenu : marges de base + zone sûre de l'appareil (encoche, barre de gestes). Le décor reste plein écran.
func apply_safe() -> void:
	var m: Dictionary = Platform.margins()
	content.add_theme_constant_override("margin_left", int(SIDE_MARGIN + m.left))
	content.add_theme_constant_override("margin_right", int(SIDE_MARGIN + m.right))
	content.add_theme_constant_override("margin_top", int(EDGE_MARGIN + m.top))
	content.add_theme_constant_override("margin_bottom", int(EDGE_MARGIN + m.bottom))


## Appui tactile qui ne tombe sur aucun contrôle : on vise le plus proche dans une zone de la taille d'un doigt.
func _gui_input(e: InputEvent) -> void:
	if session == null or not Click.tap(self, e):
		return
	if Platform.is_touch():
		var targets: Array = _touch_targets()
		var rects: Array = targets.map(func(t) -> Rect2: return t.rect)
		var i: int = TouchAssist.pick(e.position, rects, Platform.min_target())
		if i >= 0:
			targets[i].act.call()
			accept_event()
			return
	var hero_id: String = _hero_under(e.position)
	if hero_id != "":
		session.click_hero(hero_id)
		accept_event()
		return
	var cell: int = _cell_under(e.position)
	if cell >= 0:
		session.click_cell(cell)
		accept_event()


## Éléments touchables visibles : {rect (repère de l'écran), act}.
func _touch_targets() -> Array:
	var out: Array = []
	var stack: Array = [content]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		for k in c.get_children():
			stack.append(k)
		if not (c is Control) or not c.is_visible_in_tree() or c.size.x <= 0.0:
			continue
		var r: Rect2 = get_global_transform().affine_inverse() * (c.get_global_transform() * Rect2(Vector2.ZERO, c.size))   # tient compte de l'échelle (élan, matérialisation)
		if c is MinionView:
			out.append({"rect": r, "act": _minion_tap.bind(c.uid)})
		elif c is CardView:
			out.append({"rect": r, "act": session.click_hand.bind(c.index)})
		elif c is Button and not c.disabled:
			out.append({"rect": r, "act": _press_button.bind(c)})
	return out


static func _press_button(b: Button) -> void:
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed   # émet `toggled`
	else:
		b.pressed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_RESIZED:
		if content != null:
			apply_safe()


## Tourne la table (degrés) et replace serviteurs, héros et avatars.
func set_spin(deg: float) -> void:
	var sc = table_view.scene
	sc.set_spin(deg)
	recenter_button.visible = absf(sc.spin_deg) > 0.5
	_layout_table()


## Faire tourner la table : glisser (bouton gauche hors d'une case, bouton droit ou du milieu, un doigt), molette, flèches ou boutons.
## La table suit le pointeur : l'angle est celui du point de la table sous le pointeur, vu du centre.
func _input(e: InputEvent) -> void:
	if session == null or table_view == null or not is_visible_in_tree():
		return
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_LEFT or e.keycode == KEY_RIGHT):
		set_spin(table_view.scene.spin_deg + (SPIN_STEP if e.keycode == KEY_RIGHT else -SPIN_STEP))
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton:
		if e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if table_zone.get_global_rect().has_point(e.global_position):
				set_spin(table_view.scene.spin_deg + (SPIN_WHEEL if e.button_index == MOUSE_BUTTON_WHEEL_UP else -SPIN_WHEEL))
				get_viewport().set_input_as_handled()
			return
		var rotating_button: bool = e.button_index == MOUSE_BUTTON_RIGHT or e.button_index == MOUSE_BUTTON_MIDDLE
		var left_drag: bool = e.button_index == MOUSE_BUTTON_LEFT
		if not (rotating_button or left_drag):
			return
		if e.pressed:
			if table_zone.get_global_rect().has_point(e.global_position):
				var local: Vector2 = get_global_transform().affine_inverse() * e.global_position
				var hovered: Control = get_viewport().gui_get_hovered_control()
				var on_piece: bool = false
				while hovered != null and hovered != self:   # une figurine ou un médaillon : c'est un clic, pas un glissement
					if hovered is MinionView or hovered is Medallion or hovered is CardView or hovered is Button:
						on_piece = true
					hovered = hovered.get_parent() as Control
				if rotating_button or Click.is_touch_event(e) or (_cell_under(local) < 0 and not on_piece):
					_spin_drag = {"last": e.global_position, "start": e.global_position, "active": rotating_button}
		else:
			var was: bool = _spin_drag.get("active", false)
			_spin_drag = {}
			if was:
				get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and not _spin_drag.is_empty():
		var at: Vector2 = e.global_position
		if not _spin_drag.active:
			if at.distance_to(_spin_drag.start) < Click.MOVE_LIMIT:
				return
			_spin_drag.active = true
			_spin_drag.last = at
		var sc = table_view.scene
		var origin: Vector2 = world.global_position + table_view.area.position
		var a: Vector3 = sc.plane_point(_spin_drag.last - origin)
		var b: Vector3 = sc.plane_point(at - origin)
		_spin_drag.last = at
		var turn: float = atan2(b.x, b.z) - atan2(a.x, a.z)   # angle du pointeur autour du centre, vu du dessus
		set_spin(sc.spin_deg + rad_to_deg(turn))
		get_viewport().set_input_as_handled()


## Place la table dans sa zone, puis les serviteurs sur la table (un secteur par joueur, en perspective) et les avatars autour.
func _layout_table() -> void:
	var r: Rect2 = table_zone.get_global_rect()
	r.position -= world.global_position
	table_view.set_layout(r)
	if session == null:
		return
	var n: int = session.view.players.size()
	var sc = table_view.scene
	var me: Dictionary = _me(session.view)
	var opp: Array = positions_for(n - 1)
	var boards: Dictionary = {"mine": [my_board, me]}
	var my_index: int = session.view.players.find(me)
	for i in opp.size():
		boards[opp[i]] = [zones[opp[i]].board, session.view.players[(my_index + 1 + i) % n]]
	for pos in boards:
		var board: Control = boards[pos][0]
		board.position = Vector2.ZERO
		board.size = table_zone.size
		var minions: Array = boards[pos][1].get("board", [])
		var uids: Array = minions.map(func(m) -> int: return m.uid)
		_place_minions(board, uids, minions.map(func(m) -> Vector2: return Board.center(m.cell)), sc)
		if pos == "mine":
			continue
		var seat: Control = zones[pos].seat
		var cap: int = int(boards[pos][1].get("capital", -1))
		var mid: Vector2 = sc.project(sc.ref_to_world(Board.center(cap) if cap >= 0 else Sectors.anchor(pos, n)))   # l'avatar suit la capitale du joueur
		var sz: Vector2 = seat.get_combined_minimum_size()
		seat.size = sz
		var box: Rect2 = sc.rim_box
		var centre: Vector2 = box.get_center()
		var y: float = clampf(mid.y - sz.y / 2.0, 0.0, maxf(0.0, table_zone.size.y - sz.y))
		if mid.y < box.position.y + box.size.y * 0.4 and absf(mid.x - centre.x) < box.size.x * 0.28:   # au fond de la table : au-dessus
			seat.position = Vector2(clampf(mid.x - sz.x / 2.0, 0.0, maxf(0.0, table_zone.size.x - sz.x)), 0.0)
		elif mid.x < centre.x:
			seat.position = Vector2(maxf(0.0, box.position.x - sz.x - 6.0), y)
		else:
			seat.position = Vector2(minf(table_zone.size.x - sz.x, box.end.x + 6.0), y)


## Pose les nœuds de serviteurs d'un plateau sur leurs emplacements (pieds sur la table), à l'échelle de la perspective ;
## les plus éloignés d'abord, pour que les plus proches les recouvrent.
func _place_minions(board: Control, uids: Array, slots: Array, sc) -> void:
	var nodes: Array = []
	for c in board.get_children():
		if c is MinionView and not c.is_queued_for_deletion():
			nodes.append(c)
	var placed: Array = []
	for node in nodes:
		var slot: int = uids.find(node.uid)
		if slot < 0 or slot >= slots.size():
			continue
		var ground: Vector3 = sc.ref_to_world(slots[slot])
		var foot: Vector2 = sc.project(ground)
		var k: float = sc.screen_scale_at(ground) * sc.NODE_K
		placed.append({"node": node, "foot": foot, "slot": slot})
		if fx != null and fx._lunge.has(node.uid):
			continue   # en plein élan : l'animation ramènera le serviteur à sa place d'origine
		node.rest_scale = Vector2(k, k)
		node.scale = Vector2(k, k)
		node.pivot_offset = node.size / 2.0
		node.position = foot + Vector2(0.0, (node.size.y / 2.0 - MinionView.FOOT) * k) - node.size / 2.0
	placed.sort_custom(func(a, b) -> bool: return a.foot.y < b.foot.y or (a.foot.y == b.foot.y and a.slot < b.slot))
	for i in placed.size():
		board.move_child(placed[i].node, i)


func bind(s) -> void:
	session = s
	s.changed.connect(refresh)
	fx = FxLayer.new()
	add_child(fx)
	fx.bind(self, s)
	refresh()


func _exit_tree() -> void:
	if fx != null:
		fx.clear()


## Nœud d'un serviteur (par uid), ou null.
func minion_node(uid: int) -> Control:
	var boards: Array = [my_board]
	for z in zones.values():
		boards.append(z.board)
	for b in boards:
		for n in b.get_children():
			if n.has_meta("sync_key") and n.uid == uid:
				return n
	return null


## Médaillon d'un joueur (par id), ou null.
func hero_node(player_id: String) -> Control:
	if my_hero.player_id == player_id:
		return my_hero.medallion
	for z in zones.values():
		if z.seat.hero.player_id == player_id:
			return z.seat.hero.medallion
	return null


static func positions_for(opponents: int) -> Array:
	match opponents:
		1:
			return ["top"]
		2:
			return ["left", "right"]
	return ["top", "left", "right"]


## Peuple de celui qui tient le secteur du joueur `player_id` (null : secteur vacant).
func _holder_people(view: Dictionary, player_id: String) -> Variant:
	var holder: String = session.sector_owner.get(player_id, player_id)
	for p in view.players:
		if p.id == holder:
			return p.get("peopleId")
	return null


## Une entrée par case du plateau : état, couleur et peuple de celui qui la tient, surbrillance selon le mode en cours.
func _cell_items(view: Dictionary, mode: Dictionary) -> Array:
	var by_id: Dictionary = {}
	for p in view.players:
		by_id[p.id] = p
	var hl: Dictionary = {}
	if mode.kind == "placeCell":
		for c in mode.cells:
			hl[c] = "place"
	elif mode.kind == "attack":
		for c in mode.get("cells", []):
			hl[c] = "move"
	if mode.kind != "placeCell":   # cibles : serviteurs et héros (la capitale) se visent sur le plateau
		for t in mode.get("targets", []):
			if t.kind == "minion":
				for p in view.players:
					for m in p.board:
						if m.uid == t.uid:
							hl[m.cell] = "attack"
			elif t.kind == "hero" and by_id.has(t.player) and by_id[t.player].capital >= 0:
				hl[by_id[t.player].capital] = "attack"
	var out: Array = []
	for i in view.cells.size():
		var c: Dictionary = view.cells[i]
		var owner: Variant = by_id.get(c.owner)
		var people: String = str(owner.get("peopleId", "")) if owner != null else ""
		out.append({"kind": c.kind, "people": people, "color": Theme_.people_color(people) if people != "" else Color.WHITE, "hl": hl.get(i, "")})
	return out


## Appui sur une figurine. Elle recouvre à l'écran les cases voisines : quand on choisit une case (pose, déplacement) et que
## la figurine n'est pas elle-même une cible, l'appui vise la case qui se trouve sous le pointeur.
func _minion_tap(uid: int, at: Variant = null) -> void:
	var mode: Dictionary = session.mode
	var wants_cell: bool = mode.kind == "placeCell" or (mode.kind == "attack" and not mode.get("cells", []).is_empty())
	if wants_cell and not session.is_target({"kind": "minion", "uid": uid}) and not (mode.kind == "attack" and mode.uid == uid):
		var cell: int = _cell_under(at if at != null else get_local_mouse_position())
		var lit: Array = mode.get("cells", [])
		if cell >= 0 and lit.has(cell):
			session.click_cell(cell)
			return
	session.click_minion(uid)


## Un héros par joueur en vie, sur sa capitale (le peuple n'est connu qu'après le draft).
func _hero_items(view: Dictionary) -> Array:
	var out: Array = []
	for p in view.players:
		if p.alive and p.get("peopleId") != null and p.capital >= 0:
			out.append({"id": p.id, "people": p.peopleId, "ref": Board.center(p.capital)})
	return out


## Héros ciblable dont la figurine (corps) se trouve sous un point de cet écran (la figurine recouvre les cases derrière elle), sinon "".
func _hero_under(local: Vector2) -> String:
	var global_point: Vector2 = get_global_transform() * local
	var in_scene: Vector2 = global_point - world.global_position - table_view.area.position
	var scene = table_view.scene
	var best: String = ""
	var best_d: float = 1e9
	for id in scene.heroes:
		var h: Dictionary = scene.heroes[id]
		if h.get("dying", false) or not session.is_target({"kind": "hero", "player": id}):
			continue
		var body: Vector2 = scene.project(h.holder.position + Vector3(0.0, scene.FIGURE_SCALE * 0.8, 0.0))
		var d: float = body.distance_to(in_scene)
		if d < best_d and d < 50.0:
			best = id
			best_d = d
	return best


## Case du plateau sous un point de cet écran (coordonnées locales), ou -1.
func _cell_under(local: Vector2) -> int:
	var global_point: Vector2 = get_global_transform() * local
	var in_scene: Vector2 = global_point - world.global_position - table_view.area.position
	if not Rect2(Vector2.ZERO, table_view.area.size).has_point(in_scene):
		return -1
	return table_view.scene.cell_at(in_scene)


func _me(view: Dictionary) -> Dictionary:
	for p in view.players:
		if p.id == view.me:
			return p
	return {}


func refresh() -> void:
	var view: Dictionary = session.view
	var me: Dictionary = _me(view)
	var current: Dictionary = view.players[view.current]
	var my_turn: bool = Interaction.is_my_turn(view)
	var mode: Dictionary = session.mode
	head_label.text = "Manche %d — tour de %s · %d joueurs" % [view.round, current.name, view.players.size()]
	error_label.text = session.error
	log_label.text = "\n".join(view.log.slice(-10))

	# adversaires dans l'ordre du tour, à partir de celui qui suit le joueur
	var opponents: Array = []
	var my_index: int = view.players.find(me)
	for k in range(1, view.players.size()):
		opponents.append(view.players[(my_index + k) % view.players.size()])
	var ready: Array = Interaction.ready_attackers(view)
	# chaque secteur prend la couleur du peuple de celui qui le tient (celui qui a éliminé son joueur, le cas échéant)
	var assignments: Array = [{"pos": "mine", "people": _holder_people(view, me.id)}]
	for i in opponents.size():
		assignments.append({"pos": positions_for(opponents.size())[i], "people": _holder_people(view, opponents[i].id)})
	table_view.update(assignments, view.players.size())
	table_view.scene.set_cells(_cell_items(view, mode))
	table_view.scene.set_heroes(_hero_items(view))
	_layout_table.call_deferred()
	var pos_list: Array = positions_for(opponents.size())
	for pos in zones:
		zones[pos].root.visible = pos_list.has(pos)
		zones[pos].board.visible = pos_list.has(pos)
	for i in opponents.size():
		var p: Dictionary = opponents[i]
		var z: Dictionary = zones[pos_list[i]]
		z.seat.update(p, p.id == current.id and not view.finished, false, Stats.line(view, p))   # le héros se cible sur le plateau, pas sur l'avatar
		_sync_board(z.board, p, ready, mode)
	_sync_board(my_board, me, ready, mode)

	# ma zone
	my_hero.update(me, me.id == current.id and not view.finished, false)
	my_name.text = "%s (vous) — %s" % [me.name, Peoples.IDENTITY[me.peopleId].name if me.get("peopleId") != null else ""]
	my_deck.text = "Deck : %d\n%s" % [me.deckSize, Stats.line(view, me)]
	for ph in step_labels:
		step_labels[ph].add_theme_color_override("font_color", Theme_.TEXT if view.phase == ph else Theme_.MUTED)
	timer_label.visible = my_turn and session.TIMER_ENABLED
	timer_label.text = "%d s" % session.seconds_left
	timer_label.add_theme_color_override("font_color", Theme_.ERROR if session.seconds_left <= 3 else Theme_.SELECT)
	hint_label.text = "Choisissez la carte à défausser." if mode.kind == "powerDiscard" else ""
	_sync_hand(view, me, my_turn, mode)

	# pouvoir et bouton d'étape
	var power: Dictionary = HeroPowers.HERO_POWERS[me.peopleId]
	power_button.text = "%s (%d)" % [power.name, Config.HERO_POWER_COST]
	var pa: Variant = Interaction.analyze_hero_power(view) if my_turn and view.phase == "play" and me.alive else null
	power_button.disabled = session.locked or pa == null or pa.kind == "blocked"
	var why: String = ""
	if pa != null:
		why = pa.reason if pa.kind == "blocked" else ""
	elif me.alive:
		why = "Disponible pendant votre étape de jeu."
	tip.set_content(power.name, Config.HERO_POWER_COST, power.description, why)
	modulate = Color(0.9, 0.9, 0.9) if session.locked else Color(1, 1, 1)
	step_button.text = "Terminer le tour" if view.phase == "combat" else "Passer au combat"
	step_button.disabled = session.locked or not my_turn
	cancel_button.visible = mode.kind != "idle"
	help_label.text = ""

	# bandeaux
	end_panel.visible = view.finished
	if view.finished:
		var w: Variant = view.get("winner")
		var winner_name: String = ""
		for p in view.players:
			if p.id == w:
				winner_name = p.name
		end_label.text = "Vous avez gagné !" if w == view.me else "%s a gagné" % (winner_name if winner_name != "" else "Personne")
	dead_banner.visible = not view.finished and not me.alive


func _sync_board(box: Control, p: Dictionary, ready: Array, mode: Dictionary) -> void:
	Sync.sync(box, p.board,
		func(m): return m.uid,
		func(_m):
			var n := MinionView.new()
			n.clicked.connect(func(uid: int) -> void: _minion_tap(uid))
			return n,
		func(n, m):
			n.custom_minimum_size = Sectors.minion_size(session.view.players.size())
			n.size = n.custom_minimum_size
			n.owner_people = p.get("peopleId")
			var is_mine: bool = p.id == session.view.me
			n.update(m, is_mine and ready.has(m.uid), mode.kind == "attack" and mode.uid == m.uid, session.is_target({"kind": "minion", "uid": m.uid})))


func _sync_hand(view: Dictionary, me: Dictionary, my_turn: bool, mode: Dictionary) -> void:
	var hand: Array = me.get("hand") if me.get("hand") != null else []
	var items: Array = []
	for i in hand.size():
		items.append({"i": i, "id": hand[i]})
	Sync.sync(hand_box, items,
		func(it): return it.i,
		func(_it):
			var c := CardView.new()
			c.clicked.connect(func(i: int) -> void: session.click_hand(i))
			_ignore_mouse_below(c)   # seule la carte reçoit la souris : le survol ne saute pas d'un enfant à l'autre
			c.mouse_entered.connect(func() -> void: _hover_card(c))
			c.mouse_exited.connect(func() -> void:
				if hand_hover == c:
					hand_hover = null
					_fan_hand(0, true))
			return c,
		func(c, it):
			var a: Variant = Interaction.analyze_card(view, it.i) if my_turn and view.phase == "play" else null
			var reason: Variant = null
			if a == null:
				reason = "Les cartes se jouent pendant l’étape de jeu." if my_turn else "Ce n’est pas votre tour."
			elif a.kind == "blocked":
				reason = a.reason
			var discardable: bool = mode.kind == "powerDiscard" and mode.indexes.has(it.i)
			c.update(it.id, it.i, a != null and a.kind != "blocked", reason, discardable))
	_fan_hand(items.size())


## Éventail : les cartes sont posées sur un arc (angle croissant, bords plus bas) ; la carte survolée se redresse, grossit et passe devant.
func _fan_hand(_count: int, animate: bool = false) -> void:
	var n: int = hand_box.get_child_count()
	if n == 0:
		return
	var room: float = hand_box.size.x if hand_box.size.x > 0.0 else 840.0
	var mid: float = (n - 1) / 2.0
	var step_x: float = 0.0 if n == 1 else clampf((room - CardView.SIZE.x - 40.0) / float(n - 1), 18.0, CardView.SIZE.x * 0.62)
	var step_a: float = 0.0 if n == 1 else minf(FAN_STEP, FAN_MAX / float(n - 1))
	# positions de base, puis tout remonte juste assez pour que les coins des cartes inclinées restent dans la zone
	var base: Array = []
	var lowest: float = 0.0
	for i in n:
		var d: float = i - mid
		var rot: float = deg_to_rad(d * step_a)
		var pos := Vector2(room / 2.0 - CardView.SIZE.x / 2.0 + d * step_x, minf(FAN_DROP * d * d, FAN_DROP_MAX))
		base.append({"pos": pos, "rot": rot})
		var half_h: float = CardView.SIZE.y / 2.0 * absf(cos(rot)) + CardView.SIZE.x / 2.0 * absf(sin(rot))
		lowest = maxf(lowest, pos.y + CardView.SIZE.y / 2.0 + half_h)
	var lift: float = maxf(0.0, lowest - hand_box.custom_minimum_size.y)
	for i in n:
		var c: Control = hand_box.get_child(i)
		c.size = CardView.SIZE
		c.pivot_offset = CardView.SIZE / 2.0
		var pos: Vector2 = base[i].pos - Vector2(0, lift)
		var rot: float = base[i].rot
		var scl := Vector2.ONE
		c.z_index = 0
		if c == hand_hover:
			pos = Vector2(pos.x, -HOVER_LIFT)
			rot = 0.0
			scl = Vector2.ONE * HOVER_SCALE
			c.z_index = 100
		_apply_fan(c, pos, rot, scl, animate)


func _apply_fan(c: Control, pos: Vector2, rot: float, scl: Vector2, animate: bool) -> void:
	if c.has_meta("fan_tween"):
		var old: Tween = c.get_meta("fan_tween")
		if old != null and old.is_valid():
			old.kill()
	if animate and c.is_inside_tree():
		var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "position", pos, 0.12)
		tw.tween_property(c, "rotation", rot, 0.12)
		tw.tween_property(c, "scale", scl, 0.12)
		c.set_meta("fan_tween", tw)
	else:
		c.position = pos
		c.rotation = rot
		c.scale = scl


func _hover_card(c: Control) -> void:
	hand_hover = c
	_fan_hand(0, true)


static func _ignore_mouse_below(n: Node) -> void:
	for k in n.get_children():
		if k is Control:
			k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_below(k)
