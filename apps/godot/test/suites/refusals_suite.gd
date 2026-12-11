## Actions illégales et mutations : mêmes refus (message exact) ou mêmes états que le TS, et jamais d'effet de bord sur l'état d'entrée.
extends RefCounted

const Util = preload("res://engine/util.gd")
const Game = preload("res://engine/game.gd")
const Actions = preload("res://engine/actions.gd")
const Replay = preload("res://test/suites/replay_suite.gd")


static func run(t) -> void:
	var refused: int = 0
	var accepted: int = 0
	for f in Replay.game_files():
		var g: Dictionary = Util.load_json("res://test/golden/games/" + f)
		var state: Dictionary = Game.new_game(g.options)
		for i in g.steps.size():
			var step: Dictionary = g.steps[i]
			if step.has("refusals"):
				var before: String = Util.canonical(state)
				for ref in step.refusals:
					var r: Dictionary = Actions.apply_action(state, ref.action)
					var label: String = "%s pas %d : %s" % [f, i, Util.canonical(ref.action)]
					t.ok(r.ok == ref.ok, "%s → ok attendu %s, obtenu %s (%s)" % [label, ref.ok, r.ok, r.get("error", "")])
					if ref.ok:
						accepted += 1
						if r.ok:
							t.ok(Util.hash(r.state) == ref.hashAfter, label + " : état résultant différent")
					else:
						refused += 1
						if not r.ok:
							t.eq(r.error, ref.error, label + " : message")
					t.ok(Util.canonical(state) == before, label + " : l'état d'entrée est modifié")
			var r2: Dictionary = Actions.apply_action(state, step.action)
			if not r2.ok:
				break
			state = r2.state
	t.ok(refused > 500, "au moins 500 refus comparés (%d)" % refused)
	t.ok(accepted > 0, "des mutations légales sont aussi comparées (%d)" % accepted)
	print("  refus comparés : %d, mutations acceptées : %d" % [refused, accepted])
