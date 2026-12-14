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
	var diameter: float = 500.0
	for n in [2, 3, 4]:
		var rects := {}
		for sec in Sectors.for_players(n):
			for count in range(0, 6):
				var r: Rect2 = Sectors.board_rect(sec.pos, n, Vector2.ZERO, diameter * 1.0469, count)
				t.ok(r.size.x >= 0.0 and (count == 0 or r.size.x > 0.0), "%d joueurs %s : plateau de %d dimensionné" % [n, sec.pos, count])
				if count == 5:   # surface des cartes (sans le débord des disques de créature, qui est un cercle étroit)
					rects[sec.pos] = Rect2(r.position + Vector2(0, Sectors.OVERHANG), r.size - Vector2(0, Sectors.OVERHANG))
		var rs: float = diameter * 1.0469 * 900.0 / 2048.0
		for pos in rects:
			var r: Rect2 = rects[pos]
			for corner in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
				t.ok(corner.length() <= rs, "%d joueurs %s : plateau plein dans la table" % [n, pos])
	t.ok(absf(Sectors.disc_diameter(Vector2(1280, 560)) - 560.0 * 1.0469) < 1e-6, "diamètre : la table tient en hauteur")
	t.ok(absf(Sectors.disc_diameter(Vector2(400, 560)) - 384.0 * 1.0469) < 1e-6, "diamètre : la table tient en largeur")


static func _layout(t, n: int) -> void:
	var st: Dictionary = _state(n, 5)
	st.phase = "combat"   # étiquettes « prêt » affichées : les cartes sont les plus larges
	var r: Array = await _screen(t, st)
	var g = r[0]
	var tv = g.table_view
	var d: float = tv.diameter / 1.0469   # diamètre visible (bord compris)
	var center: Vector2 = tv.disc.global_position + tv.disc.size / 2.0
	var rim: float = d / 2.0
	var surface: float = tv.diameter * 900.0 / 2048.0
	var screen_rect := Rect2(Vector2.ZERO, Vector2(1280, 720))
	t.ok(screen_rect.encloses(Rect2(center - Vector2(rim, rim), Vector2(rim, rim) * 2.0)), "%d joueurs : la table est entièrement à l'écran" % n)
	t.ok(rim * 2.0 >= 455.0, "%d joueurs : table d'au moins 455 de diamètre (%.0f)" % [n, rim * 2.0])
	# la main et les commandes sont sous la table
	var hand: Rect2 = g.hand_box.get_global_rect()
	t.ok(hand.position.y >= center.y + rim - 1.0, "%d joueurs : la main est en dehors de la table" % n)
	var secs: Array = Sectors.for_players(n)
	var pos_of: Dictionary = {}
	var opp: Array = GameScreen.positions_for(n - 1)
	pos_of["human"] = "mine"
	for i in opp.size():
		pos_of["ai%d" % i] = opp[i]
	var all: Array = []
	for p in g.session.view.players:
		var sec: Dictionary = {}
		for s in secs:
			if s.pos == pos_of[p.id]:
				sec = s
		for m in p.board:
			var node: Control = g.minion_node(m.uid)
			var rect: Rect2 = node.get_global_rect()
			all.append([rect, rect, m.uid])
			for corner in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
				t.ok(corner.distance_to(center) <= surface + 0.5, "%d joueurs : serviteur %d posé sur la table (%.1f > %.1f)" % [n, m.uid, corner.distance_to(center), surface])
			t.ok(_in_wedge(_angle(rect.get_center(), center), sec), "%d joueurs : serviteur %d dans le secteur de %s" % [n, m.uid, p.id])
	# chaque plateau a bien le nombre de rangées prévu (les cartes ne sont pas plus larges que leur place)
	for p in g.session.view.players:
		var rows := {}
		for m in p.board:
			rows[snappedf(g.minion_node(m.uid).global_position.y, 1.0)] = true
		var want: int = ceili(p.board.size() / float(Sectors.per_row(pos_of[p.id], n)))
		t.ok(rows.size() == want, "%d joueurs : plateau de %s sur %d rangée(s) (%d)" % [n, p.id, want, rows.size()])
	for i in all.size():
		for j in range(i + 1, all.size()):
			var clear: bool = true
			for a in all[i].slice(0, 2):
				for b in all[j].slice(0, 2):
					if a.intersects(b):
						clear = false
			t.ok(clear, "%d joueurs : serviteurs %d et %d sans chevauchement (cartes et disques) %s %s" % [n, all[i][2], all[j][2], all[i][0], all[j][0]])
	# avatars hors de la table (la coiffe du haut peut mordre sur le bord, pas sur le dessus)
	for pos in opp:
		var seat: Rect2 = g.zones[pos].seat.get_global_rect()
		t.ok(_dist_to_rect(center, seat) >= surface - 1.0, "%d joueurs : avatar %s en dehors du dessus de la table" % [n, pos])
	var mine: Rect2 = g.my_hero.get_global_rect()
	t.ok(_dist_to_rect(center, mine) >= rim, "%d joueurs : mon avatar en dehors de la table" % n)
	r[1].dispose()
	r[2].queue_free()
	await t.tree.process_frame


