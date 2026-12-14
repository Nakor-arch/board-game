## Mise en page de la table : table entière visible, serviteurs posés dans le secteur de leur joueur,
## avatars, mains et commandes en dehors de la table ; les secteurs d'un joueur éliminé passent au vainqueur.
extends RefCounted

const Sectors = preload("res://visual/sectors.gd")
const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const H = preload("res://test/helpers.gd")
const Territory = preload("res://visual/territory.gd")
const TableScene = preload("res://visual/table_scene.gd")

const PEOPLES := ["sylvains", "orques", "nains", "marchands"]


static func _state(n: int, per_board: int) -> Dictionary:
	var s: Dictionary = H.mk_state(n, PEOPLES.slice(0, n))
	s.phase = "play"
	s.round = 4
	var ids: Array = ["soldat", "sentinelle", "recrue", "cavalier", "geant"]
	for i in n:
		var p: Dictionary = s.players[i]
		p.mana = 6
		p.maxMana = 6
		p.board = []
		for k in per_board:
			p.board.append(H.mk(100 + i * 10 + k, ids[k % ids.size()]))
	s.players[0].hand = ["soldat", "eclair", "renfort", "sentinelle", "cavalier", "floraison", "recrue"]
	return s


static func _screen(t, st: Dictionary, size: Vector2i = Vector2i(1280, 720)) -> Array:
	var holder := Control.new()
	holder.size = Vector2(size)
	t.tree.root.add_child(holder)
	var sess := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	holder.add_child(g)
	g.bind(sess)
	for _i in 4:
		await t.tree.process_frame
	return [g, sess, holder]


## Angle (degrés, 0° = haut, sens horaire) d'un point vu depuis le centre.
static func _angle(p: Vector2, c: Vector2) -> float:
	var d: Vector2 = p - c
	return fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)


static func _in_wedge(a: float, sec: Dictionary) -> bool:
	return fposmod(a - float(sec.start), 360.0) <= float(sec.width)


static func _dist_to_rect(p: Vector2, r: Rect2) -> float:
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return p.distance_to(q)


static func run(t) -> void:
	_pure(t)
	_territory(t)
	_scene_math(t)
	await _figures(t)
	await _conquest(t)
	await _conquest_render(t)
	for n in [2, 3, 4]:
		await _layout(t, n)


static func _pure(t) -> void:
	var half: float = Sectors.surface_half()
	var grid: Array = Sectors.grid()
	t.ok(grid.size() >= 40 and grid.size() <= 90, "grille hexagonale : %d cases sur le dessus" % grid.size())
	var inside := true
	for c in grid:
		inside = inside and absf(c.x) + Sectors.HEX_W / 2.0 <= half + 0.1 and absf(c.y) + Sectors.HEX_W / sqrt(3.0) <= half + 0.1
	t.ok(inside, "grille : toutes les cases sont entièrement sur le dessus carré")
	var spaced := true
	for c in grid:   # chaque case a ses six voisines à la largeur d'une case (celles qui existent)
		for d in [Vector2(Sectors.HEX_W, 0), Vector2(Sectors.HEX_W / 2.0, Sectors.HEX_ROW)]:
			var want: Vector2 = c + d
			if grid.any(func(o: Vector2) -> bool: return o.distance_to(want) < 0.01) == false and absf(want.x) + Sectors.HEX_W / 2.0 <= half and absf(want.y) + 35.0 <= half:
				spaced = false
	t.ok(spaced, "grille : cases jointives (pavage hexagonal régulier)")
	for n in [2, 3, 4]:
		var taken := {}
		for sec in Sectors.for_players(n):
			var cs: Array = Sectors.cells(sec.pos, n)
			t.ok(cs.size() >= 5, "%d joueurs %s : au moins 5 cases (%d)" % [n, sec.pos, cs.size()])
			t.ok(Sectors.slots(sec.pos, n, 5).size() == 5 and Sectors.slots(sec.pos, n, 0).is_empty(), "%d joueurs %s : slots = premières cases" % [n, sec.pos])
			var all_in := true
			for c in cs:
				all_in = all_in and _in_wedge(fposmod(rad_to_deg(atan2(c.x, -c.y)), 360.0), sec)
				var key: String = "%.1f,%.1f" % [c.x, c.y]
				t.ok(not taken.has(key), "%d joueurs : la case %s n'est qu'à un joueur" % [n, key])
				taken[key] = sec.pos
			t.ok(all_in, "%d joueurs %s : cases dans son secteur" % [n, sec.pos])


