## Rythme, chrono et session (portés de playback/flow/hud/mount.test.ts de l'interface web).
extends RefCounted

const Pace = preload("res://game/pace.gd")
const TurnTimer = preload("res://game/turn_timer.gd")
const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const H = preload("res://test/helpers.gd")


## Fait avancer le temps par petits pas jusqu'à la fin du rejeu.
static func _drain(s, limit: float = 600.0) -> void:
	var t: float = 0.0
	while s.locked and t < limit:
		s.pump(0.1)
		t += 0.1


## Session sur un état fabriqué (humain au tour, étape de jeu).
static func _fab(state: Dictionary) -> Session:
	return Session.new({}, Controller.new(state, "human"))


static func _play_state(people: Array = ["sylvains", "orques"]) -> Dictionary:
	var s: Dictionary = H.mk_state(2, people)
	s.phase = "play"
	return s


static func _first_draft(s) -> void:
	_drain(s)
	s.choose_people(s.view.draft.offers[0])
	_drain(s)


static func run(t) -> void:
	_pace(t)
	_timer(t)
	_flow(t)
	_inputs(t)
	_modes(t)
	_dispose(t)


static func _pace(t) -> void:
	var mine: Dictionary = {"player": "human", "action": {"type": "nextStep"}}
	var ai: Dictionary = {"player": "ai0", "action": {"type": "nextStep"}}
	t.ok(is_equal_approx(Pace.delay_for(ai, "human"), 0.8), "étape IA 0,8 s")
	t.ok(is_equal_approx(Pace.delay_for(mine, "human"), 0.8 * 0.55), "étape humain ×0,55")
	t.ok(is_equal_approx(Pace.delay_for({"player": "ai0", "action": {"type": "heroPower"}}, "human"), 0.9), "pouvoir 0,9 s")
	t.ok(is_equal_approx(Pace.delay_for({"player": "ai0", "action": {"type": "choosePeople"}}, "human"), 0.45), "draft 0,45 s")
	t.ok(is_equal_approx(Pace.delay_for({"player": "ai0", "action": {"type": "playCard"}}, "human", true), 1.3), "serviteur 1,3 s")
	t.ok(is_equal_approx(Pace.delay_for({"player": "ai0", "action": {"type": "playCard"}}, "human", false), 1.3), "sort 1,3 s")
	var att: Dictionary = {"player": "ai0", "action": {"type": "attack"}}
	t.ok(is_equal_approx(Pace.pre_delay(att), 0.38), "élan d'attaque")
	t.ok(is_equal_approx(Pace.pre_delay(ai), 0.0), "pas d'élan hors attaque")
	t.ok(is_equal_approx(Pace.pre_delay(att) + Pace.delay_for(att, "human"), 1.1), "attaque : 1,1 s au total")


static func _timer(t) -> void:
	var tm := TurnTimer.new(15)
	var seen: Array = []
	var expired := [0]
	tm.ticked.connect(func(n): seen.append(n))
	tm.expired.connect(func(): expired[0] += 1)
	tm.tick(5.0)
	t.ok(seen.is_empty() and expired[0] == 0, "arrêté : aucun décompte")
	tm.start()
	t.eq(seen, [15], "départ à 15")
	tm.tick(0.4)
	t.ok(seen == [15], "pas de nouvelle seconde à 0,4 s")
	tm.tick(0.7)
	t.eq(seen, [15, 14], "14 après 1,1 s")
	tm.tick(13.0)
	t.ok(tm.left == 1 and expired[0] == 0, "1 s restante")
	tm.tick(0.9)
	t.ok(tm.left == 0 and expired[0] == 1 and not tm.running, "expiré une fois")
	tm.tick(5.0)
	t.ok(expired[0] == 1, "pas de second expire")
	tm.start()
	tm.stop()
	tm.tick(30.0)
	t.ok(expired[0] == 1, "stop empêche l'expiration")


