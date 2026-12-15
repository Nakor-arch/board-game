## Analyse des interactions : cas portés de interaction.test.ts, puis comparaison avec le TS sur les 50 parties.
extends RefCounted

const Util = preload("res://engine/util.gd")
const Game = preload("res://engine/game.gd")
const Actions = preload("res://engine/actions.gd")
const View = preload("res://engine/view.gd")
const I = preload("res://game/interaction.gd")
const H = preload("res://test/helpers.gd")
const Replay = preload("res://test/suites/replay_suite.gd")


static func _play(people: Array = ["sylvains", "orques"]) -> Dictionary:
	var s: Dictionary = H.mk_state(2, people)
	s.phase = "play"
	return s


static func _analysis(view: Dictionary) -> Variant:
	if view.phase == "draft":
		return null
	var me: Dictionary = {}
	for p in view.players:
		if p.id == view.me:
			me = p
	var cards: Array = []
	for i in me.get("hand", []).size():
		cards.append(I.analyze_card(view, i))
	return {"cards": cards, "power": I.analyze_hero_power(view), "ready": I.ready_attackers(view)}


static func run(t) -> void:
	# carte sans cible : direct
	var s: Dictionary = _play()
	s.players[0].hand = ["soldat"]
	s.players[0].mana = 5
	t.eq(I.analyze_card(H.v(s), 0), {"kind": "direct"}, "carte sans cible : direct")

	# éclair : cibles adverses uniquement
	s = _play()
	s.players[0].hand = ["eclair"]
	s.players[0].mana = 5
	s.players[1].board = [H.mk(50, "soldat")]
	var a: Dictionary = I.analyze_card(H.v(s), 0)
	t.ok(a.kind == "target", "éclair : ciblé")
	if a.kind == "target":
		t.ok(a.targets.has({"kind": "hero", "player": "ai0"}) and a.targets.has({"kind": "minion", "uid": 50}), "éclair : héros et serviteur adverses")
		t.ok(not a.targets.has({"kind": "hero", "player": "human"}), "éclair : pas mon héros")

	# renfort sans serviteur allié, ou trop cher : bloqué avec raison
	s = _play()
	s.players[0].hand = ["renfort"]
	s.players[0].mana = 5
	a = I.analyze_card(H.v(s), 0)
	t.ok(a.kind == "blocked" and a.reason != "", "renfort sans allié : bloqué avec raison")
	s.players[0].hand = ["soldat"]
	s.players[0].mana = 0
	a = I.analyze_card(H.v(s), 0)
	t.ok(a.kind == "blocked" and a.reason != "", "trop cher : bloqué avec raison")

	# pouvoirs
	s = _play(["marchands", "orques"])
	s.players[0].hand = ["soldat", "recrue"]
	s.players[0].mana = 5
	a = I.analyze_hero_power(H.v(s))
	t.ok(a.kind == "discard" and a.indexes.size() == 2, "marchands : défausse")
	s = _play(["nains", "orques"])
	s.players[0].mana = 5
	t.eq(I.analyze_hero_power(H.v(s)), {"kind": "direct"}, "nains : direct")
	s.players[0].mana = 0
	t.ok(I.analyze_hero_power(H.v(s)).kind == "blocked", "mana insuffisant : bloqué")

	# orques : ciblage de mes serviteurs
	s = _play(["orques", "nains"])
	s.players[0].mana = 5
	s.players[0].board = [H.mk(60, "soldat")]
	a = I.analyze_hero_power(H.v(s))
	t.ok(a.kind == "target" and a.targets == [{"kind": "minion", "uid": 60}], "orques : mes serviteurs")

	# attaquants prêts
	s = _play()
	s.phase = "combat"
	s.players[0].board = [H.mk(70, "soldat"), H.mk(71, "soldat", {"exhausted": true})]
	s.players[1].board = [H.mk(72, "soldat")]
	t.eq(I.ready_attackers(H.v(s)), [70], "attaquants prêts")
	t.ok(I.attack_options(H.v(s), 70).size() > 0, "cibles d'attaque")
	s.phase = "play"
	t.eq(I.ready_attackers(H.v(s)), [], "aucun attaquant hors combat")

	# is_my_turn
	s = _play()
	t.ok(I.is_my_turn(H.v(s)), "mon tour")
	s.current = 1
	t.ok(not I.is_my_turn(H.v(s)), "pas mon tour")

	# parité avec le TS sur toutes les parties
	var compared: int = 0
	for f in Replay.game_files():
		var g: Dictionary = Util.load_json("res://test/golden/games/" + f)
		var state: Dictionary = Game.new_game(g.options)
		for i in g.steps.size():
			var step: Dictionary = g.steps[i]
			var h: String = Util.hash(_analysis(View.view_for(state, step.player)))
			t.ok(h == step.analysisHash, "%s pas %d : empreinte d'analyse %s ≠ %s" % [f, i, h, step.analysisHash])
			compared += 1
			var r: Dictionary = Actions.apply_action(state, step.action)
			if not r.ok:
				break
			state = r.state
	print("  analyses comparées : ", compared)
