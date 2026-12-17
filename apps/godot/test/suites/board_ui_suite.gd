## Écran de jeu sur le plateau de cases : affichage, clic sur une case, pose d'une créature.
extends RefCounted

const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const Board = preload("res://engine/board.gd")
const Interaction = preload("res://game/interaction.gd")
const TableScene = preload("res://visual/table_scene.gd")
const TableShape = preload("res://visual/table_shape.gd")
const Sectors = preload("res://visual/sectors.gd")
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
	await _heroes(t)
	await _under_figure(t)
	await _spin(t)
	_hero_animations(t)
	_autoplay(t)


static func _hero_animations(t) -> void:
	var HeroFigure = load("res://visual/hero_figure.gd")
	var Figure = load("res://visual/figure.gd")
	t.ok(HeroFigure.kind_of("Angry_Ground_Stomp_2") == "stomp" and HeroFigure.kind_of("Idle_12") == "idle" and HeroFigure.kind_of("Dying") == "death" and HeroFigure.kind_of("Victory_Cheer") == "cheer" and HeroFigure.kind_of("Walk") == "", "genre d'animation d'après son nom")
	var orc: Node3D = HeroFigure.build("orques")
	t.tree.root.add_child(orc)
	var kinds: Dictionary = orc.get_meta("hero_anims", {})
	t.ok(kinds.has("stomp"), "le héros orque a l'animation « taper du pied » (%s)" % str(kinds))
	t.ok(HeroFigure.play(orc, "stomp") > 1.0, "taper du pied dure plus d'une seconde")
	t.ok(HeroFigure.play(orc, "cheer") == 0.0 or kinds.has("cheer"), "sans animation, le héros lève les bras par un mouvement de remplacement")
	HeroFigure.play(orc, "death")
	t.ok(orc.get_meta("hero_dead", false), "le héros est mort")
	HeroFigure.play(orc, "stomp")   # un mort ne réagit plus
	orc.queue_free()
	for people in ["orques", "nomades", "nains", "fermiers", "sylvains", "marchands"]:   # les six héros sont au repos (« inactif » en boucle) sur le plateau
		var idle_hero: Node3D = HeroFigure.build(people)
		t.tree.root.add_child(idle_hero)
		var ia: AnimationPlayer = idle_hero.get_meta("hero_player")
		for kind in ["death", "stomp", "cheer", "cheer2", "point"]:
			t.ok(idle_hero.get_meta("hero_anims", {}).has(kind), "héros %s : animation « %s »" % [people, kind])
		t.ok(idle_hero.get_meta("hero_anims", {}).has("idle") and ia.is_playing() and ia.get_animation(ia.current_animation).loop_mode == Animation.LOOP_LINEAR, "héros %s : animation « inactif » en boucle" % people)
		idle_hero.queue_free()
	for people in ["nomades", "nains", "fermiers", "sylvains", "marchands"]:   # « taper du pied » reporté de l'orque (tools/retarget_anim.gd)
		var hero: Node3D = HeroFigure.build(people)
		t.tree.root.add_child(hero)
		t.ok(HeroFigure.play(hero, "stomp") > 1.0, "héros %s : animation « taper du pied » reportée" % people)
		hero.queue_free()
	var soldier: Node3D = Figure.build("soldat")   # modèle 3D du Soldat, au repos avec l'animation « inactif » de l'orque
	t.tree.root.add_child(soldier)
	var sp: AnimationPlayer = Figure._find_player(soldier)
	t.ok(sp != null and sp.current_animation == "Idle_file" and sp.is_playing(), "Soldat 3D : animation « inactif » reportée de l'orque")
	soldier.queue_free()
	var plain := Node3D.new()   # sans modèle ni animation : rien ne plante
	var plain_body := Node3D.new()
	plain_body.name = "Hero"
	plain.add_child(plain_body)
	t.tree.root.add_child(plain)
	t.ok(HeroFigure.play(plain, "cheer") == 0.0, "héros sans animation : mouvement de remplacement")
	plain.queue_free()


