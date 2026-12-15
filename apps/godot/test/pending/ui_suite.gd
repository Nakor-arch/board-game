## Interface : réconciliation, configuration, draft, écran de partie et interactions.
extends RefCounted

const Sync = preload("res://ui/sync.gd")
const SetupScreen = preload("res://ui/setup_screen.gd")
const DraftScreen = preload("res://ui/draft_screen.gd")
const App = preload("res://ui/app.gd")
const Session = preload("res://game/session.gd")
const Sectors = preload("res://visual/sectors.gd")
const TableScene = preload("res://visual/table_scene.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const TableView = preload("res://ui/table_view.gd")
const Art = preload("res://ui/art.gd")
const Particles = preload("res://visual/particles.gd")
const Settings = preload("res://visual/settings.gd")
const Tooltip = preload("res://ui/tooltip.gd")
const H = preload("res://test/helpers.gd")


static func _frames(t, n: int = 2) -> void:
	for i in n:
		await t.tree.process_frame


static func run(t) -> void:
	_sync(t)
	await _setup(t)
	await _app_draft(t)
	await _game(t)
	await _interactions(t)
	await _medallion(t)
	await _table(t)
	await _ambient(t)
	_tooltip(t)
	await _end(t)


static func _sync(t) -> void:
	var box := VBoxContainer.new()
	var made := [0]
	var key := func(it): return it.id
	var make := func(it):
		made[0] += 1
		return Label.new()
	var update := func(n, it): n.text = it.text
	Sync.sync(box, [{"id": 1, "text": "a"}, {"id": 2, "text": "b"}], key, make, update)
	t.ok(box.get_child_count() == 2 and made[0] == 2, "sync : création")
	var first: Node = box.get_child(0)
	Sync.sync(box, [{"id": 1, "text": "a2"}, {"id": 2, "text": "b"}, {"id": 3, "text": "c"}], key, make, update)
	t.ok(box.get_child(0) == first and first.text == "a2", "sync : nœud conservé et mis à jour")
	t.ok(box.get_child_count() == 3 and made[0] == 3, "sync : ajout")
	Sync.sync(box, [{"id": 3, "text": "c"}, {"id": 1, "text": "a2"}], key, make, update)
	t.ok(box.get_child_count() == 2 and box.get_child(1) == first and box.get_child(0).text == "c", "sync : suppression et ordre")
	Sync.sync(box, [], key, make, update)
	t.ok(box.get_child_count() == 0, "sync : vidage")
	box.free()


static func _setup(t) -> void:
	var s := SetupScreen.new()
	t.tree.root.add_child(s)
	var got: Array = []
	s.started.connect(func(cfg): got.append(cfg))
	s.name_edit.text = "   "
	s.ai_option.select(2)
	s.start_button.pressed.emit()
	t.ok(got.size() == 1 and got[0].name == "Joueur" and got[0].aiCount == 3, "configuration : nom par défaut, 3 IA")
	t.ok(typeof(got[0].seed) == TYPE_INT and got[0].seed >= 0, "configuration : graine entière")
	s.name_edit.text = "  Alice  "
	s.ai_option.select(0)
	s.submit()
	t.ok(got[1].name == "Alice" and got[1].aiCount == 1, "configuration : nom nettoyé, 1 IA")
	t.ok(s.name_edit.max_length == 20, "nom limité à 20 caractères")
	s.queue_free()
	await _frames(t)


static func _app_draft(t) -> void:
	var app := App.new()
	t.tree.root.add_child(app)
	await _frames(t)
	t.ok(app.screen_kind() == "setup", "l'application démarre sur la configuration")
	app.start({"name": "Moi", "aiCount": 2, "seed": 7})
	t.ok(app.screen_kind() == "draft", "lancement : écran de draft")
	# on laisse se dérouler les choix des IA qui précèdent le mien
	var guard: int = 0
	while app.session.locked and guard < 1000:
		app.session.pump(0.1)
		guard += 1
	var offers: Array = app.session.view.draft.offers
	t.ok(offers.size() == 3, "trois offres")
	var d: Control = app.screen
	for id in offers:
		t.ok(d.find_child("choose-" + id, true, false) != null, "bouton de choix : " + id)
	var pick: String = offers[1]
	d.find_child("choose-" + pick, true, false).pressed.emit()
	guard = 0
	while app.session.locked and guard < 1000:
		app.session.pump(0.1)
		guard += 1
	t.ok(app.session.view.phase == "play", "après le choix : phase de jeu")
	var me: Dictionary = {}
	for p in app.session.view.players:
		if p.id == "human":
			me = p
	t.ok(me.peopleId == pick, "mon peuple est celui choisi")
	app.queue_free()
	await _frames(t)


static func _click(node: Control) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	node.gui_input.emit(e)


static func _fab(n: int, scenario: String = "play") -> Dictionary:
	var s: Dictionary = H.mk_state(n, ["sylvains", "orques", "nains", "marchands"].slice(0, n))
	s.phase = "combat" if scenario == "combat" else "play"
	for i in n:
		s.players[i].mana = 6
		s.players[i].maxMana = 6
		s.players[i].board = [H.mk(100 + i * 10 + 1, "soldat"), H.mk(100 + i * 10 + 2, "sentinelle")]
	s.players[0].hand = ["soldat", "eclair", "renfort", "sentinelle", "cavalier", "floraison", "recrue"]
	if scenario == "end":
		s.finished = true
		s.winner = "ai0"
	return s


static func _screen(t, st: Dictionary) -> Array:
	var sess := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	t.tree.root.add_child(g)
	g.bind(sess)
	await t.tree.process_frame
	await t.tree.process_frame
	return [g, sess]


static func _game(t) -> void:
	# sièges : 2, 3 et 4 joueurs
	var expect: Dictionary = {2: ["top"], 3: ["left", "right"], 4: ["top", "left", "right"]}
	for n in [2, 3, 4]:
		var r: Array = await _screen(t, _fab(n))
		var g = r[0]
		var visible_pos: Array = []
		for pos in ["top", "left", "right"]:
			if g.zones[pos].root.visible:
				visible_pos.append(pos)
		var want: Array = expect[n].duplicate()
		want.sort()
		visible_pos.sort()
		t.eq(visible_pos, want, "%d joueurs : sièges visibles" % n)
		for i in expect[n].size():
			t.ok(g.zones[expect[n][i]].seat.hero.player_id == "ai%d" % i, "%d joueurs : %s = ai%d" % [n, expect[n][i], i])
			t.ok(g.zones[expect[n][i]].board.get_child_count() == 2, "%d joueurs : plateau adverse" % n)
		t.ok(g.my_board.get_child_count() == 2, "mon plateau")
		t.ok(g.hand_box.get_child_count() == 7, "7 cartes en main")
		t.ok(g.timer_label.visible and g.timer_label.text == "15 s", "chrono affiché à mon tour")
		var longest: Array = ["seigneur-orque", "eboulement", "colporteur", "floraison", "cavalier", "renfort", "sentinelle"]
		r[1].controller.state.players[0].hand = longest
		for p in r[1].controller.state.players:
			p.board = [H.mk(200 + p.hand.size() * 0 + r[1].controller.state.players.find(p) * 10 + 1, "soldat"), H.mk(200 + r[1].controller.state.players.find(p) * 10 + 2, "soldat"), H.mk(200 + r[1].controller.state.players.find(p) * 10 + 3, "soldat"), H.mk(200 + r[1].controller.state.players.find(p) * 10 + 4, "soldat"), H.mk(200 + r[1].controller.state.players.find(p) * 10 + 5, "soldat")]
		r[1].view = r[1].controller.view()
		r[1].changed.emit()
		await t.tree.process_frame
		var need: float = g.content.get_combined_minimum_size().y
		t.ok(need <= 720.0, "%d joueurs : hauteur minimale %d ≤ 720" % [n, int(need)])
		r[1].dispose()
		g.queue_free()
	# contenu d'une carte, d'un serviteur, d'un héros
	var r2: Array = await _screen(t, _fab(2))
	var g2 = r2[0]
	var bolt = g2.hand_box.get_child(1)
	t.ok(bolt.name_label.text == "Éclair" and bolt.cost_label.text.contains("2") and bolt.text_label.text.contains("3 dégâts"), "carte : coût, nom, texte")
	t.ok(bolt.framed.visible and not bolt.plain.visible and bolt.f_name.text == "Éclair" and bolt.f_cost.text == "2", "carte neutre : gabarit illustré, titre et coût")
	t.ok(not bolt.f_attack.visible, "sort : pas de force/vie")
	var fan_ok := true
	for k in range(1, g2.hand_box.get_child_count()):
		var prev: Control = g2.hand_box.get_child(k - 1)
		var cur: Control = g2.hand_box.get_child(k)
		fan_ok = fan_ok and cur.position.x > prev.position.x and cur.rotation > prev.rotation
	t.ok(fan_ok, "main en éventail : cartes de gauche à droite, angle croissant")
	var mid_card: Control = g2.hand_box.get_child(g2.hand_box.get_child_count() / 2)
	t.ok(absf(mid_card.rotation) < 0.01 and mid_card.position.y < g2.hand_box.get_child(0).position.y, "carte du milieu droite, plus haute que celle du bord")
	var first: Control = g2.hand_box.get_child(0)
	first.mouse_entered.emit()
	t.ok(g2.hand_hover == first and first.z_index > 0, "survol : carte mise en avant, passe devant")
	first.mouse_exited.emit()
	t.ok(g2.hand_hover == null and first.z_index == 0, "fin de survol : carte remise dans l'éventail")
	var hand_sent: Node = null
	for ch in g2.hand_box.get_children():
		if ch.name_label.text == "Sentinelle":
			hand_sent = ch
	if hand_sent != null:
		t.ok(hand_sent.f_art.visible and hand_sent.f_attack.text == "1" and hand_sent.f_health.text == "3", "Sentinelle : illustration fournie et force/vie dans les emplacements")
	var sent = g2.my_board.get_child(1)
	t.ok(sent.stats_label.text == "1/3" and sent.tooltip_text.contains("Points de vie : 3 / 3") and sent.tooltip_text.contains("Attaque : 1"), "serviteur : stats et infobulle")
	t.ok(g2.zones.top.seat.hero.medallion.hp_label.text == "30" and g2.zones.top.seat.hero.medallion.mana_label.text == "6/6", "médaillon adverse : vie et mana")
	t.ok(g2.power_button.text == "Pousse (2)" or g2.power_button.text.ends_with("(2)"), "bouton de pouvoir : " + g2.power_button.text)
	t.ok(g2.step_button.text == "Passer au combat" and not g2.step_button.disabled, "bouton d'étape")
	# nœuds réutilisés d'un changement à l'autre
	var same_hand = g2.hand_box.get_child(0)
	var same_min = g2.my_board.get_child(0)
	r2[1].changed.emit()
	t.ok(g2.hand_box.get_child(0) == same_hand and g2.my_board.get_child(0) == same_min, "nœuds réutilisés")
	# héros éliminé
	r2[1].controller.state.players[1].alive = false
	r2[1].view = r2[1].controller.view()
	r2[1].changed.emit()
	t.ok(g2.zones.top.seat.hero.medallion.dead_label.visible, "héros éliminé marqué")
	r2[1].dispose()
	g2.queue_free()
	# je suis éliminé : bandeau, la partie continue
	var st: Dictionary = _fab(3)
	st.players[0].alive = false
	st.current = 1
	st.players[1].isAI = false  # pas de rejeu IA dans ce test d'affichage
	var r3: Array = await _screen(t, st)
	t.ok(r3[0].dead_banner.visible, "bandeau « éliminé »")
	t.ok(not r3[0].timer_label.visible, "pas de chrono quand ce n'est pas mon tour")
	t.ok(r3[0].step_button.disabled and r3[0].power_button.disabled, "boutons inactifs hors de mon tour")
	r3[1].dispose()
	r3[0].queue_free()
	await t.tree.process_frame


static func _interactions(t) -> void:
	# carte directe, carte ciblée, annuler
	var st: Dictionary = _fab(2)
	st.players[0].hand = ["soldat", "eclair"]
	var r: Array = await _screen(t, st)
	var g = r[0]
	var s = r[1]
	_click(g.hand_box.get_child(1))
	t.ok(s.mode.kind == "cardTarget", "clic sur l'éclair : mode ciblage")
	t.ok(g.cancel_button.visible, "bouton Annuler visible en ciblage")
	t.ok(g.zones.top.seat.hero.medallion.ring_color == Color("#ef4444"), "héros cible en rouge")
	g.cancel_button.pressed.emit()
	t.ok(s.mode.kind == "idle" and not g.cancel_button.visible, "Annuler")
	_click(g.hand_box.get_child(1))
	_click(g.zones.top.seat.hero.medallion)
	t.ok(s.controller.state.players[1].hp == 27 and s.mode.kind == "idle", "éclair lancé sur le héros adverse")
	t.ok(s.locked and g.modulate.r < 1.0 and g.step_button.disabled, "interface grisée pendant le rejeu")
	_click(g.hand_box.get_child(0))
	t.ok(s.controller.state.players[0].board.size() == 2, "clic ignoré pendant le rejeu")
	s.pump(2.0)
	_click(g.hand_box.get_child(0))
	t.ok(s.controller.state.players[0].board.size() == 3, "carte directe jouée par un clic")
	# bouton d'étape
	s.pump(2.0)
	g.step_button.pressed.emit()
	s.pump(2.0)
	t.ok(s.controller.state.phase == "combat" and g.step_button.text == "Terminer le tour", "passage au combat")
	s.dispose()
	g.queue_free()

	# pouvoir et défausse
	st = _fab(2)
	st.players[0].peopleId = "marchands"
	st.players[0].hand = ["soldat", "recrue"]
	r = await _screen(t, st)
	g = r[0]
	s = r[1]
	g.power_button.pressed.emit()
	t.ok(s.mode.kind == "powerDiscard" and g.hint_label.text == "Choisissez la carte à défausser.", "pouvoir marchand : défausse et aide")
	_click(g.hand_box.get_child(0))
	t.ok(s.mode.kind == "idle" and s.controller.state.players[0].heroPowerUsed, "carte défaussée")
	s.dispose()
	g.queue_free()

	# message d'erreur : affiché puis effacé après 3 s
	st = _fab(2)
	st.players[0].hand = ["soldat"]
	st.players[0].mana = 0
	r = await _screen(t, st)
	g = r[0]
	s = r[1]
	_click(g.hand_box.get_child(0))
	t.ok(g.error_label.text != "", "erreur affichée")
	s.pump(2.9)
	t.ok(g.error_label.text != "", "erreur encore affichée à 2,9 s")
	s.pump(0.2)
	t.ok(g.error_label.text == "" and s.error == "", "erreur effacée après 3 s")
	s.dispose()
	g.queue_free()

	# attaque par clics
	st = _fab(2, "combat")
	r = await _screen(t, st)
	g = r[0]
	s = r[1]
	_click(g.my_board.get_child(0))
	t.ok(s.mode.kind == "attack" and g.my_board.get_child(0).ring == "selected", "attaquant sélectionné (anneau jaune)")
	_click(g.zones.top.board.get_child(1))
	t.ok(s.mode.kind == "idle" and s.controller.state.players[0].board[0].attacked, "attaque lancée")
	s.dispose()
	g.queue_free()
	await t.tree.process_frame


static func _tooltip(t) -> void:
	var tip := Tooltip.new()
	tip.set_content("Pouvoir", 2, "Description", "")
	tip.tick(5.0)
	t.ok(not tip.shown, "pas de survol : rien")
	tip.hover_enter()
	tip.tick(0.9)
	t.ok(not tip.shown, "rien à 0,9 s")
	tip.tick(0.2)
	t.ok(tip.shown and tip.visible, "affichée après 1 s")
	tip.hover_exit()
	t.ok(not tip.shown and not tip.visible, "masquée à la sortie")
	tip.hover_enter()
	tip.tick(1.5)
	tip.hide_now()
	t.ok(not tip.shown, "masquée au clic")
	tip.tick(5.0)
	t.ok(tip.shown, "le survol continue : elle peut revenir")
	tip.hover_exit()
	# appui long (tactile)
	tip.press_begin(false)
	tip.tick(5.0)
	t.ok(not tip.shown and not tip.consume_long_press(), "clic souris long : pas d'infobulle, clic non avalé")
	tip.press_end()
	tip.press_begin(true)
	tip.tick(0.3)
	t.ok(not tip.shown, "appui court : rien")
	tip.tick(0.3)
	t.ok(tip.shown, "appui long : affichée")
	tip.press_end()
	t.ok(not tip.shown and tip.consume_long_press() and not tip.consume_long_press(), "appui long : relâchement masque, un seul clic ignoré")
	tip.free()
	# la session est libérée après dispose (pas de cycle chrono ↔ session)
	var sess := Session.new({}, Controller.new(_fab(2), "human"))
	var ref: WeakRef = weakref(sess)
	sess.dispose()
	sess = null
	t.ok(ref.get_ref() == null, "session libérée après dispose")


static func _end(t) -> void:
	var r: Array = await _screen(t, _fab(3, "end"))
	var g = r[0]
	t.ok(g.end_panel.visible and g.end_label.text == "IA 1 a gagné", "bandeau de fin : " + g.end_label.text)
	var asked := [0]
	g.replay_requested.connect(func(): asked[0] += 1)
	g.replay_button.pressed.emit()
	t.ok(asked[0] == 1, "Rejouer demandé")
	r[1].dispose()
	g.queue_free()
	# l'application revient à la configuration et libère la session
	var app := App.new()
	t.tree.root.add_child(app)
	await t.tree.process_frame
	app.start({"name": "Moi", "aiCount": 1, "seed": 3})
	var guard: int = 0
	while app.session.locked and guard < 1000:
		app.session.pump(0.1)
		guard += 1
	app.session.choose_people(app.session.view.draft.offers[0])
	guard = 0
	while app.session.locked and guard < 1000:
		app.session.pump(0.1)
		guard += 1
	t.ok(app.screen_kind() == "game", "partie affichée")
	var old = app.session
	app.screen.replay_button.pressed.emit()
	t.ok(app.screen_kind() == "setup" and app.session == null and old._disposed, "Rejouer : configuration, session libérée")
	app.queue_free()
	await t.tree.process_frame


static func _medallion(t) -> void:
	var Medallion = load("res://ui/medallion.gd")
	var m = Medallion.new(100.0)
	t.tree.root.add_child(m)
	var got: Array = []
	m.clicked.connect(func(id): got.append(id))
	var p: Dictionary = {"id": "ai0", "name": "IA 1", "peopleId": "orques", "hp": 21, "armor": 3, "mana": 4, "maxMana": 6, "alive": true}
	m.update(p, false, false)
	t.ok(m.armor_label.anchor_top == 0.0 and m.mana_label.anchor_top == 1.0 and m.hp_label.anchor_left == 0.5 and m.hp_label.anchor_top == 1.0 and m.hp_label.text == "21", "pastilles : armure en haut à droite, mana en bas à droite, vie centrée sous l'avatar")
	t.ok(m.hp_label.text == "21" and m.armor_label.text == "3" and m.armor_label.visible and m.mana_label.text == "4/6", "médaillon : vie, armure, mana")
	t.ok(m.ring_color == Color("#b91c1c"), "cadre à la couleur du peuple")
	t.ok(m.initial_label.visible and m.initial_label.text == "O" and not m.portrait.visible, "sans portrait : initiale")
	p.armor = 0
	m.update(p, true, false)
	t.ok(not m.armor_label.visible and m.ring_color == Color("#facc15"), "armure nulle masquée, tour en cours en doré")
	m.update(p, true, true)
	t.ok(m.ring_color == Color("#ef4444"), "cible en rouge")
	p.alive = false
	m.update(p, false, false)
	t.ok(m.dead_label.visible and m.modulate.a < 1.0, "éliminé : grisé")
	_click(m)
	t.ok(got == ["ai0"], "clic émis")
	m.queue_free()
	# éventail adverse : un dos par carte en main
	var SeatView = load("res://ui/seat_view.gd")
	for vert in [false, true]:
		var s = SeatView.new(vert)
		t.tree.root.add_child(s)
		p.alive = true
		p["handSize"] = 4
		p["deckSize"] = 12
		s.update(p, false, false)
		t.ok(s.fan.get_child_count() == 4, "éventail : 4 dos")
		p["handSize"] = 2
		s.update(p, false, false)
		t.ok(s.fan.get_child_count() == 2, "éventail : 2 dos après avoir joué")
		s.queue_free()
	await t.tree.process_frame


static func _table(t) -> void:
	for n in [2, 3, 4]:
		var r: Array = await _screen(t, _fab(n))
		var g = r[0]
		await t.tree.process_frame
		var tv = g.table_view
		t.ok(tv.sector_nodes.size() == n, "%d joueurs : %d secteurs" % [n, tv.sector_nodes.size()])
		t.ok(tv.sector_nodes.has("mine"), "mon secteur présent")
		var want: Array = Sectors.for_players(n)
		var arr: PackedVector4Array = tv.scene.top_material.get_shader_parameter("sec")
		var rim: Dictionary = tv.scene.rim_materials
		t.ok(rim.size() == 4, "%d joueurs : quatre barres de bord" % n)
		t.ok(int(rim["mine"].get_shader_parameter("row")) == TableScene.TILE_ROWS.find(tv.sector_nodes["mine"].people), "%d joueurs : le bord devant moi a la bande de mon peuple" % n)
		if n == 2:   # les côtés sont partagés : la moitié du fond est au joueur d'en face, celle du devant à moi
			var other: String = tv.sector_nodes["top"].people
			var mine_row: int = TableScene.TILE_ROWS.find(tv.sector_nodes["mine"].people)
			var top_row: int = TableScene.TILE_ROWS.find(other)
			for side in ["left", "right"]:
				t.ok(int(rim[side].get_shader_parameter("row")) == top_row and int(rim[side].get_shader_parameter("row2")) == mine_row, "2 joueurs : bord %s partagé (fond : l'adversaire, devant : moi)" % side)
		for i in want.size():
			t.ok(arr[i].x == float(want[i].start) and arr[i].y == float(want[i].width) and arr[i].w >= 1.0 and arr[i].w <= float(TableScene.TILE_ROWS.size()), "%d joueurs : angles du secteur %s (actif, rangée de tuiles valide)" % [n, want[i].pos])
		t.ok(arr.size() == 4 and (n == 4 or arr[3].w == 0.0), "%d joueurs : les secteurs inutilisés sont éteints" % n)
		var zone: Rect2 = tv.area
		t.ok(absf(zone.size.y - g.table_zone.size.y) < 1.0, "la zone de la table est la zone entre l'en-tête et la main")
		t.ok(tv.mouse_filter == Control.MOUSE_FILTER_IGNORE and tv.ambient_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE and tv.scene.mouse_filter == Control.MOUSE_FILTER_IGNORE, "la table ne reçoit aucun clic")
		r[1].dispose()
		g.queue_free()
	# peuple de chaque secteur : mes couleurs ; sans texture de peuple, teinte
	var r2: Array = await _screen(t, _fab(2))
	var tv2 = r2[0].table_view
	t.ok(tv2.scene is SubViewportContainer and tv2.scene.vp.get_node_or_null("Floor") != null, "la table est une scène 3D avec son sol")
	t.ok(r2[0].table_view.clip.clip_contents and r2[0].table_view.clip.size == r2[0].table_view.area.size, "table coupée à sa zone")
	var col2: PackedVector4Array = tv2.scene.top_material.get_shader_parameter("col")
	var mine_col: Color = Color("#15803d")
	t.ok(absf(col2[0].x - mine_col.r) < 0.01 and absf(col2[0].y - mine_col.g) < 0.01, "secteur teinté de la couleur du peuple")
	t.ok(r2[0].table_view.sector_nodes["top"].people == "orques", "secteur du haut = peuple adverse")
	t.ok(Art.texture("table", "surface") != null and Art.texture("table", "room") != null, "images de la table importées")
	t.ok(Art.texture("tables", "orques") == null, "pas de texture de peuple : substitut")
	r2[1].dispose()
	r2[0].queue_free()
	await t.tree.process_frame


static func _ambient(t) -> void:
	var r: Array = await _screen(t, _fab(4))
	var g = r[0]
	var s = r[1]
	var tv = g.table_view
	t.ok(tv.ambient_nodes.size() == 4, "4 joueurs : 4 ambiances")
	var limit: float = 0.92 * float(Sectors.TABLE.surface) / float(Sectors.TABLE.canvas) * 100.0 + 0.01
	for pos in tv.ambient_nodes:
		var amb = tv.ambient_nodes[pos]
		t.ok(amb.particles.size() == 12, "ambiance %s : 12 particules (secteur de 90°)" % pos)
		var ok: bool = true
		for p in amb.particles:
			ok = ok and Vector2(p.left - 50.0, p.top - 50.0).length() <= limit
		t.ok(ok, "ambiance %s : toutes les particules dans le disque du dessus" % pos)
	var before: Dictionary = tv.ambient_nodes.duplicate()
	for i in 100:
		s.changed.emit()
	var same: bool = true
	for pos in before:
		same = same and tv.ambient_nodes[pos] == before[pos]
	t.ok(same, "les ambiances survivent à 100 changements (phase continue)")
	var amb0 = tv.ambient_nodes["mine"]
	var u0: float = amb0.progress(amb0.particles[0])
	amb0._process(0.5)
	t.ok(absf(amb0.progress(amb0.particles[0]) - u0) > 0.001, "le temps fait avancer les particules")
	# un changement de peuple de secteur recrée l'ambiance
	tv.update([{"pos": "mine", "people": "nains"}, {"pos": "top", "people": "orques"}, {"pos": "left", "people": "nains"}, {"pos": "right", "people": "nomades"}], 4)
	t.ok(tv.ambient_nodes["mine"] != amb0 and tv.ambient_nodes["mine"].people == "nains", "peuple changé : ambiance recréée")
	r[1].dispose()
	var amb_ref = tv.ambient_nodes["top"]
	g.queue_free()
	await t.tree.process_frame
	await t.tree.process_frame
	t.ok(not is_instance_valid(amb_ref), "ambiances libérées avec l'écran")

	# densité 0 et mouvement réduit : aucune particule
	var tv2 = TableView.new()
	tv2.density = 0.0
	t.tree.root.add_child(tv2)
	tv2.update([{"pos": "mine", "people": "sylvains"}, {"pos": "top", "people": "orques"}], 2)
	t.ok(tv2.ambient_nodes["mine"].particles.is_empty() and not tv2.ambient_nodes["mine"].is_processing(), "densité 0 : aucune particule")
	tv2.queue_free()
	Settings.forced = true
	var tv3 = TableView.new()
	t.tree.root.add_child(tv3)
	tv3.update([{"pos": "mine", "people": "sylvains"}, {"pos": "top", "people": "orques"}], 2)
	t.ok(tv3.ambient_nodes["top"].particles.is_empty(), "mouvement réduit : aucune particule")
	Settings.forced = false
	tv3.queue_free()
	await t.tree.process_frame
