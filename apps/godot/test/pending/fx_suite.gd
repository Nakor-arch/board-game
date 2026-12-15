## Animations de la lecture : élan, secousse, nombres flottants, matérialisation, nettoyage.
extends RefCounted

const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const Settings = preload("res://visual/settings.gd")
const H = preload("res://test/helpers.gd")


static func _state(phase: String = "combat") -> Dictionary:
	var s: Dictionary = H.mk_state(2, ["sylvains", "orques"])
	s.phase = phase
	for p in s.players:
		p.mana = 6
		p.maxMana = 6
	s.players[0].board = [H.mk(70, "soldat")]
	s.players[1].board = [H.mk(72, "soldat")]
	s.players[0].hand = ["eclair", "soldat"]
	return s


static func _screen(t, st: Dictionary) -> Array:
	var sess := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	t.tree.root.add_child(g)
	g.bind(sess)
	g.fx.speed = 20.0
	await t.tree.process_frame
	await t.tree.process_frame
	return [g, sess]


## Laisse passer `sim` secondes d'animation (durée réelle divisée par la vitesse).
static func _adv(t, fx, sim: float) -> void:
	await t.tree.create_timer(sim / fx.speed + 0.05).timeout


static func _done(t, r: Array) -> void:
	r[1].dispose()
	r[0].queue_free()
	await t.tree.process_frame


static func run(t) -> void:
	await _attack(t)
	await _cards(t)
	await _robustness(t)
	await _full_game(t)


static func _attack(t) -> void:
	var r: Array = await _screen(t, _state())
	var g = r[0]
	var s = r[1]
	var seen: Array = []
	s.frame_started.connect(func(f, _v): seen.append("started"))
	s.frame_shown.connect(func(f, _p, _v): seen.append("shown"))
	var node: Control = g.minion_node(70)
	var origin: Vector2 = node.global_position
	g.fx.speed = 2.0
	s.click_minion(70)
	s.click_minion(72)
	t.ok(seen == ["started"], "frame_started avant l'affichage de l'attaque : %s" % str(seen))
	await _adv(t, g.fx, 0.1)
	t.ok(node.global_position.distance_to(origin) > 20.0 and node.scale.x > node.rest_scale.x, "élan : la créature part vers sa cible")
	await _adv(t, g.fx, 0.5)
	g.fx.speed = 20.0
	s.pump(0.4)
	t.ok(seen == ["started", "shown"], "frame_shown après l'élan : %s" % str(seen))
	t.ok(g.fx.temps.size() >= 1, "nombres flottants créés")
	var texts: Array = g.fx.temps.map(func(l): return l.text)
	t.ok(texts.has("✖"), "mort : éclat (%s)" % str(texts))
	var moved: bool = false
	for i in 20:
		await t.tree.process_frame
		moved = moved or g.world.position != Vector2.ZERO
	t.ok(moved, "secousse visible pendant l'impact")
	await _adv(t, g.fx, 3.0)
	t.ok(g.fx.temps.is_empty() and g.fx.get_child_count() == 0, "flottants libérés")
	t.ok(g.world.position == Vector2.ZERO, "plateau revenu exactement à zéro après la secousse")
	t.ok(not g.fx.busy(), "plus rien en cours")
	await _done(t, r)

	# attaque qui blesse sans tuer : nombres flottants rouges
	var st: Dictionary = _state()
	st.players[1].board = [H.mk(72, "soldat", {"health": 5, "maxHealth": 5})]   # survit
	st.players[0].board = [H.mk(70, "soldat", {"health": 9, "maxHealth": 9})]
	r = await _screen(t, st)
	g = r[0]
	s = r[1]
	var origin_of_70: Vector2 = g.minion_node(70).global_position
	s.click_minion(70)
	s.click_minion(72)
	s.pump(0.4)
	var lab: Array = g.fx.temps.filter(func(l): return l.text == "-3" or l.text == "−3")
	t.ok(lab.size() >= 1, "dégâts : -3 flottant (%s)" % str(g.fx.temps.map(func(l): return l.text)))
	t.ok(lab[0].get_theme_color("font_color") == Color("#ef4444"), "dégâts en rouge")
	# le nombre de l'attaquant part de son emplacement d'origine, pas de la cible où il est posé
	var home_pos: Vector2 = origin_of_70 + Vector2(32, 35)
	var near: Array = g.fx.temps.filter(func(l): return (l.global_position + Vector2(12, 14)).distance_to(home_pos) < 6.0)
	t.ok(near.size() >= 1, "nombre de l'attaquant à son emplacement d'origine")
	await _adv(t, g.fx, 3.0)
	var back: Control = g.minion_node(70)
	t.ok(back.scale == back.rest_scale and back.z_index == 0, "attaquant revenu à l'échelle normale %s %d" % [str(back.scale), back.z_index])
	await _done(t, r)

	# deux secousses rapprochées : retour exact à zéro
	r = await _screen(t, _state())
	g = r[0]
	g.fx.speed = 3.0
	g.fx._shake(8.0)
	await _adv(t, g.fx, 0.1)
	g.fx._shake(14.0)
	var seen_move: bool = false
	for i in 12:
		await t.tree.process_frame
		seen_move = seen_move or g.world.position != Vector2.ZERO
	t.ok(seen_move, "secousse visible")
	g.fx.speed = 20.0
	await _adv(t, g.fx, 2.0)
	t.ok(g.world.position == Vector2.ZERO, "deux secousses rapprochées : zéro exact")
	await _done(t, r)

	# mouvement réduit : pas d'élan ni de secousse
	Settings.forced = true
	r = await _screen(t, _state())
	g = r[0]
	s = r[1]
	var n2: Control = g.minion_node(70)
	var o2: Vector2 = n2.global_position
	s.click_minion(70)
	s.click_minion(72)
	await _adv(t, g.fx, 0.3)
	t.ok(n2.global_position == o2 and n2.scale == n2.rest_scale, "mouvement réduit : pas d'élan")
	s.pump(0.4)
	await _adv(t, g.fx, 0.2)
	t.ok(g.world.position == Vector2.ZERO, "mouvement réduit : pas de secousse")
	Settings.forced = false
	await _done(t, r)


