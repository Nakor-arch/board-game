## Calculs visuels purs : mêmes résultats que le TS (secteurs, particules, secousse, différences de vues).
extends RefCounted

const Util = preload("res://engine/util.gd")
const Sectors = preload("res://visual/sectors.gd")
const Particles = preload("res://visual/particles.gd")
const Diff = preload("res://visual/diff.gd")
const View = preload("res://engine/view.gd")
const Peoples = preload("res://engine/peoples.gd")
const TableScene = preload("res://visual/table_scene.gd")
const Art = preload("res://ui/art.gd")


static func _near(a: float, b: float) -> bool:
	return absf(a - b) < 1e-9


static func run(t) -> void:
	var v: Dictionary = Util.load_json("res://test/golden/visual.json")
	for n in ["2", "3", "4"]:
		t.eq(Sectors.for_players(int(n)), v.sectors[n], "secteurs à %s joueurs" % n)
	t.eq(Sectors.for_players(1).size(), 2, "1 joueur : comme 2")
	# tuiles des cases : une rangée par peuple, 4 colonnes (base, 2 variantes, rare), dans l'ordre des peuples
	t.eq(TableScene.TILE_ROWS, Peoples.IDS, "planche de tuiles : une rangée par peuple, dans l'ordre des peuples")
	var strips: Texture2D = Art.texture("table", "border_strips")
	t.ok(strips != null and strips.get_width() == 1024 and strips.get_height() == (Peoples.IDS.size() + 1) * 192, "bandes de bord : une rangée par peuple puis le neutre, 1024 × 192 px")
	var corners: Texture2D = Art.texture("table", "border_corners")
	t.ok(corners != null and corners.get_width() == 192 and corners.get_height() == (Peoples.IDS.size() + 1) * 192, "pièces d'angle : une rangée par peuple puis le neutre, 192 px")
	var pair_tex: Texture2D = Art.texture("table", "border_pairs")
	t.ok(pair_tex != null and pair_tex.get_width() == 5 * 192 and pair_tex.get_height() == 3 * 192, "équerres d'angle entre peuples : 15 pièces (5 × 3), 192 px")
	var atlas: Texture2D = Art.texture("table", "hex_tiles")
	t.ok(atlas != null and atlas.get_width() == 4 * 256 and atlas.get_height() == Peoples.IDS.size() * 256, "planche de tuiles : 4 colonnes × une rangée par peuple, 256 px par tuile")
	for n in [2, 3, 4]:
		for sec in Sectors.for_players(n):
			t.ok(Sectors.slots(sec.pos, n, 0).is_empty(), "%d joueurs %s : plateau vide, aucun emplacement" % [n, sec.pos])
			var sl: Array = Sectors.slots(sec.pos, n, 5)
			t.ok(sl.size() == 5, "%d joueurs %s : 5 emplacements" % [n, sec.pos])

	var count: int = 0
	for key in v.particles:
		var parts: PackedStringArray = key.split(":")
		var sec: Dictionary = {}
		for s in Sectors.for_players(int(parts[0])):
			if s.pos == parts[2]:
				sec = s
		var got: Array = Particles.for_sector(parts[1], sec, 1.0)
		var want: Array = v.particles[key]
		t.ok(got.size() == want.size(), "particules %s : nombre %d / %d" % [key, got.size(), want.size()])
		for i in mini(got.size(), want.size()):
			var ok: bool = _near(got[i].left, want[i].left) and _near(got[i].top, want[i].top)
			for k in ["size", "dx", "dy", "rot", "durMs", "offsetMs"]:
				ok = ok and int(got[i][k]) == int(want[i][k])
			t.ok(ok, "particule %s #%d : %s ≠ %s" % [key, i, str(got[i]), str(want[i])])
			count += 1
	print("  particules comparées : ", count)
	t.ok(Particles.for_sector("nains", {"pos": "top", "start": 270, "width": 180}, 0.0).is_empty(), "densité 0 : aucune particule")
	t.ok(Particles.for_sector("nains", {"pos": "top", "start": 270, "width": 180}, 0.5).size() == 12, "densité 0,5")

	for s in v.shakes:
		var got: Array = Diff.shake_offsets(float(s.intensity))
		t.ok(got.size() == s.offsets.size(), "secousse %s : nombre d'images" % str(s.intensity))
		for i in mini(got.size(), s.offsets.size()):
			t.ok(absf(got[i].x - s.offsets[i].x) < 1e-4 and absf(got[i].y - s.offsets[i].y) < 1e-4, "secousse %s image %d" % [str(s.intensity), i])
		t.ok(got[0] == Vector2.ZERO and got[got.size() - 1] == Vector2.ZERO, "la secousse part et revient à zéro")
	for it in v.intensities:
		t.ok(_near(Diff.shake_intensity(it.changes), float(it.value)), "intensité %s" % str(it.value))

	var diffs: int = 0
	for f in ["2p-2-draft", "3p-2-draft", "4p-2-draft"]:
		var g: Dictionary = Util.load_json("res://test/golden/games/%s.json" % f)
		var before: Dictionary = g.initialState
		for i in g.steps.size():
			var step: Dictionary = g.steps[i]
			var d: Dictionary = Diff.diff_views(View.view_for(before, "p0"), View.view_for(step.stateAfter, "p0"))
			t.eq(d, step.diff, "%s pas %d : différences de vues" % [f, i])
			t.ok(_near(Diff.shake_intensity(d.changes), float(step.shake)), "%s pas %d : intensité de secousse" % [f, i])
			before = step.stateAfter
			diffs += 1
	print("  différences comparées : ", diffs)
