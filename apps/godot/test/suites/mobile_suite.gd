## Mobile : formats d'écran, zones sûres, cibles tactiles, cycle de vie.
extends RefCounted

const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const Platform = preload("res://ui/platform.gd")
const TouchAssist = preload("res://visual/touch_assist.gd")
const Click = preload("res://ui/click.gd")
const Tooltip = preload("res://ui/tooltip.gd")
const H = preload("res://test/helpers.gd")


static func run(t) -> void:
	await _formats(t)
	await _safe_area(t)
	_fit(t)
	_assist_pure(t)
	await _assist_screen(t)
	await _gestures(t)
	await _lifecycle(t)
	await _routing(t)
	await _safe_screens(t)
	_minor_pure(t)
	await _fx_pause(t)


static func _state(n: int) -> Dictionary:
	var peoples: Array = ["sylvains", "orques", "nains", "marchands"]
	var s: Dictionary = H.mk_state(n, peoples.slice(0, n))
	s.phase = "play"
	for p in s.players:
		var i: int = s.players.find(p)
		p.mana = 6
		p.maxMana = 6
		p.board = [H.mk(100 + i * 10 + 1, "soldat"), H.mk(100 + i * 10 + 2, "sentinelle"), H.mk(100 + i * 10 + 3, "recrue"), H.mk(100 + i * 10 + 4, "soldat"), H.mk(100 + i * 10 + 5, "cavalier")]
	s.players[0].hand = ["seigneur-orque", "eboulement", "colporteur", "floraison", "cavalier", "renfort", "sentinelle", "soldat", "recrue", "eclair"]
	return s


## Écran dans un conteneur de la taille voulue (comme la fenêtre d'un appareil), mis en page.
static func _screen(t, n: int, size: Vector2) -> Array:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_TOP_LEFT)
	holder.size = size
	t.tree.root.add_child(holder)
	var sess := Session.new({}, Controller.new(_state(n), "human"))
	var g := GameScreen.new()
	holder.add_child(g)
	g.bind(sess)
	for _i in 3:
		await t.tree.process_frame
	return [holder, g, sess]


static func _free(t, r: Array) -> void:
	r[2].dispose()
	r[0].queue_free()
	await t.tree.process_frame


## Éléments visibles à lire ou à toucher.
static func _widgets(g) -> Array:
	var out: Array = []
	var stack: Array = [g.content]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		for k in c.get_children():
			stack.append(k)
		if c is Control and (c is Button or c is Label or c is PanelContainer or c.get_script() != null and c is Control and not (c is Container)) and c.is_visible_in_tree() and c.size.x > 0.0 and c.size.y > 0.0 and c != g.content:
			out.append(c)
	return out


## Serviteur à moi le plus à gauche (ou le plus haut) : ses voisins ne le recouvrent pas de ce côté (les serviteurs se jouxtent sur la grille).
## Distance, hors d'un côté d'un serviteur de `extent` pixels, encore dans la zone élargie à la taille minimale tactile (0 si déjà assez grand).
static func _grown(extent: float) -> float:
	return maxf(0.0, (Platform.min_target() - extent) / 2.0 - 1.0)


static func _edge_node(g, side: String) -> Control:
	var best: Control = null
	var best_v: float = INF
	for c in g.my_board.get_children():
		if not (c is Control) or c.is_queued_for_deletion():
			continue
		var vr: Rect2 = c.get_global_transform() * Rect2(Vector2.ZERO, c.size)
		var v: float = vr.position.x if side == "left" else vr.position.y
		if v < best_v:
			best_v = v
			best = c
	return best


static func _outside(widgets: Array, area: Rect2) -> Array:
	var bad: Array = []
	for w in widgets:
		var r: Rect2 = w.get_global_transform() * Rect2(Vector2.ZERO, w.size)   # rectangle réellement dessiné (échelle, rotation de l'éventail)
		if r.position.x < area.position.x - 0.5 or r.position.y < area.position.y - 0.5 or r.end.x > area.end.x + 0.5 or r.end.y > area.end.y + 0.5:
			bad.append("%s %s" % [w.get_class(), r])
	return bad