static func _cards(t) -> void:
	# sort lancé : la carte s'affiche puis disparaît ; héros touché : -3 flottant
	var r: Array = await _screen(t, _state("play"))
	var g = r[0]
	var s = r[1]
	s.click_hand(0)
	s.click_hero("ai0")
	var casts: Array = g.fx.temps.filter(func(n): return n is PanelContainer)
	t.ok(casts.size() == 1 and casts[0].name_label.text == "Éclair", "sort lancé : carte affichée")
	t.ok(g.fx.temps.any(func(n): return n is Label and n.text.contains("3")), "héros touché : nombre flottant")
	var bolt: Control = null
	for n in g.fx.temps:
		if n.has_method("strike"):
			bolt = n
	t.ok(bolt != null and bolt.target.distance_to(g.fx._center(g.hero_node("ai0")) - g.fx.global_position) < 1.0 and bolt.top.y < bolt.target.y, "Éclair : tombe du haut sur le héros visé")
	var peak: float = 0.0
	for _i in 40:   # l'éclair scintille : on relève son intensité maximale pendant l'animation
		if is_instance_valid(bolt):
			peak = maxf(peak, bolt.strength)
		await t.tree.process_frame
	t.ok(peak > 0.9, "Éclair : intensité maximale à l'impact (%.2f)" % peak)
	await _adv(t, g.fx, 3.0)
	t.ok(g.fx.temps.is_empty(), "carte et nombres retirés")
	await _done(t, r)

	# serviteur nouveau : matérialisation (échelle 0,6 → 1, fondu)
	r = await _screen(t, _state("play"))
	g = r[0]
	s = r[1]
	s.click_hand(1)
	var m: Control = g.minion_node(g.session.view.players[0].board[-1].uid)
	t.ok(m != null and m.scale.x < m.rest_scale.x and m.self_modulate.a < 1.0, "serviteur nouveau : petit et transparent au départ")
	t.ok(m.get_child(0).modulate.a < 1.0, "le contenu du serviteur (nom, stats) apparaît aussi en fondu")
	await t.tree.process_frame
	t.ok(g.table_view.scene.figures.has(m.uid) and g.table_view.scene.figures[m.uid].alpha < 0.5, "la figurine 3D apparaît sur la table, encore transparente")
	await _adv(t, g.fx, 0.25)
	t.ok(m.scale.x > 0.6 * m.rest_scale.x and m.self_modulate.a > 0.0, "matérialisation en cours")
	await _adv(t, g.fx, 1.0)
	await t.tree.process_frame
	var fig: Dictionary = g.table_view.scene.figures[m.uid]
	t.ok(is_equal_approx(fig.holder.scale.x, g.table_view.scene.FIGURE_SCALE) and is_equal_approx(fig.alpha, m.modulate.a), "la figurine est posée à sa taille, sans transparence de matérialisation (%s %s %s)" % [fig.holder.scale.x, fig.alpha, m.modulate.a])
	t.ok(m.scale == m.rest_scale and is_equal_approx(m.self_modulate.a, 1.0), "matérialisation terminée")
	t.ok(g.fx.temps.is_empty(), "aucune carte affichée pour un serviteur")
	await _done(t, r)


