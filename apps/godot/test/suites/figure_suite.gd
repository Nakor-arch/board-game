## Personnages 3D procéduraux : recettes complètes, construction déterministe, cache d'images.
extends RefCounted

const Cards = preload("res://engine/cards.gd")
const Recipes = preload("res://visual/figure_recipes.gd")
const Figure = preload("res://visual/figure.gd")
const Peoples = preload("res://engine/peoples.gd")
const H = preload("res://test/helpers.gd")


static func _minions() -> Array:
	var out: Array = []
	for id in Cards.CARDS:
		if Cards.CARDS[id].type == "minion":
			out.append(id)
	return out


static func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


## Boîte englobante dans le repère de la racine (le personnage n'est pas dans l'arbre : transformations locales cumulées).
static func _aabb(n: Node3D, xf: Transform3D = Transform3D.IDENTITY) -> AABB:
	var here: Transform3D = xf * n.transform
	var box := AABB()
	var has := false
	if n is MeshInstance3D:
		box = here * n.get_aabb()
		has = true
	for c in n.get_children():
		if c is Node3D:
			var cb: AABB = _aabb(c, here)
			if cb.size != Vector3.ZERO:
				box = cb if not has else box.merge(cb)
				has = true
	return box


static func run(t) -> void:
	_recipes(t)


static func _recipes(t) -> void:
	var ids: Array = _minions()
	t.ok(ids.size() >= 22, "au moins 22 serviteurs (%d)" % ids.size())
	for id in ids:
		var r: Dictionary = Recipes.for_card(id)
		t.ok(not r.is_empty(), "recette pour %s" % id)
		t.ok(Recipes.BODIES.has(r.get("body", "")), "%s : corps connu" % id)
		t.ok(Recipes.HEADS.has(r.get("head", "")), "%s : tête connue" % id)
		t.ok(Recipes.GEAR.has(r.get("gear", "")), "%s : accessoire connu" % id)
		t.ok(r.get("scale", 1.0) >= 0.7 and r.get("scale", 1.0) <= 1.4, "%s : échelle raisonnable" % id)
	t.ok(Recipes.for_card("inconnu").is_empty() == false, "carte inconnue : recette par défaut, jamais de plantage")
	# les serviteurs de Provocation portent un bouclier ; les Charge penchent en avant
	for id in ids:
		var kw: Array = Cards.CARDS[id].get("keywords", [])
		if kw.has("taunt"):
			t.ok(Recipes.for_card(id).gear == "shield" or Recipes.for_card(id).get("shield", false), "%s (Provocation) : bouclier" % id)
		if kw.has("charge"):
			t.ok(Recipes.for_card(id).get("lean", 0.0) > 0.0, "%s (Charge) : penche en avant" % id)
	# les recettes ne se ressemblent pas toutes : au moins 15 silhouettes distinctes
	var seen := {}
	for id in ids:
		var r: Dictionary = Recipes.for_card(id)
		seen["%s/%s/%s/%s" % [r.body, r.head, r.gear, r.get("scale", 1.0)]] = true
	t.ok(seen.size() >= 15, "silhouettes distinctes : %d" % seen.size())
	# construction
	for id in ids:
		var card: Dictionary = Cards.CARDS[id]
		var fig: Node3D = Figure.build(id)
		if Figure.model(id) != null:   # modèle 3D fourni : contrôles propres ci-dessous
			var mbox: AABB = _aabb(fig)
			if Figure.MODEL_FIT.has(id):   # modèle recalé à la main (quadrupède) : pose animée ≠ enveloppe au repos, contrôle de la taille seule
				t.ok(mbox.size.y > 0.5 and mbox.size.y < Figure.MODEL_HEIGHT * float(Recipes.for_card(id).get("scale", 1.0)), "%s : modèle recalé plus bas que le modèle normalisé" % id)
			else:
				t.ok(absf(mbox.size.y - Figure.MODEL_HEIGHT * float(Recipes.for_card(id).get("scale", 1.0))) < 0.05 and absf(mbox.position.y) < 0.05, "%s : modèle fourni à la hauteur et aux pieds au sol" % id)
			var pl: AnimationPlayer = Figure._find_player(fig)   # un modèle sans animation de repos reste figé
			t.ok(pl == null or Figure._idle_name(pl) == "" or pl.current_animation == Figure._idle_name(pl) or pl.current_animation == "Idle_file", "%s : modèle fourni en animation de repos si elle existe" % id)
			continue
		t.ok(fig != null and _meshes(fig).size() >= 4, "%s : figure construite (corps, tête, bras, pieds…)" % id)
		var box: AABB = _aabb(fig, Transform3D.IDENTITY)
		t.ok(box.size.y > 0.5 and box.size.y < 3.0 and absf(box.get_center().x) < 0.6, "%s : taille et centrage raisonnables" % id)
		# la couleur du peuple apparaît sur au moins un matériau
		var want: Color = Figure.accent(card.get("peopleId"))
		var found := false
		for m in _meshes(fig):
			var mat = m.material_override
			if mat is StandardMaterial3D and mat.albedo_color.is_equal_approx(want):
				found = true
		t.ok(found, "%s : couleur d'accent du peuple" % id)
		fig.free()
	# déterminisme : deux constructions identiques
	var a: Node3D = Figure.build("cavalier")
	var b: Node3D = Figure.build("cavalier")
	t.eq(Figure.signature(a), Figure.signature(b), "construction déterministe")
	a.free()
	b.free()
	# deux peuples, deux accents différents
	t.ok(Figure.accent("orques") != Figure.accent("nains"), "accents différents selon le peuple")
	t.ok(Figure.accent(null) != Figure.accent("orques"), "neutre distinct")
