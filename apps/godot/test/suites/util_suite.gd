extends RefCounted

const Util = preload("res://engine/util.gd")


static func run(t) -> void:
	t.ok(Util.canonical({"b": 1, "a": [2, "x"]}) == "{\"a\":[2,\"x\"],\"b\":1}", "clés triées")
	t.ok(Util.canonical(3.0) == "3", "entier sans .0")
	t.ok(Util.canonical(0.5) == "0.5", "flottant non entier")
	t.ok(Util.canonical("a\"b\n\u0001’é") == "\"a\\\"b\\n\\u0001’é\"", "chaîne : échappements et UTF-8")
	t.ok(Util.canonical(null) == "null" and Util.canonical(true) == "true", "null et booléens")
	t.ok(Util.fnv1a("a") == "e40c292c", "fnv1a(a)")
	t.ok(Util.fnv1a("") == "811c9dc5", "fnv1a vide")
	# tri stable : 50 éléments dont les clés (nombre pair/impair) sont égales
	var arr: Array = []
	for i in 50:
		arr.append({"k": i % 3, "i": i})
	var sorted: Array = Util.stable_sort(arr, func(a, b): return a.k - b.k)
	var ok := true
	for j in range(1, sorted.size()):
		var p: Dictionary = sorted[j - 1]
		var q: Dictionary = sorted[j]
		if p.k > q.k or (p.k == q.k and p.i > q.i):
			ok = false
	t.ok(ok, "tri stable")
	t.ok(Util.normalize(3.0) == 3 and typeof(Util.normalize(3.0)) == TYPE_INT, "normalize 3.0 -> 3")
	t.ok(typeof(Util.normalize(3.5)) == TYPE_FLOAT, "normalize garde 3.5")
	t.eq(Util.normalize({"a": [1.0, 2.5]}), {"a": [1, 2.5]}, "normalize récursif")

	# Vecteurs partagés avec le TypeScript (scripts/canonical.ts) : même encodage, même empreinte
	var vectors: Array = Util.load_json("res://test/golden/canonical-vectors.json")
	t.ok(vectors.size() > 15, "vecteurs canoniques chargés")
	for i in vectors.size():
		var vec: Dictionary = vectors[i]
		t.eq(Util.canonical(vec.value), vec.canonical, "canonical vecteur %d" % i)
		t.eq(Util.fnv1a(vec.canonical), vec.fnv, "fnv vecteur %d" % i)
