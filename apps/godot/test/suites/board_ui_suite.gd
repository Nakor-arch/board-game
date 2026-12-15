## Écran de jeu sur le plateau de cases : affichage, clic sur une case, pose d'une créature.
extends RefCounted

const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const Board = preload("res://engine/board.gd")
const TableScene = preload("res://visual/table_scene.gd")
const H = preload("res://test/helpers.gd")


static func _frames(t, n: int = 2) -> void:
	for i in n:
		await t.tree.process_frame


static func _state(n: int = 2) -> Dictionary:
	var s: Dictionary = H.mk_state(n, ["sylvains", "orques", "nains", "marchands"].slice(0, n))
	s.phase = "play"
	s.current = 0
	s.players[0].mana = 10
	s.players[0].maxMana = 10
	s.players[0].hand = ["soldat", "soldat", "eclair"]
	return s


static func _screen(t, st: Dictionary) -> Array:
	var sess := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	t.tree.root.add_child(g)
	g.bind(sess)
	await _frames(t)
	return [g, sess]


## Pixel (repère de l'écran de jeu) du centre d'une case.
static func _screen_point(g, cell: int) -> Vector2:
	var sc = g.table_view.scene
	var in_scene: Vector2 = sc.project(sc.ref_to_world(Board.center(cell)))
	var global_point: Vector2 = in_scene + g.world.global_position + g.table_view.area.position
	return g.get_global_transform().affine_inverse() * global_point


static func _click_at(g, p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = p
	g._gui_input(e)


static func run(t) -> void:
	await _cells(t)
	await _place_by_click(t)
	await _four_players(t)
	await _stats(t)


static func _cells(t) -> void:
	var s: Dictionary = _state()
	var r: Array = await _screen(t, s)
	var g = r[0]
	var sess: Session = r[1]
	var items: Array = g._cell_items(sess.view, sess.mode)
	t.ok(items.size() == Board.count(), "une entrée d'affichage par case")
	var cap: int = s.players[0].capital
	t.ok(items[cap].kind == "capital" and items[cap].people == "sylvains", "ma capitale aux couleurs de mon peuple")
	t.ok(items[s.players[1].capital].people == "orques", "la capitale adverse aussi")
	t.ok(g.table_view.scene._cells_ready, "la table reçoit les cases")
	# la case d'un point : aller-retour pixel <-> case
	var ok: int = 0
	for i in [0, 5, 20, Board.count() - 1]:
		if g._cell_under(_screen_point(g, i)) == i:
			ok += 1
	t.ok(ok == 4, "le clic retrouve la case dessinée (%d/4)" % ok)
	t.ok(g._cell_under(Vector2(-500, -500)) == -1, "hors de la table : aucune case")
	g.queue_free()
	sess.dispose()
	await _frames(t)


static func _place_by_click(t) -> void:
	var s: Dictionary = _state()
	var r: Array = await _screen(t, s)
	var g = r[0]
	var sess: Session = r[1]
	sess.click_hand(0)
	await _frames(t)
	var items: Array = g._cell_items(sess.view, sess.mode)
	var lit: Array = []
	for i in items.size():
		if items[i].hl == "place":
			lit.append(i)
	t.ok(lit == sess.mode.cells and lit.size() > 0, "les cases de pose sont en surbrillance")
	_click_at(g, _screen_point(g, lit[0]))
	sess.pump(0.1)
	await _frames(t)
	t.ok(sess.view.players[0].board.size() == 1 and sess.view.players[0].board[0].cell == lit[0], "clic sur la case : la créature est posée")
	t.ok(g.my_board.get_child_count() == 1, "son nœud existe")
	var node = g.my_board.get_child(0)
	var foot: Vector2 = g.table_view.scene.project(g.table_view.scene.ref_to_world(Board.center(lit[0])))
	t.ok(absf(node.global_position.y - g.world.global_position.y - g.table_view.area.position.y) < foot.y + 100.0, "son nœud est près de sa case")
	g.queue_free()
	sess.dispose()
	await _frames(t)


static func _four_players(t) -> void:
	for n in [3, 4]:
		var r: Array = await _screen(t, _state(n))
		var g = r[0]
		t.ok(g.table_view.scene._cells_ready, "%d joueurs : cases affichées" % n)
		g.queue_free()
		r[1].dispose()
		await _frames(t)


static func _stats(t) -> void:
	var s: Dictionary = _state()
	var r: Array = await _screen(t, s)
	var g = r[0]
	var Stats = load("res://game/stats.gd")
	t.ok(Stats.line(r[1].view, r[1].view.players[0]) == "1 case · palier 0 · nourriture 0/10", "ligne de chiffres : " + Stats.line(r[1].view, r[1].view.players[0]))
	t.ok(g.my_deck.text.contains("nourriture 0/10"), "mon bandeau affiche territoire, palier et nourriture")
	g.queue_free()
	r[1].dispose()
	await _frames(t)