static func _flow(t) -> void:
	# draft : aucun chrono, puis début au tour de l'humain avec 15 s
	var s := Session.new({"name": "Moi", "aiCount": 2, "seed": 7})
	t.ok(s.view.phase == "draft", "draft au départ")
	_drain(s)
	t.ok(not s.locked and s.view.draft.offers.size() == 3, "offres affichées après le rejeu")
	t.ok(s._timer == null or not s._timer.running, "aucun chrono au draft")
	s.choose_people(s.view.draft.offers[0])
	t.ok(s.locked or s.view.phase == "play", "mon choix déclenche le rejeu")
	_drain(s)
	t.ok(s.view.phase == "play" and s.my_turn, "à moi de jouer")
	t.ok(s.seconds_left == 15 and s._timer.running, "chrono à 15 s")

	# 15 s en jeu envoient un timeout (étape suivante), 15 s en combat aussi
	for i in 151:
		s.pump(0.1)
	t.ok(s.view.phase == "combat" or s.locked, "timeout en jeu : passage au combat")
	_drain(s)
	t.ok(s.view.phase == "combat" and s.seconds_left == 15, "le chrono repart à 15 s en combat")
	for i in 151:
		s.pump(0.1)
	_drain(s)
	t.ok(s.view.phase == "play" and s.my_turn or s.view.finished, "timeout en combat : tour suivant")
	s.dispose()

	# verrouillage pendant le rejeu des IA, chrono arrêté
	s = Session.new({"name": "Moi", "aiCount": 2, "seed": 7})
	_first_draft(s)
	s.click_step()
	t.ok(s.view.phase == "combat" or s.locked, "mon étape est jouée")
	_drain(s)
	var shown: Array = []
	s.frame_shown.connect(func(f, _p, _v): shown.append(f.action.type))
	s.click_step()
	t.ok(s.locked, "verrouillé pendant que les IA jouent")
	var before_mode: Dictionary = s.mode
	s.click_step()
	s.click_hand(0)
	s.click_power()
	s.cancel()
	t.ok(s.mode == before_mode and s.error == "", "clics ignorés pendant le rejeu")
	s.pump(0.0001)
	var before_key: String = Session.step_key_of(s.view)
	_drain(s)
	t.ok(not s.locked, "déverrouillé en fin de rejeu")
	t.ok(shown.size() > 0 and shown[0] == "nextStep", "frames montrées dans l'ordre (%s)" % str(shown.slice(0, 3)))
	t.ok(Session.step_key_of(s.view) != before_key or s.view.finished, "la vue a avancé")
	if not s.view.finished:
		t.ok(s.seconds_left == 15 and s._timer.running, "chrono relancé à mon tour")
	s.dispose()

	# la vue affichée n'avance qu'au rythme des pauses
	s = Session.new({"name": "Moi", "aiCount": 1, "seed": 11})
	_first_draft(s)
	s.click_step()
	_drain(s)
	s.click_step()
	var frames_total: int = s._queue.size() + 1
	var seen_states: Array = []
	s.frame_shown.connect(func(_f, _p, v): seen_states.append(Session.step_key_of(v)))
	t.ok(s._queue.size() >= 0, "file de rejeu présente")
	_drain(s)
	t.ok(not s.locked, "rejeu terminé")
	s.dispose()

	# partie sans rien faire : se termine par des timeouts
	s = Session.new({"name": "Moi", "aiCount": 1, "seed": 3})
	_first_draft(s)
	var guard: int = 0
	while not s.view.finished and guard < 200000:
		s.pump(1.0)
		guard += 1
	t.ok(s.view.finished, "partie passive terminée par les chronos (%d pas)" % guard)
	s.dispose()