static func _robustness(t) -> void:
	var r: Array = await _screen(t, _state())
	var g = r[0]
	var s = r[1]
	# nœuds manquants : aucune erreur, rien d'animé
	g.fx._on_started({"action": {"type": "attack", "attacker": 9999, "target": {"kind": "minion", "uid": 8888}}, "player": "human"}, s.view)
	g.fx._on_shown({"action": {"type": "nextStep"}, "player": "human"}, s.view, s.view)
	var changed_view: Dictionary = s.view.duplicate(true)
	changed_view.players[1].board = []   # serviteur adverse « détruit » sans nœud connu
	g.fx._on_shown({"action": {"type": "nextStep"}, "player": "ai0"}, {"players": [{"id": "human", "hp": 30, "armor": 0, "board": []}, {"id": "ghost", "hp": 30, "armor": 0, "board": [{"uid": 5555, "health": 2}]}]}, {"players": [{"id": "human", "hp": 30, "armor": 0, "board": []}, {"id": "ghost", "hp": 30, "armor": 0, "board": []}]})
	t.ok(g.fx._lunge.is_empty(), "attaque sans nœud : aucun élan")
	await _adv(t, g.fx, 3.0)
	# clear() en pleine animation : plus rien d'actif, tout est remis en place
	var n: Control = g.minion_node(70)
	var o: Vector2 = n.global_position
	s.click_minion(70)
	s.click_minion(72)
	await _adv(t, g.fx, 0.2)
	g.fx._float(Vector2(100, 100), "-1", Color.RED)
	g.fx._shake(10.0)
	await _adv(t, g.fx, 0.1)
	g.fx.clear()
	t.ok(g.fx.temps.is_empty() and g.fx._tweens.is_empty() and g.world.position == Vector2.ZERO, "clear : plus de temporaire, de Tween ni de décalage")
	t.ok(n.scale == n.rest_scale and n.z_index == 0, "clear : serviteur remis à l'échelle")
	s.pump(0.5)   # la lecture continue sans erreur après clear
	await _adv(t, g.fx, 2.0)
	await _done(t, r)

	# « Rejouer » en pleine animation : écran détruit sans erreur ni nœud orphelin
	r = await _screen(t, _state())
	g = r[0]
	r[1].click_minion(70)
	r[1].click_minion(72)
	r[1].pump(0.4)
	var fx = g.fx
	g.queue_free()
	r[1].dispose()
	await t.tree.process_frame
	await t.tree.process_frame
	t.ok(not is_instance_valid(fx), "écran détruit en pleine animation : surcouche libérée")


## Une partie à 4 joueurs jouée à travers l'écran, animations actives : l'écran finit cohérent avec la vue.
static func _full_game(t) -> void:
	var s := Session.new({"name": "Moi", "aiCount": 3, "seed": 5})
	var g := GameScreen.new()
	t.tree.root.add_child(g)
	g.bind(s)
	g.fx.speed = 20.0
	var guard: int = 0
	while not s.view.finished and guard < 100000:
		guard += 1
		if s.view.phase == "draft":
			if s.view.draft.offers.size() > 0:
				s.choose_people(s.view.draft.offers[0])
			else:
				s.pump(0.2)
		elif s.locked:
			s.pump(0.3)
		elif s.my_turn:
			s.click_step()
		else:
			s.pump(1.0)
		if guard % 25 == 0:
			await t.tree.process_frame
	t.ok(s.view.finished, "partie à 4 joueurs terminée avec les animations")
	await _adv(t, g.fx, 5.0)
	var ok: bool = true
	for p in s.view.players:
		var count: int = 0
		for m in p.board:
			var node: Control = g.minion_node(m.uid)
			ok = ok and node != null and node.scale == node.rest_scale and is_equal_approx(node.modulate.a, 0.65 if m.exhausted else 1.0)
			count += 1
	t.ok(ok, "tous les serviteurs sont affichés à l'échelle normale")
	t.ok(g.fx.temps.is_empty() and g.world.position == Vector2.ZERO and not g.fx.busy(), "aucune animation résiduelle")
	s.dispose()
	g.queue_free()
	await t.tree.process_frame
