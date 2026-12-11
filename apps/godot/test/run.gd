## Lanceur : godot --headless --path apps/godot -s res://test/run.gd [-- suite1 suite2]
extends SceneTree

const T = preload("res://test/t.gd")


func _init() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var t := T.new()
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
		load("res://test/suites/" + f).run(t)
		print("%-22s %5d tests, %d échec(s), %d ms" % [f, t.count - n0, t.failures.size() - before, Time.get_ticks_msec() - t0])
	print("\n%d tests, %d échec(s)" % [t.count, t.failures.size()])
	for i in mini(10, t.failures.size()):
		print("ÉCHEC : " + t.failures[i])
	quit(1 if t.failures.size() > 0 else 0)