static func _layout(t, n: int) -> void:
	var st: Dictionary = _state(n, 5)
	st.phase = "combat"
	var r: Array = await _screen(t, st)
	var g = r[0]
	var tv = g.table_view
	var sc = tv.scene
	var zone: Rect2 = Rect2(Vector2.ZERO, tv.area.size)
	var box: Rect2 = sc.rim_box
	t.ok(zone.encloses(box) and box.size.x >= 700.0, "%d joueurs : la table est entièrement dans sa zone et large (%s)" % [n, str(box)])
	t.ok(box.size.x / box.size.y > 1.6, "%d joueurs : la table est vue de côté (carré en perspective %s)" % [n, str(box.size)])
	# la main et les commandes sont sous la table
	var hand: Rect2 = g.hand_box.get_global_rect()
	t.ok(hand.position.y >= tv.area.end.y - 1.0 + g.world.global_position.y, "%d joueurs : la main est sous la zone de la table" % n)
	var secs: Array = Sectors.for_players(n)
	var pos_of: Dictionary = {"human": "mine"}
	var opp: Array = GameScreen.positions_for(n - 1)
	for i in opp.size():
		pos_of["ai%d" % i] = opp[i]
	var surface: float = sc.RIM_W * 900.0 / 978.0   # demi-côté du dessus
	var origin: Vector2 = tv.area.position + g.world.global_position
	var rects: Array = []
	for p in g.session.view.players:
		var sec: Dictionary = {}
		for s in secs:
			if s.pos == pos_of[p.id]:
				sec = s
		var cells_used := {}
		for m in p.board:
			var node = g.minion_node(m.uid)
			var vr: Rect2 = node.get_global_transform() * Rect2(Vector2.ZERO, node.size)
			var local := Rect2(vr.position - origin, vr.size)
			rects.append([local, m.uid])
			t.ok(zone.encloses(local), "%d joueurs : serviteur %d dans la zone de la table %s" % [n, m.uid, str(local)])
			var foot: Vector2 = Vector2(local.get_center().x, local.position.y + node.FOOT * node.scale.y)
			var w: Vector3 = sc.plane_point(foot)
			t.ok(absf(w.x) <= surface and absf(w.z) <= surface, "%d joueurs : serviteur %d posé sur le dessus de la table" % [n, m.uid])
			t.ok(_in_wedge(fposmod(rad_to_deg(atan2(w.x, -w.z)), 360.0), sec), "%d joueurs : serviteur %d dans le secteur de %s" % [n, m.uid, p.id])
			var cell: Vector2 = Sectors.slots(pos_of[p.id], n, 5).filter(func(c: Vector2) -> bool: return (sc.ref_to_world(c) - w).length() < 8.0)[0] if not Sectors.slots(pos_of[p.id], n, 5).filter(func(c: Vector2) -> bool: return (sc.ref_to_world(c) - w).length() < 8.0).is_empty() else Vector2(-999, -999)
			cells_used["%.0f,%.0f" % [cell.x, cell.y]] = true
			t.ok(cell.x > -900, "%d joueurs : serviteur %d au centre d'une case de son joueur" % [n, m.uid])
			t.ok(node.rest_scale.x > 0.3 and node.rest_scale.x < 2.5, "%d joueurs : échelle de perspective du serviteur %d (%.2f)" % [n, m.uid, node.rest_scale.x])
		t.ok(cells_used.size() == p.board.size(), "%d joueurs : chaque serviteur de %s sur sa propre case (%d)" % [n, p.id, cells_used.size()])
	# les figurines sont sur des cases différentes : leurs pieds sont distincts à l'écran (les nœuds se recouvrent : vue de côté)
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			var fi: Vector2 = Vector2(rects[i][0].get_center().x, rects[i][0].end.y)
			var fj: Vector2 = Vector2(rects[j][0].get_center().x, rects[j][0].end.y)
			t.ok(fi.distance_to(fj) > 12.0, "%d joueurs : serviteurs %d et %d sur des cases distinctes (%.0f px)" % [n, rects[i][1], rects[j][1], fi.distance_to(fj)])
	# avatars autour de la table
	for pos in opp:
		var seat: Rect2 = g.zones[pos].seat.get_global_rect()
		var local := Rect2(seat.position - origin, seat.size)
		t.ok(zone.encloses(local), "%d joueurs : avatar %s dans la zone %s" % [n, pos, str(local)])
		for e in rects:
			t.ok(not local.intersects(e[0]), "%d joueurs : avatar %s ne couvre pas le serviteur %d" % [n, pos, e[1]])
	# ordre d'affichage : le fond d'abord (les plus proches recouvrent)
	for board in [g.my_board] + g.zones.values().map(func(z): return z.board):
		var last: float = -INF
		for c in board.get_children():
			if c.has_meta("sync_key"):
				var y: float = (c.get_global_transform() * Rect2(Vector2.ZERO, c.size)).end.y
				t.ok(y >= last - 0.001, "%d joueurs : les serviteurs du fond sont dessinés d'abord" % n)
				last = y
	r[1].dispose()
	r[2].queue_free()
	await t.tree.process_frame


