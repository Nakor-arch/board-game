## Mobile : formats d'écran, zones sûres, cibles tactiles, cycle de vie.
extends RefCounted

const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const Platform = preload("res://ui/platform.gd")
const H = preload("res://test/helpers.gd")


static func run(t) -> void:
	await _formats(t)
	await _safe_area(t)
	_fit(t)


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


static func _outside(widgets: Array, area: Rect2) -> Array:
	var bad: Array = []
	for w in widgets:
		var r: Rect2 = Rect2(w.global_position, w.size)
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