static func _formats(t) -> void:
	Platform.forced_safe = null
	for size in [Vector2(1280, 720), Vector2(1440, 720), Vector2(1600, 720), Vector2(1280, 960)]:
		for n in [2, 3, 4]:
			var r: Array = await _screen(t, n, size)
			var g = r[1]
			var label := "%dx%d, %d joueurs" % [int(size.x), int(size.y), n]
			t.ok(g.content.get_combined_minimum_size().y <= size.y, label + " : hauteur minimale tient")
			t.ok(g.content.get_combined_minimum_size().x <= size.x, label + " : largeur minimale tient")
			var bad: Array = _outside(_widgets(g), Rect2(Vector2.ZERO, size))
			t.ok(bad.is_empty(), label + " : rien ne sort de l'écran " + str(bad.slice(0, 3)))
			await _free(t, r)


static func _safe_area(t) -> void:
	var safe := {"left": 100.0, "top": 24.0, "right": 60.0, "bottom": 30.0}
	for n in [2, 4]:
		Platform.forced_safe = safe
		var size := Vector2(1600, 720 + safe.top + safe.bottom)   # la vue grandit de la zone sûre verticale (voir Platform.fit)
		var r: Array = await _screen(t, n, size)
		var g = r[1]
		g.apply_safe()
		for _i in 3:
			await t.tree.process_frame
		var area := Rect2(safe.left, safe.top, size.x - safe.left - safe.right, size.y - safe.top - safe.bottom)
		var bad: Array = _outside(_widgets(g), area)
		t.ok(bad.is_empty(), "zone sûre, %d joueurs : boutons, médaillons et cartes restent dedans %s" % [n, str(bad.slice(0, 3))])
		t.ok(g.table_view.get_global_rect().size.is_equal_approx(size), "zone sûre : le décor occupe tout l'écran")
		await _free(t, r)
	Platform.forced_safe = null
	t.ok(Platform.margins() == {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}, "ordinateur : aucune marge")
	t.ok(not Platform.is_touch(), "ordinateur : pas de mode tactile")