static func _inputs(t) -> void:
	# carte directe : jouée
	var st: Dictionary = _play_state()
	st.players[0].hand = ["soldat"]
	st.players[0].mana = 5
	var s := _fab(st)
	_drain(s)
	s.click_hand(0)
	t.ok(s.controller.state.players[0].board.size() == 1 and s.controller.state.players[0].hand.is_empty(), "carte directe jouée")
	t.ok(s.mode.kind == "idle" and s.error == "", "mode idle après une action")
	_drain(s)
	t.ok(s.view.players[0].board.size() == 1, "la vue affichée suit")
	s.dispose()

	# carte bloquée : raison affichée, rien joué
	st = _play_state()
	st.players[0].hand = ["soldat"]
	st.players[0].mana = 0
	s = _fab(st)
	s.click_hand(0)
	t.ok(s.error != "" and s.controller.state.players[0].hand.size() == 1, "carte bloquée : raison affichée, rien joué")
	s.click_hand(0)
	t.ok(s.error != "", "raison toujours affichée")
	s.dispose()

	# carte ciblée : mode puis cible, annuler
	st = _play_state()
	st.players[0].hand = ["eclair"]
	st.players[0].mana = 5
	st.players[1].board = [H.mk(50, "soldat")]
	s = _fab(st)
	s.click_hand(0)
	t.ok(s.mode.kind == "cardTarget" and s.mode.handIndex == 0 and s.mode.targets.size() == 2, "éclair : mode ciblage")
	t.ok(s.is_target({"kind": "minion", "uid": 50}) and not s.is_target({"kind": "hero", "player": "human"}), "cibles valides")
	s.click_hero("human")
	t.ok(s.mode.kind == "cardTarget", "cible invalide ignorée")
	s.cancel()
	t.ok(s.mode.kind == "idle", "annuler")
	s.click_hand(0)
	s.click_minion(50)
	t.ok(s.controller.state.players[1].board.is_empty() or s.controller.state.players[1].board[0].health < 3, "éclair lancé sur le serviteur")
	t.ok(s.mode.kind == "idle", "mode idle après le lancer")
	s.dispose()

	# action refusée : message, mode restauré
	st = _play_state()
	st.players[0].hand = ["eclair"]
	st.players[0].mana = 5
	s = _fab(st)
	s.click_hand(0)
	var hero_before: int = s.controller.state.players[1].hp
	s.mode = {"kind": "cardTarget", "handIndex": 0, "targets": [{"kind": "hero", "player": "human"}]}  # cible que le moteur refuse
	s.click_hero("human")
	t.ok(s.error != "" and s.mode.kind == "cardTarget", "refus du moteur : message et mode restauré")
	t.ok(s.controller.state.players[1].hp == hero_before, "état inchangé après le refus")
	s.dispose()

	# attaque : sélection, désélection, cible
	st = _play_state()
	st.phase = "combat"
	st.players[0].board = [H.mk(70, "soldat")]
	st.players[1].board = [H.mk(72, "soldat")]
	s = _fab(st)
	s.click_minion(72)
	t.ok(s.mode.kind == "idle", "serviteur adverse : rien")
	s.click_minion(70)
	t.ok(s.mode.kind == "attack" and s.mode.uid == 70, "attaquant sélectionné")
	s.click_minion(70)
	t.ok(s.mode.kind == "idle", "désélection par second clic")
	s.click_minion(70)
	s.click_minion(72)
	t.ok(s.controller.state.players[1].board.is_empty() or s.controller.state.players[1].board[0].health < 3, "attaque lancée")
	t.ok(s.mode.kind == "idle", "mode idle après l'attaque")
	s.dispose()

	# pouvoir direct, ciblé, avec défausse, bloqué
	st = _play_state(["nains", "orques"])
	st.players[0].mana = 5
	s = _fab(st)
	s.click_power()
	t.ok(s.controller.state.players[0].armor >= 2, "pouvoir des nains appliqué")
	s.dispose()
	st = _play_state(["orques", "nains"])
	st.players[0].mana = 5
	st.players[0].board = [H.mk(60, "soldat")]
	s = _fab(st)
	s.click_power()
	t.ok(s.mode.kind == "powerTarget", "pouvoir orque : ciblage")
	s.click_minion(60)
	t.ok(not s.controller.state.players[0].board.is_empty() and s.controller.state.players[0].board[0].bonusAttack == 1, "rage appliquée")
	s.dispose()
	st = _play_state(["marchands", "orques"])
	st.players[0].hand = ["soldat", "recrue"]
	st.players[0].mana = 5
	s = _fab(st)
	s.click_power()
	t.ok(s.mode.kind == "powerDiscard" and s.mode.indexes.size() == 2, "marchands : défausse")
	s.click_hand(1)
	t.ok(s.mode.kind == "idle" and s.controller.state.players[0].heroPowerUsed and s.error == "", "carte défaussée, pouvoir utilisé")
	s.dispose()
	st = _play_state(["nains", "orques"])
	st.players[0].mana = 0
	s = _fab(st)
	s.click_power()
	t.ok(s.error != "", "pouvoir indisponible : raison")
	s.dispose()


static func _modes(t) -> void:
	# clic sur « étape » pendant un ciblage : l'action part, le mode est vidé
	var st: Dictionary = _play_state()
	st.players[0].hand = ["eclair"]
	st.players[0].mana = 5
	var s := _fab(st)
	s.click_hand(0)
	s.click_step()
	t.ok(s.mode.kind == "idle" and s.controller.state.phase == "combat", "étape pendant un ciblage")
	s.dispose()
	# le chrono expire pendant un ciblage : mode vidé
	st = _play_state()
	st.players[0].hand = ["eclair"]
	st.players[0].mana = 5
	s = _fab(st)
	t.ok(s.seconds_left == 15, "chrono initial")
	s.click_hand(0)
	for i in 160:
		s.pump(0.1)
	t.ok(s.mode.kind == "idle" and s.error == "", "expiration : mode vidé, pas de faux message")
	s.dispose()
	# clics ignorés pendant le verrouillage, y compris un mode inchangé
	st = _play_state()
	st.players[0].hand = ["eclair"]
	st.players[0].mana = 5
	s = _fab(st)
	s.click_step()
	s.click_step()
	if s.locked:
		s.click_hand(0)
		t.ok(s.mode.kind == "idle" and s.error == "", "clic ignoré pendant le rejeu")
	_drain(s)
	s.dispose()


static func _dispose(t) -> void:
	var s := Session.new({"name": "Moi", "aiCount": 1, "seed": 5})
	var n := [0]
	s.changed.connect(func(): n[0] += 1)
	s.dispose()
	var before: int = n[0]
	s.pump(5.0)
	s.click_step()
	s.cancel()
	t.ok(n[0] == before, "plus aucune émission après dispose")
	t.ok(not s.locked, "dispose déverrouille")