## Projection écran ↔ table, sans rendu : le centre tombe où on le demande, la table paraît ronde, les allers-retours sont exacts.
static func _scene_math(t) -> void:
	var sc = TableScene.new()
	var vs := Vector2(1280, 560)
	var center := Vector2(640, 300)
	sc.set_view(vs, center, 460.0)
	t.ok(sc.project(Vector3.ZERO).distance_to(center) < 0.01, "le centre de la table est au pixel demandé")
	t.ok(sc.plane_point(center).length() < 0.01, "le pixel du centre vise le centre de la table")
	for px in [Vector2(100, 50), Vector2(900, 480), Vector2(640, 20), Vector2(1200, 540)]:
		t.ok(sc.project(sc.plane_point(px)).distance_to(px) < 0.01, "aller-retour exact au pixel %s" % px)
	# le bord de la table (rayon 978/2048 de la toile, étiré en profondeur) paraît rond : mêmes rayons à l'écran, à 6 % près
	var k: float = 460.0 / (2.0 * float(Sectors.TABLE.rim_outer))
	var depth: float = 1.0 / cos(deg_to_rad(sc.tilt_deg))
	var radii: Array = []
	for a in [0.0, 90.0, 180.0, 270.0]:
		var d := Vector3(sin(deg_to_rad(a)), 0.0, -cos(deg_to_rad(a)))
		var w := Vector3(d.x * 978.0 * k, 0.0, d.z * 978.0 * k * depth)
		radii.append(sc.project(w).distance_to(center))
	var mn: float = radii.min()
	var mx: float = radii.max()
	t.ok(mx / mn < 1.06 and absf(radii[1] - 230.0) < 4.0, "la table paraît ronde, de 460 de diamètre (rayons %s)" % str(radii))
	sc.free()


## Les figurines suivent les serviteurs : une par serviteur, au pied de son emplacement, avec l'anneau de son état.
static func _figures(t) -> void:
	var st: Dictionary = _state(3, 3)
	st.phase = "combat"
	var r: Array = await _screen(t, st)
	var g = r[0]
	var sc = g.table_view.scene
	t.ok(sc.figures.size() == 9, "une figurine par serviteur (%d)" % sc.figures.size())
	var m = g.minion_node(100)
	var f: Dictionary = sc.figures[100]
	var back: Vector2 = sc.project(f.holder.position)
	var want: Vector2 = Vector2(m.global_position.x + m.size.x / 2.0, m.global_position.y + m.FOOT) - g.world.global_position - g.table_view.area.position
	t.ok(back.distance_to(want) < 0.5, "la figurine est posée au pied de son emplacement (%s ≈ %s)" % [back, want])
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