static func _fit(t) -> void:
	# téléphone 2400×1080, encoche à gauche (100 px), barre de gestes en bas (60 px)
	var f: Dictionary = Platform.fit(Vector2(2400, 1080), {"left": 100.0, "top": 0.0, "right": 0.0, "bottom": 60.0})
	t.ok(is_equal_approx(f.scale, 1020.0 / 720.0), "fit : l'échelle fait tenir 720 unités dans la hauteur sûre")
	t.ok(is_equal_approx(f.size.y - f.margins.top - f.margins.bottom, 720.0), "fit : il reste 720 unités de hauteur utile")
	t.ok(f.size.x - f.margins.left - f.margins.right >= 1280.0, "fit : au moins 1280 unités de largeur utile")
	t.ok(is_equal_approx(f.size.x * f.scale, 2400.0) and is_equal_approx(f.size.y * f.scale, 1080.0), "fit : la vue couvre tout l'écran")
	var g: Dictionary = Platform.fit(Vector2(1280, 720), {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	t.ok(g.size == Vector2(1280, 720) and g.scale == 1.0, "fit : sans zone sûre, rien ne change")
	# tablette 4:3 : la largeur limite, pas la hauteur
	var h: Dictionary = Platform.fit(Vector2(1600, 1200), {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	t.ok(is_equal_approx(h.scale, 1.25) and h.size.y > 720.0, "fit : 4:3, la largeur limite l'échelle")


static func _assist_pure(t) -> void:
	var a := Rect2(0, 0, 60, 60)
	var b := Rect2(70, 0, 60, 60)   # voisine à 10 unités
	t.ok(TouchAssist.pick(Vector2(30, 30), [a, b], 80.0) == 0, "assist : un appui dans la cible vise la cible")
	t.ok(TouchAssist.pick(Vector2(-8, 30), [a, b], 80.0) == 0, "assist : un appui juste à côté vise la cible (zone élargie)")
	t.ok(TouchAssist.pick(Vector2(66, 30), [a, b], 80.0) == 1, "assist : entre deux cibles, la plus proche l'emporte")
	t.ok(TouchAssist.pick(Vector2(64, 30), [a, b], 80.0) == 0, "assist : entre deux cibles, la plus proche l'emporte (autre côté)")
	t.ok(TouchAssist.pick(Vector2(300, 300), [a, b], 80.0) == -1, "assist : un appui loin de tout ne vise rien")
	t.ok(TouchAssist.pick(Vector2(-8, 30), [a, b], 60.0) == -1, "assist : sans élargissement, la zone reste celle du dessin")
	# ex æquo : la plus petite cible
	# ex æquo exact (distance 5 des deux côtés) : la plus petite cible l'emporte
	t.ok(TouchAssist.pick(Vector2(65, 10), [Rect2(0, 0, 60, 60), Rect2(70, 0, 20, 20)], 80.0) == 1, "assist : ex æquo, la plus petite cible l'emporte")


static func _assist_screen(t) -> void:
	Platform.forced_touch = true
	Platform.forced_min_target = 82.0
	var st: Dictionary = _state(2)
	st.phase = "combat"
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	t.tree.root.add_child(holder)
	var sess := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	holder.add_child(g)
	g.bind(sess)
	for _i in 3:
		await t.tree.process_frame
	var m: Control = _edge_node(g, "left")
	var vr0: Rect2 = m.get_global_transform() * Rect2(Vector2.ZERO, m.size)
	var left := Vector2(vr0.position.x - _grown(vr0.size.x), vr0.get_center().y)   # juste dans la zone élargie
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = left
	g._gui_input(e)
	t.ok(sess.mode.kind == "attack" and sess.mode.uid == m.uid, "appui à côté d'un serviteur prêt : il est sélectionné")
	sess.cancel()
	var far := Vector2(m.global_position.x - 7.0, m.global_position.y - 300.0)
	e.position = far
	g._gui_input(e)
	t.ok(sess.mode.kind == "idle", "appui loin de tout : rien ne se passe")
	Platform.forced_touch = false
	e.position = left
	g._gui_input(e)
	t.ok(sess.mode.kind == "idle", "avec une souris : l'aide au toucher est inactive")
	Platform.forced_touch = null
	Platform.forced_min_target = null
	sess.dispose()
	holder.queue_free()
	await t.tree.process_frame


static func _ev(pos: Vector2, pressed: bool, touch: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	if touch:
		e.device = InputEvent.DEVICE_ID_EMULATION
	return e


static func _gestures(t) -> void:
	Platform.forced_touch = true
	Platform.forced_min_target = 82.0
	var st: Dictionary = _state(2)
	st.phase = "combat"
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	t.tree.root.add_child(holder)
	var sess := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	holder.add_child(g)
	g.bind(sess)
	for _i in 3:
		await t.tree.process_frame
	var m = _edge_node(g, "left")
	var inside := Vector2(m.size.x / 2.0, m.size.y / 2.0)
	# souris : le clic part à l'appui
	m.gui_input.emit(_ev(inside, true, false))
	t.ok(sess.mode.kind == "attack", "souris : clic à l'appui")
	sess.cancel()
	# tactile : rien à l'appui, le clic part au relâchement
	m.gui_input.emit(_ev(inside, true, true))
	t.ok(sess.mode.kind == "idle", "tactile : rien à l'appui")
	m.gui_input.emit(_ev(inside, false, true))
	t.ok(sess.mode.kind == "attack", "tactile : clic au relâchement")
	sess.cancel()
	# tactile : glisser (relâché loin) = rien
	m.gui_input.emit(_ev(inside, true, true))
	m.gui_input.emit(_ev(inside + Vector2(60, 0), false, true))
	t.ok(sess.mode.kind == "idle", "tactile : un glissement ne déclenche rien")
	# tactile : relâchement sans appui préalable (appui commencé ailleurs) = rien
	m.gui_input.emit(_ev(inside, false, true))
	t.ok(sess.mode.kind == "idle", "tactile : un relâchement sans appui sur ce contrôle ne déclenche rien")
	# aide au toucher : près du serviteur, appui puis relâchement
	var vr1: Rect2 = m.get_global_transform() * Rect2(Vector2.ZERO, m.size)
	var near: Vector2 = Vector2(vr1.position.x - _grown(vr1.size.x), vr1.get_center().y)
	g._gui_input(_ev(near, true, true))
	t.ok(sess.mode.kind == "idle", "aide au toucher : rien à l'appui")
	g._gui_input(_ev(near, false, true))
	t.ok(sess.mode.kind == "attack" and sess.mode.uid == m.uid, "aide au toucher : serviteur visé au relâchement")
	sess.cancel()
	g._gui_input(_ev(near, true, true))
	g._gui_input(_ev(near + Vector2(80, 0), false, true))
	t.ok(sess.mode.kind == "idle", "aide au toucher : un glissement ne déclenche rien")
	Platform.forced_touch = null
	Platform.forced_min_target = null
	sess.dispose()
	holder.queue_free()
	await t.tree.process_frame


static func _lifecycle(t) -> void:
	var App = load("res://ui/app.gd")
	var app = App.new()
	var quits: Array = []
	app.quit_func = func() -> void: quits.append(1)
	t.tree.root.add_child(app)
	await t.tree.process_frame
	# Retour sur l'accueil : quitter
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.ok(quits.size() == 1, "Retour sur l'accueil : l'application se ferme")
	app.start({"name": "Moi", "aiCount": 1, "seed": 7})
	while app.session.locked:
		app.session.pump(0.2)
	await t.tree.process_frame
	t.ok(app.screen_kind() == "draft", "partie lancée : draft")
	# écran allumé pendant une partie
	t.ok(app.keep_awake, "écran maintenu allumé en partie")
	# Retour en partie : confirmation, pas de sortie
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.ok(app.confirm_open() and quits.size() == 1 and app.screen_kind() == "draft", "Retour en partie : confirmation, on ne quitte pas")
	t.ok(app.session.paused, "la confirmation met la partie en pause")
	# Non : reprise
	app.confirm_no()
	t.ok(not app.confirm_open() and not app.session.paused and app.screen_kind() == "draft", "Non : la partie reprend")
	# Retour deux fois : la seconde ferme la confirmation
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.ok(not app.confirm_open() and quits.size() == 1, "Retour pendant la confirmation : elle se ferme")
	# Oui : retour à l'accueil, session libérée
	var old = app.session
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app.confirm_yes()
	await t.tree.process_frame
	t.ok(app.screen_kind() == "setup" and app.session == null and old._disposed, "Oui : retour à l'accueil, session libérée")
	t.ok(not app.keep_awake, "accueil : l'écran peut s'éteindre")
	app.queue_free()
	await t.tree.process_frame

	# arrière-plan : le chrono ne bouge pas
	var st: Dictionary = _state(2)
	var sess := Session.new({}, Controller.new(st, "human"))
	sess.pump(0.1)
	var before: int = sess.seconds_left
	sess.set_paused(true)
	for _i in 600:
		sess.pump(0.1)   # 60 s
	t.ok(sess.seconds_left == before, "pause : le chrono n'avance pas (60 s d'absence)")
	sess.set_paused(false)
	sess.pump(1.0)
	t.ok(sess.seconds_left == before - 1, "reprise : le chrono repart là où il s'était arrêté")
	# application en arrière-plan : notifications
	var app2 = App.new()
	t.tree.root.add_child(app2)
	await t.tree.process_frame
	app2.start({"name": "Moi", "aiCount": 1, "seed": 7})
	app2.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	t.ok(app2.session.paused, "application en arrière-plan : session en pause")
	app2.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	t.ok(not app2.session.paused, "retour au premier plan : la partie reprend")
	# un très long écart entre deux images ne fait pas expirer le chrono
	app2.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app2.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	app2.session.dispose()
	app2.session = sess   # partie au chrono actif (mon tour, étape de jeu)
	var before_view: String = sess.view.phase
	app2._process(60.0)
	t.ok(sess.seconds_left >= before - 1 and sess.view.phase == before_view, "une image de 60 s est bornée : le chrono ne bouge presque pas et l'étape ne change pas")
	sess.dispose()
	app2.queue_free()
	await t.tree.process_frame


## Appui puis relâchement tactiles (émulés en souris) acheminés par le vrai routage de l'interface.
static func _tap_via_gui(sv: SubViewport, pos: Vector2) -> void:
	for pressed in [true, false]:
		sv.push_input(_ev(pos, pressed, true), true)


static func _routing(t) -> void:
	Platform.forced_touch = true
	Platform.forced_min_target = 82.0
	var st: Dictionary = _state(2)
	st.phase = "combat"
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.gui_disable_input = false
	t.tree.root.add_child(sv)
	var sess := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	sv.add_child(g)
	g.bind(sess)
	for _i in 4:
		await t.tree.process_frame
	var m = _edge_node(g, "top")
	var vr: Rect2 = m.get_global_transform() * Rect2(Vector2.ZERO, m.size)
	var top: Vector2 = Vector2(vr.get_center().x, vr.position.y)
	# juste au-dessus du serviteur (zone centrale de la table), dans la zone élargie à 82
	_tap_via_gui(sv, top + Vector2(0, -_grown(vr.size.y)))
	t.ok(sess.mode.kind == "attack" and sess.mode.uid == m.uid, "routage réel : appui à 6 unités au-dessus d'un serviteur (zone centrale) le vise")
	sess.cancel()
	# à côté d'une cible, dans le haut de l'écran : le bouton « Journal » doit s'ouvrir par l'aide (bascule)
	var jb: Button = g.log_button
	var below: Vector2 = Vector2(jb.global_position.x + jb.size.x / 2.0, jb.global_position.y + jb.size.y + 6.0)
	_tap_via_gui(sv, below)
	t.ok(g.log_panel.visible, "routage réel : l'aide ouvre le journal (bouton à bascule)")
	# journal ouvert : un appui sur le journal ne déclenche pas le serviteur caché dessous
	var lp: Control = g.log_panel
	var inside_log: Vector2 = lp.global_position + lp.size / 2.0
	var mode_before: String = sess.mode.kind
	_tap_via_gui(sv, inside_log)
	t.ok(sess.mode.kind == mode_before, "routage réel : un appui sur le journal ne touche rien dessous")
	Platform.forced_touch = null
	Platform.forced_min_target = null
	sess.dispose()
	sv.queue_free()
	await t.tree.process_frame


static func _safe_screens(t) -> void:
	var SetupScreen = load("res://ui/setup_screen.gd")
	var DraftScreen = load("res://ui/draft_screen.gd")
	var safe := {"left": 120.0, "top": 10.0, "right": 40.0, "bottom": 20.0}
	Platform.forced_safe = safe
	var holder := Control.new()
	holder.size = Vector2(1600, 750)
	t.tree.root.add_child(holder)
	var su = SetupScreen.new()
	holder.add_child(su)
	su.apply_safe()
	await t.tree.process_frame
	t.ok(su.position.x == safe.left and su.size.x == 1600.0 - safe.left - safe.right and su.position.y == safe.top, "accueil : contenu dans la zone sûre")
	var sess := Session.new({"name": "Moi", "aiCount": 1, "seed": 7})
	var dr = DraftScreen.new()
	holder.add_child(dr)
	dr.bind(sess)
	dr.apply_safe()
	await t.tree.process_frame
	t.ok(dr.position.x == safe.left and dr.size.x == 1600.0 - safe.left - safe.right, "draft : contenu dans la zone sûre")
	Platform.forced_safe = null
	sess.dispose()
	holder.queue_free()
	await t.tree.process_frame


static func _minor_pure(t) -> void:
	# zone sûre incohérente (plus grande que la moitié de la fenêtre) : ignorée, échelle raisonnable
	var f: Dictionary = Platform.fit(Vector2(1000, 500), {"left": 900.0, "top": 0.0, "right": 900.0, "bottom": 0.0})
	t.ok(f.scale >= 0.25 and f.margins.left == 0.0 and f.margins.right == 0.0, "fit : une zone sûre incohérente est ignorée")
	# marges relatives à la fenêtre : fenêtre pleine écran = marges de l'écran ; fenêtre décalée = encoche comptée une fois
	var area := Rect2(126, 0, 2274, 1080)
	var full: Dictionary = Platform.safe_in_window(area, Vector2(0, 0), Vector2(2400, 1080))
	t.ok(full.left == 126.0 and full.right == 0.0, "zone sûre : fenêtre plein écran")
	var shifted: Dictionary = Platform.safe_in_window(area, Vector2(100, 0), Vector2(2300, 1080))
	t.ok(shifted.left == 26.0 and shifted.right == 0.0, "zone sûre : fenêtre décalée, l'encoche n'est pas comptée deux fois")
	var inner: Dictionary = Platform.safe_in_window(area, Vector2(500, 0), Vector2(1000, 1080))
	t.ok(inner.left == 0.0 and inner.right == 0.0, "zone sûre : fenêtre loin de l'encoche, aucune marge")
	# appui long : le relâchement après plus de 800 ms ne déclenche pas le clic
	var c := Control.new()
	c.size = Vector2(100, 100)
	var now: Array = [1000]
	Click.clock = func() -> int: return now[0]
	Click.tap(c, _ev(Vector2(50, 50), true, true))
	now[0] = 1300
	t.ok(Click.tap(c, _ev(Vector2(50, 50), false, true)), "tactile : appui court = clic")
	Click.tap(c, _ev(Vector2(50, 50), true, true))
	now[0] = 2500
	t.ok(not Click.tap(c, _ev(Vector2(50, 50), false, true)), "tactile : appui long (1,2 s) ne déclenche pas le clic")
	Click.clock = Callable()
	c.free()
	# infobulle : un appui long dont le doigt est relâché ailleurs ne bloque pas le clic suivant
	var tip := Tooltip.new()
	tip.press_begin(true)
	tip.tick(0.6)
	tip.press_end()
	tip.tick(0.5)
	t.ok(not tip.consume_long_press(), "infobulle : appui long relâché hors du bouton, le drapeau expire")
	tip.press_begin(true)
	tip.tick(0.6)
	tip.press_end()
	t.ok(tip.consume_long_press(), "infobulle : appui long relâché sur le bouton, le clic est bien ignoré")
	tip.free()


static func _fx_pause(t) -> void:
	var st: Dictionary = _state(2)
	st.phase = "combat"
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	t.tree.root.add_child(holder)
	var sess := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	holder.add_child(g)
	g.bind(sess)
	for _i in 3:
		await t.tree.process_frame
	g.fx.speed = 1.0
	var a = g.minion_node(101)
	var start: Vector2 = a.global_position
	sess.click_minion(101)
	sess.click_minion(112)
	var _p: int = 0
	while sess.locked and _p < 10:
		sess.pump(0.2)
		_p += 1
	for _w in 40:   # attendre que l'élan démarre vraiment
		if a.global_position.distance_to(start) > 1.0:
			break
		await t.tree.create_timer(0.02).timeout
	var moving: Vector2 = a.global_position
	g.fx.set_paused(true)
	var at_pause: Vector2 = a.global_position
	await t.tree.create_timer(0.3).timeout
	var held: Vector2 = a.global_position
	t.ok(moving.distance_to(start) > 1.0, "l'attaquant a bien pris son élan avant la pause")
	t.ok(held.distance_to(at_pause) < 0.01, "pause : l'élan s'arrête exactement là où il était")
	g.fx.set_paused(false)
	await t.tree.create_timer(0.5).timeout
	t.ok(a.global_position.distance_to(held) > 1.0 or a.global_position.is_equal_approx(start), "reprise : l'animation repart")
	sess.dispose()
	holder.queue_free()
	await t.tree.process_frame
