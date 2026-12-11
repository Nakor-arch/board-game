## Lanceur : godot --headless --path apps/godot -s res://test/run.gd [-- suite1 suite2]
extends SceneTree

const T = preload("res://test/t.gd")


## Capte les erreurs d'exécution du moteur (GDScript interrompt la fonction fautive et renvoie null : sans ce capteur,
## une suite qui plante s'arrête en silence et le lanceur affiche « 0 échec »).
class ErrorCatcher extends Logger:
	var errors: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		errors.append("%s:%d %s" % [file, line, rationale if rationale != "" else code])


func _init() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var t := T.new()
	t.tree = self
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var names: Array[String] = []
	for f in DirAccess.get_files_at("res://test/suites"):
		if f.ends_with("_suite.gd"):
			names.append(f)
	names.sort()
	for f in names:
		if only.size() > 0 and not only.has(f.trim_suffix("_suite.gd")):
			continue
		var before: int = t.failures.size()
		var n0: int = t.count
		var t0: int = Time.get_ticks_msec()
		var e0: int = catcher.errors.size()
		await load("res://test/suites/" + f).run(t)
		for i in range(e0, catcher.errors.size()):
			t.failures.append("%s : erreur d'exécution %s" % [f, catcher.errors[i]])
		print("%-22s %5d tests, %d échec(s), %d ms" % [f, t.count - n0, t.failures.size() - before, Time.get_ticks_msec() - t0])
	print("\n%d tests, %d échec(s)" % [t.count, t.failures.size()])
	for i in mini(10, t.failures.size()):
		print("ÉCHEC : " + t.failures[i])
	quit(1 if t.failures.size() > 0 else 0)
