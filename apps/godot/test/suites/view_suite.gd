## Vues, reconstruction d'état et options : mêmes résultats que le TS, pas à pas.
extends RefCounted

const Util = preload("res://engine/util.gd")
const Game = preload("res://engine/game.gd")
const Actions = preload("res://engine/actions.gd")
const View = preload("res://engine/view.gd")
const Options = preload("res://engine/options.gd")
const Replay = preload("res://test/suites/replay_suite.gd")


static func run(t) -> void:
	for f in Replay.game_files():
		var g: Dictionary = Util.load_json("res://test/golden/games/" + f)
		var state: Dictionary = Game.new_game(g.options)
		for i in g.steps.size():
			var step: Dictionary = g.steps[i]
			var view: Dictionary = View.view_for(state, step.player)
			var vh: String = Util.hash(view)
			t.ok(vh == step.viewHash, "%s pas %d : empreinte de la vue %s ≠ %s" % [f, i, vh, step.viewHash])
			t.eq(Options.check_action(view, step.action), step.checkError, "%s pas %d : check_action" % [f, i])
			var me: Dictionary = {}
			for p in view.players:
				if p.id == step.player:
					me = p
			var targets: Dictionary = {}
			for m in me.board:
				targets[str(m.uid)] = Options.attack_targets(view, m.uid)
			t.eq(targets, step.targets, "%s pas %d : cibles d'attaque" % [f, i])
			var r: Dictionary = Actions.apply_action(state, step.action)
			if not r.ok:
				break
			state = r.state
