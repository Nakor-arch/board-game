## Interactions du joueur sur le plateau de cases : poser une créature, avancer, attaquer au contact.
extends RefCounted

const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const Interaction = preload("res://game/interaction.gd")
const Board = preload("res://engine/board.gd")
const Effects = preload("res://engine/effects.gd")
const H = preload("res://test/helpers.gd")


static func _session(state: Dictionary) -> Session:
	return Session.new({}, Controller.new(state, "human"))


static func _play_state() -> Dictionary:
	var s: Dictionary = H.mk_state(2, ["sylvains", "orques"])
	s.phase = "play"
	s.current = 0
	s.players[0].mana = 10
	s.players[0].maxMana = 10
	s.players[0].hand = ["soldat", "eclair", "soldat"]
	return s


static func run(t) -> void:
	_placing(t)
	_moving(t)


static func _placing(t) -> void:
	var s: Dictionary = _play_state()
	var sess: Session = _session(s)
	var a: Dictionary = Interaction.analyze_card(sess.view, 0)
	t.ok(a.kind == "cell" and a.cells.size() > 0, "une créature demande une case de pose")
	for c in a.cells:
		t.ok(Board.adjacent(c, s.players[0].capital) or s.cells[c].owner == "human", "case de pose %d touche le territoire" % c)
	sess.click_hand(0)
	t.ok(sess.mode.kind == "placeCell" and sess.mode.cells == a.cells, "clic sur la carte : mode « case »")
	var spot: int = a.cells[0]
	sess.click_cell(spot)
	sess.pump(0.1)
	t.ok(sess.mode.kind == "idle", "la pose termine le mode")
	t.ok(sess.view.cells[spot].uid != 0 and sess.view.players[0].board.size() == 1, "la créature est posée sur la case choisie")
	# une case refusée ne fait rien
	var s2: Dictionary = _play_state()
	var sess2: Session = _session(s2)
	sess2.click_hand(0)
	sess2.click_cell(s2.players[1].capital)
	t.ok(sess2.mode.kind == "placeCell" and sess2.view.players[0].board.is_empty(), "case hors des choix : rien ne se passe")
	sess2.cancel()
	t.ok(sess2.mode.kind == "idle", "annuler quitte le mode")
	# un sort n'a pas de case
	var sess3: Session = _session(_play_state())
	sess3.click_hand(1)
	t.ok(sess3.mode.kind == "cardTarget", "un sort demande une cible, pas une case")
	sess.dispose()
	sess2.dispose()
	sess3.dispose()


static func _moving(t) -> void:
	var s: Dictionary = _play_state()
	s.phase = "combat"
	var cap: int = s.players[0].capital
	var home: int = Board.neighbors(cap).filter(func(c): return s.cells[c].kind == "neutral")[0]
	s.cells[home].kind = "terraformed"
	s.cells[home].owner = "human"
	var m: Dictionary = Effects.summon_minion(s, s.players[0], "soldat", home)
	m.exhausted = false
	var sess: Session = _session(s)
	t.ok(Interaction.ready_attackers(sess.view).has(m.uid), "un serviteur qui peut avancer est prêt")
	var moves: Array = Interaction.move_options(sess.view, m.uid)
	t.ok(moves.size() > 0, "il a des cases où avancer")
	sess.click_minion(m.uid)
	t.ok(sess.mode.kind == "attack" and sess.mode.cells == moves, "sélection : cibles d'attaque et cases de déplacement")
	sess.click_cell(moves[0])
	sess.pump(0.1)
	t.ok(sess.view.players[0].board[0].cell == moves[0] and sess.view.players[0].board[0].moved, "clic sur une case : le serviteur avance")
	t.ok(not Interaction.ready_attackers(sess.view).has(m.uid), "ayant bougé et sans cible, il n'est plus prêt")
	# clic sur une case occupée par un serviteur : sélection de celui-ci
	var s2: Dictionary = s.duplicate(true)
	var sess2: Session = _session(s2)
	sess2.click_cell(home)
	t.ok(sess2.mode.kind == "attack" and sess2.mode.uid == m.uid, "clic sur la case d'un serviteur prêt : sélection")
	sess.dispose()
	sess2.dispose()
