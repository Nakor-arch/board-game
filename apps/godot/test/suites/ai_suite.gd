## L'IA GDScript doit faire, à chaque pas, le même choix que l'IA TypeScript.
extends RefCounted

const Util = preload("res://engine/util.gd")
const Game = preload("res://engine/game.gd")
const Actions = preload("res://engine/actions.gd")
const View = preload("res://engine/view.gd")
const Ai = preload("res://engine/ai.gd")
const Replay = preload("res://test/suites/replay_suite.gd")


static func run(t) -> void:
	for f in Replay.game_files():
		var g: Dictionary = Util.load_json("res://test/golden/games/" + f)
		var state: Dictionary = Game.new_game(g.options)
		for i in g.steps.size():
			var step: Dictionary = g.steps[i]
			var choice: Dictionary = Ai.choose_action(View.view_for(state, step.player))
			if Util.canonical(choice) != Util.canonical(step.aiAction):
				t.ok(false, "%s pas %d (%s) : IA %s ≠ référence %s" % [f, i, step.player, Util.canonical(choice), Util.canonical(step.aiAction)])
				break
			t.ok(true, "")
			var r: Dictionary = Actions.apply_action(state, step.action)
			if not r.ok:
				break
			state = r.state