## Projection écran ↔ table, sans rendu : le centre tombe où on le demande, la table paraît ronde, les allers-retours sont exacts.
static func _scene_math(t) -> void:
	var sc = TableScene.new()
	var vs := Vector2(1280, 560)
	var target := Rect2(130, 72, 1020, 488)
	sc.set_view(vs, target)
	t.ok(target.grow(1.0).encloses(sc.rim_box), "la table tient dans la zone demandée (%s dans %s)" % [str(sc.rim_box), str(target)])
	t.ok(absf(sc.rim_box.get_center().x - target.get_center().x) < 2.0, "la table est centrée")
	t.ok(sc.project(Vector3.ZERO).distance_to(sc.rim_box.get_center()) < sc.rim_box.size.y / 2.0, "le centre de la table est dans son emprise")
	for px in [Vector2(100, 50), Vector2(900, 480), Vector2(640, 20), Vector2(1200, 540)]:
		t.ok(sc.project(sc.plane_point(px)).distance_to(px) < 0.01, "aller-retour exact au pixel %s" % px)
	# vue de côté : le bord est une ellipse (plus large que haute), et le fond est plus petit que le devant
	t.ok(sc.rim_box.size.x / sc.rim_box.size.y > 1.6, "la table est vue de côté")
	var far: float = sc.screen_scale_at(Vector3(0, 0, -sc.RIM_W))
	var near: float = sc.screen_scale_at(Vector3(0, 0, sc.RIM_W))
	t.ok(far < near * 0.85, "perspective : le fond est plus petit que le devant (%.3f < %.3f)" % [far, near])
	t.ok(sc.project(Vector3(0, 0, -sc.RIM_W)).y < sc.project(Vector3(0, 0, sc.RIM_W)).y, "le joueur d'en face est en haut")
	# conversion de la mise en page de référence : le bord de référence est celui du monde
	t.ok(absf(sc.ref_to_world(Vector2(sc.REF_RIM, 0)).x - sc.RIM_W) < 1e-6, "référence → monde : rayon du bord")
	sc.free()


## Les figurines suivent les serviteurs : une par serviteur, au pied de son emplacement, avec l'anneau de son état.
static func _figures(t) -> void:
	var st: Dictionary = _state(3, 3)
	st.phase = "combat"
	var r: Array = await _screen(t, st)
	var g = r[0]
	var sc = g.table_view.scene
	t.ok(sc.figures.size() == 9, "une figurine par serviteur (%d)" % sc.figures.size())
	for _i in 3:
		await t.tree.process_frame
	var m = g.minion_node(100)
	var f: Dictionary = sc.figures[100]
	var back: Vector2 = sc.project(f.holder.position)
	var vr: Rect2 = m.get_global_transform() * Rect2(Vector2.ZERO, m.size)
	var want: Vector2 = Vector2(vr.get_center().x, vr.position.y + m.FOOT * m.scale.y) - g.world.global_position - g.table_view.area.position
	t.ok(back.distance_to(want) < 1.0, "la figurine est posée au pied de son emplacement (%s ≈ %s)" % [back, want])
	var hp: Vector3 = f.holder.position
	var face: Vector3 = Basis(Vector3.UP, f.figure.rotation.y) * Vector3(0, 0, 1)
	t.ok(Vector2(face.x, face.z).dot(-Vector2(hp.x, hp.z).normalized()) > 0.999, "la figurine regarde le centre de la table")
	t.ok(f.ring_kind == "ready" and f.ring.visible, "mon serviteur prêt : anneau vert")
	t.ok(sc.figures[110].ring_kind == "" and not sc.figures[110].ring.visible, "serviteur adverse : pas d'anneau")
	r[1].click_minion(100)
	await t.tree.process_frame
	t.ok(sc.figures[100].ring_kind == "selected", "attaquant sélectionné : anneau jaune")
	# un serviteur qui meurt : sa figurine disparaît
	g.session.view.players[1].board.pop_front()
	g.refresh()
	await t.tree.process_frame
	await t.tree.process_frame
	t.ok(not sc.figures.has(110), "serviteur disparu : sa figurine n'est plus suivie")
	# redimensionnement : les figurines se replacent avec la table
	r[1].dispose()
	r[0].queue_free()
	await t.tree.process_frame


static func _pl(id: String, alive: bool = true) -> Dictionary:
	return {"id": id, "alive": alive}