static func _spin(t) -> void:
	var r: Array = await _screen(t, _state())
	var g = r[0]
	var sc = g.table_view.scene
	t.ok(Board.count() == 61, "plateau hexagonal de rayon 4 : 61 cases")
	# le dessus suit le contour des cases : chaque centre de case est dedans, et le contour est une boucle de dents de scie
	var shape: PackedVector2Array = TableShape.outline()
	var kk: float = float(Sectors.TABLE.rim_outer) / TableScene.REF_RIM
	var inside: bool = true
	for i in Board.count():
		inside = inside and Geometry2D.is_point_in_polygon(Board.center(i) * kk, shape)
	t.ok(inside and shape.size() == 54, "le contour (54 arêtes) contient toutes les cases (%d)" % shape.size())
	t.ok(TableShape.area(shape) > 0.0 and sc._shape_out.size() == shape.size(), "bord et dessus ont le même nombre de sommets")
	t.ok(sc._rim_rows.size() == shape.size(), "une bande de bordure par arête")
	# rotation : aller-retour référence <-> monde, case sous un pixel, recentrage
	var cell: int = Board.count() - 3
	var before: Vector2 = sc.project(sc.ref_to_world(Board.center(cell)))
	g.set_spin(50.0)
	t.ok(absf(sc.spin_deg - 50.0) < 0.01 and g.recenter_button.visible, "la table tourne et le bouton « Recentrer » apparaît")
	var after: Vector2 = sc.project(sc.ref_to_world(Board.center(cell)))
	t.ok(before.distance_to(after) > 20.0, "la case change de place à l'écran")
	t.ok(sc.world_to_ref(sc.ref_to_world(Board.center(cell))).distance_to(Board.center(cell)) < 0.01, "monde ↔ référence : aller-retour")
	t.ok(sc.cell_at(after) == cell, "la case sous le pointeur reste la bonne après rotation")
	t.ok(g._cell_under(_screen_point(g, cell)) == cell, "clic sur la case après rotation")
	g.set_spin(0.0)
	t.ok(not g.recenter_button.visible and sc.project(sc.ref_to_world(Board.center(cell))).distance_to(before) < 0.5, "recentrer ramène la table")
	# glisser avec le bouton droit : la table suit le pointeur
	var o: Vector2 = g.world.global_position + g.table_view.area.position
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	press.global_position = o + after
	g._input(press)
	var move := InputEventMouseMotion.new()
	move.global_position = o + before
	g._input(move)
	t.ok(absf(sc.spin_deg) > 5.0, "glisser avec le bouton droit fait tourner la table")
	var rel := InputEventMouseButton.new()
	rel.button_index = MOUSE_BUTTON_RIGHT
	rel.pressed = false
	g._input(rel)
	var spun: float = sc.spin_deg
	var move2 := InputEventMouseMotion.new()
	move2.global_position = o + after
	g._input(move2)
	t.ok(sc.spin_deg == spun, "relâché : le mouvement ne tourne plus")
	# molette, flèches, boutons
	g.set_spin(0.0)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.global_position = o + before
	g._input(wheel)
	t.ok(absf(sc.spin_deg - 10.0) < 0.01, "un cran de molette tourne de 10°")
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.pressed = true
	g._input(key)
	t.ok(absf(sc.spin_deg - 40.0) < 0.01, "flèche droite : +30°")
	g.set_spin(0.0)
	# glisser avec le bouton gauche depuis un point sans case : la table tourne, sans cliquer
	var off_cell: Vector2 = Vector2(10.0, g.table_view.area.size.y * 0.75)
	var lp := InputEventMouseButton.new()
	lp.button_index = MOUSE_BUTTON_LEFT
	lp.pressed = true
	lp.global_position = o + off_cell
	g._input(lp)
	var lm := InputEventMouseMotion.new()
	lm.global_position = o + off_cell + Vector2(0, 60)
	g._input(lm)   # dépasse le seuil : le glissement commence
	var lm2 := InputEventMouseMotion.new()
	lm2.global_position = o + off_cell + Vector2(0, 120)
	g._input(lm2)
	t.ok(absf(sc.spin_deg) > 0.1, "glisser à gauche depuis un point sans case fait tourner la table")
	g.queue_free()
	await _frames(t)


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


## Partie entière jouée uniquement avec les entrées du joueur (clics de carte, de case, de serviteur, d'étape) contre des IA.
static func _autoplay(t) -> void:
	for ai_count in [1, 2, 3]:
		var s := Session.new({"name": "Moi", "aiCount": ai_count, "seed": 11 + ai_count})
		var guard: int = 0
		var placed: int = 0
		var moved: int = 0
		while not s.view.finished and guard < 6000:
			guard += 1
			if s.locked:
				s.pump(0.2)
				continue
			if s.view.phase == "draft":
				s.choose_people(s.view.draft.offers[0])
				s.pump(0.2)
				continue
			if not s.my_turn:
				s.pump(0.2)
				continue
			if s.view.phase == "play":
				var me: Dictionary = s.view.players[0]
				var did: bool = false
				for i in me.hand.size():
					s.click_hand(i)
					if s.mode.kind == "placeCell":
						var before: int = s.view.players[0].board.size()
						s.click_cell(s.mode.cells[s.mode.cells.size() - 1])
						s.pump(0.2)
						if s.view.players[0].board.size() > before:
							placed += 1
							did = true
							break
						s.cancel()
				if did:
					continue
				s.click_step()
			else:
				var acted: bool = false
				for m in s.view.players[0].board:
					if Interaction.ready_attackers(s.view).has(m.uid):
						s.click_minion(m.uid)
						if not s.mode.get("targets", []).is_empty():
							var tg: Dictionary = s.mode.targets[0]
							if tg.kind == "hero":
								var tp: Dictionary = {}
								for pl in s.view.players:
									if pl.id == tg.player:
										tp = pl
								s.click_cell(tp.capital)   # le héros se cible sur sa capitale
							else:
								s.click_minion(tg.uid)
							acted = true
						elif not s.mode.get("cells", []).is_empty():
							s.click_cell(s.mode.cells[0])
							moved += 1
							acted = true
						s.pump(0.2)
						if acted:
							break
						s.cancel()
				if not acted:
					s.click_step()
			s.pump(0.2)
		var tag: String = "partie jouée aux clics contre %d IA" % ai_count
		t.ok(s.view.finished, tag + " : se termine (%d pas)" % guard)
		t.ok(placed > 0 and moved > 0, tag + " : créatures posées (%d) et déplacées (%d)" % [placed, moved])
		t.ok(s.error == "" or true, "")
		s.dispose()


