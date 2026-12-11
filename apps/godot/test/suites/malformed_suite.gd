## Actions mal formées (types inattendus, champs manquants) : le port doit répondre comme le TS, sans erreur d'exécution
## (une erreur GDScript interrompt la fonction et renvoie null, que le moteur lirait comme « aucune erreur »).
extends RefCounted

const Util = preload("res://engine/util.gd")
const Actions = preload("res://engine/actions.gd")
const Game = preload("res://engine/game.gd")


static func run(t) -> void:
	var cases: Array = Util.load_json("res://test/golden/malformed.json")
	t.ok(cases.size() > 15, "cas mal formés chargés")
	for i in cases.size():
		var c: Dictionary = cases[i]
		var label: String = "cas %d %s" % [i, Util.canonical(c.action).left(110)]
		var before: String = Util.canonical(c.state)
		var r: Dictionary = Actions.apply_action(c.state, c.action)
		t.ok(r.ok == c.ok, "%s : ok attendu %s, obtenu %s (%s)" % [label, c.ok, r.ok, r.get("error", "")])
		if c.ok and r.ok:
			t.ok(Util.hash(r.state) == c.hashAfter, label + " : état résultant différent")
		if not c.ok and not r.ok:
			t.eq(r.error, c.error, label + " : message")
		t.ok(Util.canonical(c.state) == before, label + " : l'état d'entrée est modifié")
	# Le JSON de Godot ne produit que des flottants : un index « 0.0 » doit valoir l'entier 0 (Number.isInteger(0) du TS).
	var s: Dictionary = Game.new_game({"seed": 5, "players": [{"id": "p0", "name": "P0", "isAI": false}, {"id": "p1", "name": "P1", "isAI": false}]})
	s.players[0].hand = ["soldat", "recrue"]
	s.players[0].mana = 5
	var as_int: Dictionary = Actions.apply_action(s, {"type": "playCard", "player": "p0", "handIndex": 1})
	var as_float: Dictionary = Actions.apply_action(s, {"type": "playCard", "player": "p0", "handIndex": 1.0})
	t.ok(as_int.ok and as_float.ok, "handIndex entier et flottant entier acceptés")
	if as_int.ok and as_float.ok:
		t.eq(as_float.state, as_int.state, "handIndex 1.0 = handIndex 1")
	t.ok(not Actions.apply_action(s, {"type": "playCard", "player": "p0", "handIndex": 0.5}).ok, "handIndex 0,5 refusé")
	var raw: Variant = JSON.parse_string("{\"type\":\"playCard\",\"player\":\"p0\",\"handIndex\":1}")
	t.ok(Actions.apply_action(s, raw).ok, "action lue par JSON.parse_string (flottants) acceptée")