static func _territory(t) -> void:
	var all: Array = [_pl("a"), _pl("b"), _pl("c")]
	var o: Dictionary = Territory.initial(all)
	t.eq(o, {"a": "a", "b": "b", "c": "c"}, "départ : chacun tient son secteur")
	var o2: Dictionary = Territory.after_action(o, all, [_pl("a"), _pl("b", false), _pl("c")], "a")
	t.eq(o2, {"a": "a", "b": "a", "c": "c"}, "b éliminé par a : a prend le secteur de b")
	# a est éliminé à son tour par c : c prend ses deux secteurs
	var o3: Dictionary = Territory.after_action(o2, [_pl("a"), _pl("b", false), _pl("c")], [_pl("a", false), _pl("b", false), _pl("c")], "c")
	t.eq(o3, {"a": "c", "b": "c", "c": "c"}, "a (qui tenait b) éliminé par c : c prend tout")
	t.eq(o, {"a": "a", "b": "b", "c": "c"}, "l'entrée n'est pas modifiée")
	# sans auteur connu, ou auteur lui-même éliminé : secteur vacant
	t.eq(Territory.after_action(o, all, [_pl("a"), _pl("b", false), _pl("c")], null).b, "", "sans auteur : vacant")
	t.eq(Territory.after_action(o, all, [_pl("a", false), _pl("b", false), _pl("c")], "a").a, "", "l'auteur éliminé en même temps ne prend rien")
	# deux éliminations dans la même action
	var o4: Dictionary = Territory.after_action(o, all, [_pl("a"), _pl("b", false), _pl("c", false)], "a")
	t.eq(o4, {"a": "a", "b": "a", "c": "a"}, "deux éliminations : tout à l'auteur")
	# pas d'élimination : rien ne change
	t.eq(Territory.after_action(o, all, all, "a"), o, "aucune élimination : inchangé")
	# partie reprise avec un joueur déjà éliminé
	t.eq(Territory.initial([_pl("a"), _pl("b", false)]), {"a": "a", "b": ""}, "départ avec un éliminé : vacant")


static func _conquest(t) -> void:
	var st: Dictionary = _state(3, 2)
	st.phase = "combat"
	st.players[1].hp = 1   # ai0 va tomber sous les coups de « human »
	st.players[1].board = []   # sans Provocation pour le protéger
	var sess := Session.new({}, Controller.new(st, "human"))
	t.eq(sess.sector_owner, {"human": "human", "ai0": "ai0", "ai1": "ai1"}, "session : au départ, chacun son secteur")
	sess.click_minion(100)
	sess.click_hero("ai0")
	var guard: int = 0
	while sess.locked and guard < 40:
		sess.pump(0.3)
		guard += 1
	t.ok(not sess.view.players[1].alive, "ai0 est éliminé")
	t.eq(sess.sector_owner, {"human": "human", "ai0": "human", "ai1": "ai1"}, "session : « human » hérite du secteur de ai0")
	sess.dispose()


static func _conquest_render(t) -> void:
	var st: Dictionary = _state(3, 2)
	st.phase = "combat"
	st.players[1].hp = 1
	st.players[1].board = []
	var r: Array = await _screen(t, st)
	var g = r[0]
	var sess = r[1]
	var tv = g.table_view
	# 3 joueurs : moi en bas ("mine"), ai0 à gauche, ai1 à droite
	t.ok(tv.sector_nodes.left.people == PEOPLES[1] and tv.sector_nodes.right.people == PEOPLES[2], "avant : chaque secteur a la couleur de son peuple")
	sess.click_minion(100)
	sess.click_hero("ai0")
	var guard: int = 0
	while sess.locked and guard < 40:
		sess.pump(0.3)
		guard += 1
	for _i in 3:
		await t.tree.process_frame
	t.ok(not sess.view.players[1].alive, "ai0 est éliminé")
	t.ok(tv.sector_nodes.left.people == PEOPLES[0], "le secteur d'ai0 prend la couleur du peuple du vainqueur")
	t.ok(tv.sector_nodes.mine.people == PEOPLES[0] and tv.sector_nodes.right.people == PEOPLES[2], "les autres secteurs ne changent pas")
	t.ok(tv.sector_nodes.left.flash > 0.2, "éclat visible au changement de couleur")
	await t.tree.create_timer(1.4).timeout
	t.ok(tv.sector_nodes.left.flash < 0.01, "l'éclat retombe")
	# secteur vacant (propriétaire inconnu) : plus de teinte ni d'ambiance
	sess.sector_owner["ai1"] = ""
	g.refresh()
	t.ok(not tv.sector_nodes.has("right") and not tv.ambient_nodes.has("right"), "secteur vacant : plus de couleur")
	sess.dispose()
	r[2].queue_free()
	await t.tree.process_frame