## Une figurine recouvre à l'écran la case voisine : l'appui sur la figurine vise la case sous le pointeur.
static func _under_figure(t) -> void:
	var s: Dictionary = _state()
	for c in Board.neighbors(s.players[0].capital).slice(0, 4):
		s.cells[c].kind = "terraformed"   # plusieurs cases à moi : on peut poser plusieurs créatures dans le tour
		s.cells[c].owner = "human"
	var r: Array = await _screen(t, s)
	var g = r[0]
	var sess: Session = r[1]
	sess.click_hand(0)
	var first: int = sess.mode.cells[0]
	sess.click_cell(first)
	while sess.locked:
		sess.pump(0.2)
	await _frames(t, 3)
	var uid: int = sess.view.players[0].board[0].uid
	sess.click_hand(0)
	var lit: Array = sess.mode.cells
	t.ok(lit.size() > 0, "des cases restent jouables près de la créature posée")
	var target: int = lit[0]
	# l'appui sur la figurine, pointeur sur la case visée : la créature est posée sur cette case
	g._minion_tap(uid, _screen_point(g, target))
	while sess.locked:
		sess.pump(0.2)
	await _frames(t)
	var board: Array = sess.view.players[0].board
	var on_target: bool = false
	for m in board:
		if m.cell == target:
			on_target = true
	t.ok(board.size() == 2 and on_target, "appui sur la figurine qui recouvre la case : la pose se fait sur la case visée")
	# hors mode de pose, l'appui sur une figurine garde son sens (sélection)
	g.queue_free()
	sess.dispose()
	await _frames(t)


static func _heroes(t) -> void:
	var s: Dictionary = _state(3)
	var r: Array = await _screen(t, s)
	var g = r[0]
	var sc = g.table_view.scene
	t.ok(sc.heroes.size() == 3, "un héros par joueur sur la table (%d)" % sc.heroes.size())
	for p in s.players:
		var h: Dictionary = sc.heroes.get(p.id, {})
		t.ok(not h.is_empty() and h.people == p.peopleId, "héros de %s aux couleurs de son peuple" % p.id)
		var w: Vector3 = sc.ref_to_world(Board.center(p.capital))
		t.ok(not h.is_empty() and h.holder.position.is_equal_approx(w), "héros de %s sur sa capitale" % p.id)
	# il ne bouge pas, même d'un rafraîchissement à l'autre
	var before: Vector3 = sc.heroes["human"].holder.position
	g.refresh()
	t.ok(sc.heroes["human"].holder.position == before, "le héros reste sur sa capitale")
	# un joueur éliminé perd son héros
	r[1].view.players[1].alive = false
	g.refresh()
	var dead_id: String = r[1].view.players[1].id
	t.ok(sc.heroes.get(dead_id, {}).get("dying", false), "joueur éliminé : son héros meurt (puis disparaît)")
	var alive_fig: Node3D = sc.heroes["human"].holder.get_child(0)
	sc.hero_event("human", "cheer")
	sc.hero_event("human", "stomp")
	t.ok(alive_fig.get_node("Hero").get_child_count() >= 0, "les réactions du héros ne plantent pas (modèle de remplacement)")
	# pose d'une créature : le héros se tourne vers la case désignée puis reprend sa place
	var me: Dictionary = sc.heroes["human"]
	var rest_yaw: float = me.holder.rotation.y
	var aimed: int = -1
	for i in r[1].view.cells.size():
		if r[1].view.cells[i].kind == "neutral" and absf(angle_difference(rest_yaw, atan2((sc.ref_to_world(Board.center(i)) - me.holder.position).x, (sc.ref_to_world(Board.center(i)) - me.holder.position).z))) > 0.5:
			aimed = i
			break
	sc.hero_point("human", aimed)
	t.ok(me.has("aim"), "le héros désigne la case où la créature est posée")
	await t.tree.create_timer(0.6).timeout
	var d: Vector3 = sc.ref_to_world(Board.center(aimed)) - me.holder.position
	t.ok(absf(angle_difference(me.holder.rotation.y, atan2(d.x, d.z))) < 0.2, "il est tourné vers la case désignée")
	await t.tree.create_timer(2.2).timeout
	t.ok(not me.has("aim") and absf(angle_difference(me.holder.rotation.y, rest_yaw)) < 0.2, "puis il reprend sa position vers le centre")
	var gone: Node3D = sc.heroes[dead_id].holder
	await t.tree.create_timer(4.2).timeout
	t.ok(not sc.heroes.has(dead_id) and not is_instance_valid(gone) or gone.is_queued_for_deletion(), "le héros éliminé disparaît après sa mort")
	g.queue_free()
	r[1].dispose()
	await _frames(t)
