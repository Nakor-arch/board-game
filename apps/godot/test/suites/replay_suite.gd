## Rejeu des parties de référence : le moteur GDScript doit produire, pas à pas, les mêmes états que le moteur TS.
extends RefCounted

const Util = preload("res://engine/util.gd")
const Game = preload("res://engine/game.gd")
const Actions = preload("res://engine/actions.gd")


## Premier chemin où deux valeurs diffèrent (pour des messages d'échec lisibles).
static func diff_path(a: Variant, b: Variant, path: String = "$") -> String:
	if typeof(a) != typeof(b):
		return "%s : type %s ≠ %s (%s ≠ %s)" % [path, typeof(a), typeof(b), str(a).left(60), str(b).left(60)]
	if typeof(a) == TYPE_DICTIONARY:
		for k in a:
			if not b.has(k):
				return "%s.%s : absent de l'attendu" % [path, k]
			var d: String = diff_path(a[k], b[k], path + "." + str(k))
			if d != "":
				return d
		for k in b:
			if not a.has(k):
				return "%s.%s : manquant" % [path, k]
		return ""
	if typeof(a) == TYPE_ARRAY:
		if a.size() != b.size():
			return "%s : taille %d ≠ %d" % [path, a.size(), b.size()]
		for i in a.size():
			var d: String = diff_path(a[i], b[i], "%s[%d]" % [path, i])
			if d != "":
				return d
		return ""
	return "" if a == b else "%s : %s ≠ %s" % [path, str(a), str(b)]


static func game_files() -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at("res://test/golden/games"):
		if f.ends_with(".json"):
			out.append(f)
	out.sort()
	return out


static func run(t) -> void:
	var files: Array = game_files()
	t.ok(files.size() == 50, "50 parties de référence (48 IA + 2 passives)")
	for f in files:
		var g: Dictionary = Util.load_json("res://test/golden/games/" + f)
		var state: Dictionary = Game.new_game(g.options)
		t.eq(Util.hash(state), g.initialHash, "%s : état initial" % f)
		if g.full:
			t.eq(state, g.initialState, "%s : état initial complet" % f)
		for i in g.steps.size():
			var step: Dictionary = g.steps[i]
			var before: String = Util.canonical(state)
			var r: Dictionary = Actions.apply_action(state, step.action)
			if not r.ok:
				t.ok(false, "%s pas %d : action refusée « %s »" % [f, i, r.get("error", "?")])
				break
			t.ok(Util.canonical(state) == before, "%s pas %d : l'état d'entrée est modifié" % [f, i])
			state = r.state
			var h: String = Util.hash(state)
			if h != step.hashAfter:
				var detail: String = ""
				if g.full:
					detail = diff_path(state, step.stateAfter)
				t.ok(false, "%s pas %d (%s) : empreinte %s ≠ %s %s" % [f, i, step.action.get("type", "?"), h, step.hashAfter, detail])
				break
			if g.full:
				t.eq(state, step.stateAfter, "%s pas %d : état complet" % [f, i])
		t.eq({"winner": state.winner, "round": state.round, "finished": state.finished}, g.final, "%s : fin de partie" % f)
