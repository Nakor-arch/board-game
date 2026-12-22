## Construit un personnage 3D « figurine de jeu de plateau » à partir d'une recette (formes simples, matériaux unis).
## Hauteur ≈ 1,6 unité, pieds sur y = 0, centré sur x = 0.
extends RefCounted

const Cards = preload("res://engine/cards.gd")
const Recipes = preload("res://visual/figure_recipes.gd")
const Peoples = preload("res://engine/peoples.gd")

const NEUTRAL := Color("#78828f")
const SKIN := {
	"sylvains": Color("#b9d6a0"), "fermiers": Color("#e8b98f"), "nains": Color("#d9a07a"),
	"nomades": Color("#c08a5c"), "marchands": Color("#e3b48c"), "orques": Color("#7fa05a"),
}
const SKIN_DEFAULT := Color("#e0b48f")
const METAL := Color("#aab2bd")
const WOOD := Color("#8a5a2b")
const DARK := Color("#3a2f26")

const BODY_DIMS := {  # {radius torse, hauteur torse, rayon bras}
	"slim": Vector3(0.22, 0.62, 0.07), "normal": Vector3(0.27, 0.66, 0.085),
	"broad": Vector3(0.34, 0.7, 0.11), "round": Vector3(0.38, 0.62, 0.1),
}


static func accent(people_id: Variant) -> Color:
	if people_id != null and Peoples.IDENTITY.has(people_id):
		return Color(Peoples.IDENTITY[people_id].color)
	return NEUTRAL


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.75
	return m


static func _add(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0 + 0.001)
	c.radial_segments = 16
	c.rings = 4
	return c


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 16
	return c


## Modèle 3D fourni (`assets/models/<id>.glb`), sinon null : la figurine est alors construite en formes simples (`build`).
const MODEL_ROOT := "res://assets/models/"
const MODEL_HEIGHT := 1.7   # hauteur affichée d'un modèle fourni, quelle que soit son échelle d'origine
const MODEL_IDLE := "Idle_7"
const MODEL_IDLE_ALT := "dog_dog_over"   # repos propre à la louve (quadrupède, debout), sinon première « Idle* »
## Recalage des modèles dont la pose animée est décalée de l'enveloppe au repos (quadrupède plus long que haut) :
## « shift » en fractions de la hauteur (z = avant du modèle), « scale » = réduction pour tenir sur le socle.
const MODEL_FIT := {"louve-des-bois": {"shift": Vector3(0.0, -0.12, -0.25), "scale": 0.75}}


static func model(card_id: String, height: float = MODEL_HEIGHT, animate: bool = true) -> Node3D:
	var path: String = "%s%s.glb" % [MODEL_ROOT, card_id]
	if not ResourceLoader.exists(path):
		path = "%s%s.fbx" % [MODEL_ROOT, card_id]   # modèle fourni en FBX (textures à côté)
		if not ResourceLoader.exists(path):
			return null
	var scene: PackedScene = load(path)
	if scene == null:
		return null
	var inst: Node3D = scene.instantiate()
	var box: AABB = _bounds(inst)
	var root := Node3D.new()
	var fig := Node3D.new()
	root.add_child(fig)
	fig.add_child(inst)
	var k: float = height / maxf(box.size.y, 0.001)
	inst.scale = Vector3.ONE * k
	inst.position = Vector3(-(box.position.x + box.size.x / 2.0) * k, -box.position.y * k, -(box.position.z + box.size.z / 2.0) * k)
	if MODEL_FIT.has(card_id):
		inst.position += MODEL_FIT[card_id].shift * height
		fig.scale = Vector3.ONE * float(MODEL_FIT[card_id].scale)
	_soften(inst)
	var ap: AnimationPlayer = _find_player(inst)
	var idle_file: String = "%sanims/%s_idle.anim" % [MODEL_ROOT, card_id]   # repos reporté d'un autre modèle (tools/retarget_anim.gd)
	if ap != null and animate and ResourceLoader.exists(idle_file):
		var lib: AnimationLibrary = ap.get_animation_library("")
		if lib != null and not lib.has_animation("Idle_file"):
			lib.add_animation("Idle_file", (load(idle_file) as Animation).duplicate())
	if ap != null and animate:
		var idle: String = "Idle_file" if ap.has_animation("Idle_file") else _idle_name(ap)
		if idle != "":
			ap.get_animation(idle).loop_mode = Animation.LOOP_LINEAR
			ap.play(idle)
	return root


## Le glTF est métallique par défaut : sans reflets d'environnement il apparaît noir sur la table. On le ramène à un métal mat.
static func _soften(n: Node) -> void:
	if n is MeshInstance3D and n.mesh != null:
		for i in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(i)
			if m is StandardMaterial3D:
				var c: StandardMaterial3D = m.duplicate()
				c.metallic = 0.0
				c.roughness = 1.0
				n.set_surface_override_material(i, c)
	for c in n.get_children():
		_soften(c)


## Animation de repos d'un modèle : « Idle_7 » si elle existe, sinon la première dont le nom commence par « Idle ».
static func _idle_name(ap: AnimationPlayer) -> String:
	if ap.has_animation(MODEL_IDLE):
		return MODEL_IDLE
	if ap.has_animation(MODEL_IDLE_ALT):
		return MODEL_IDLE_ALT
	for n in ap.get_animation_list():
		if String(n).begins_with("Idle"):
			return String(n)
	return ""


static func _bounds(n: Node) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [[n, Transform3D.IDENTITY]]   # [nœud, transformation de ses parents jusqu'à `n` inclus] : fonctionne hors de l'arbre
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var x: Node = it[0]
		var xf: Transform3D = it[1]
		if x is Node3D and x != n:
			xf = xf * (x as Node3D).transform   # un FBX met souvent l'échelle (×100) et l'axe vertical sur son armature
		if x is MeshInstance3D and x.mesh != null:
			var b: AABB = xf * (x as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
		for c in x.get_children():
			stack.append([c, xf])
	return box


static func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r: AnimationPlayer = _find_player(c)
		if r != null:
			return r
	return null


static func build(card_id: String) -> Node3D:
	var provided: Node3D = model(card_id, MODEL_HEIGHT * float(Recipes.for_card(card_id).get("scale", 1.0)))   # la taille suit la recette de la carte (Colosse, Géant plus grands)
	if provided != null:
		return provided
	var card: Dictionary = Cards.CARDS.get(card_id, {})
	return build_recipe(Recipes.for_card(card_id), card.get("peopleId"))


## Personnage construit à partir d'une recette (utilisé aussi par les héros de peuple).
static func build_recipe(r: Dictionary, people: Variant) -> Node3D:
	var col: Color = accent(people)
	var skin: Color = SKIN.get(people, SKIN_DEFAULT)
	var dims: Vector3 = BODY_DIMS[r.body]
	var root := Node3D.new()
	var fig := Node3D.new()   # tout ce qui suit est mis à l'échelle et penché ensemble
	root.add_child(fig)
	fig.scale = Vector3.ONE * float(r.get("scale", 1.0))
	fig.rotation.x = float(r.get("lean", 0.0))
	# pieds et torse
	var leg_y: float = 0.1
	for sx in [-1, 1]:
		_add(fig, _sphere(0.11), DARK, Vector3(sx * dims.x * 0.45, leg_y, 0.04), Vector3.ZERO, Vector3(1, 0.7, 1.3))
	var torso_y: float = leg_y + 0.12 + dims.y / 2.0
	_add(fig, _capsule(dims.x, dims.y), col, Vector3(0, torso_y, 0))
	# ceinture
	_add(fig, _cyl(dims.x * 1.02, dims.x * 1.02, 0.07), DARK, Vector3(0, leg_y + 0.22, 0))
	# tête
	var head_r: float = 0.27
	var head_y: float = torso_y + dims.y / 2.0 + dims.x * 0.55 + head_r * 0.6
	_add(fig, _sphere(head_r), skin, Vector3(0, head_y, 0))
	for sx in [-1, 1]:   # yeux
		_add(fig, _sphere(0.035), DARK, Vector3(sx * 0.09, head_y + 0.02, head_r * 0.9))
	_headgear(fig, r.head, head_y, head_r, col, skin)
	# bras : gauche le long du corps, droit tient l'accessoire
	var arm_y: float = torso_y + dims.y * 0.15
	var ax: float = dims.x + dims.z * 0.6
	_add(fig, _capsule(dims.z, 0.4), col, Vector3(-ax, arm_y, 0.02), Vector3(0, 0, 0.15))
	_add(fig, _sphere(dims.z * 1.15), skin, Vector3(-ax - 0.04, arm_y - 0.22, 0.02))
	_add(fig, _capsule(dims.z, 0.4), col, Vector3(ax, arm_y, 0.05), Vector3(-0.5, 0, -0.15))
	var hand := Vector3(ax + 0.03, arm_y - 0.15, 0.22)
	_add(fig, _sphere(dims.z * 1.15), skin, hand)
	_gear(fig, r.gear, hand, col, dims, torso_y)
	return root


static func _headgear(p: Node3D, kind: String, hy: float, hr: float, col: Color, skin: Color) -> void:
	match kind:
		"helmet":
			_add(p, _sphere(hr * 1.08), METAL, Vector3(0, hy + hr * 0.18, 0), Vector3.ZERO, Vector3(1, 0.62, 1))
			_add(p, _box(0.06, 0.2, 0.06), METAL, Vector3(0, hy + hr * 0.25, hr * 0.95))   # nasal
		"hood":
			_add(p, _sphere(hr * 1.12), col.darkened(0.25), Vector3(0, hy + hr * 0.1, -0.04), Vector3.ZERO, Vector3(1, 0.95, 1))
			_add(p, _sphere(hr * 0.8), skin, Vector3(0, hy - 0.02, hr * 0.35))
		"horns":
			for sx in [-1, 1]:
				_add(p, _cyl(0.0, 0.07, 0.3), Color("#ece3cf"), Vector3(sx * hr * 0.75, hy + hr * 0.85, 0), Vector3(0, 0, -sx * 0.6))
		"hat":
			_add(p, _cyl(hr * 1.45, hr * 1.45, 0.05), col.darkened(0.3), Vector3(0, hy + hr * 0.7, 0))
			_add(p, _cyl(hr * 0.7, hr * 0.85, 0.3), col.darkened(0.3), Vector3(0, hy + hr * 0.95, 0))
		"crown":
			_add(p, _cyl(hr * 0.82, hr * 0.82, 0.14), Color("#e5b83a"), Vector3(0, hy + hr * 0.82, 0))
			for i in 5:
				var a: float = TAU * i / 5.0
				_add(p, _cyl(0.0, 0.06, 0.12), Color("#e5b83a"), Vector3(sin(a) * hr * 0.75, hy + hr * 1.0 + 0.1, cos(a) * hr * 0.75))
		"leaf":
			for i in 3:
				var a: float = TAU * i / 3.0
				_add(p, _sphere(0.13), Color("#3f9a55"), Vector3(sin(a) * 0.12, hy + hr * 0.95, cos(a) * 0.12), Vector3.ZERO, Vector3(0.6, 1.3, 0.6))
		"straw":
			_add(p, _cyl(hr * 1.5, hr * 1.5, 0.04), Color("#d9b867"), Vector3(0, hy + hr * 0.7, 0))
			_add(p, _cyl(hr * 0.75, hr * 0.8, 0.22), Color("#d9b867"), Vector3(0, hy + hr * 0.85, 0))


static func _gear(p: Node3D, kind: String, hand: Vector3, col: Color, dims: Vector3, torso_y: float) -> void:
	match kind:
		"shield":
			_add(p, _cyl(0.3, 0.3, 0.06), col.lightened(0.15), Vector3(-dims.x - 0.12, torso_y + 0.05, 0.22), Vector3(PI / 2.0, 0, 0.0))
			_add(p, _sphere(0.07), METAL, Vector3(-dims.x - 0.12, torso_y + 0.05, 0.27))
		"sword":
			_add(p, _box(0.07, 0.65, 0.03), METAL, hand + Vector3(0, 0.3, 0), Vector3(-0.25, 0, 0))
			_add(p, _box(0.2, 0.05, 0.05), WOOD, hand + Vector3(0, 0.0, 0))
		"axe":
			_add(p, _cyl(0.025, 0.025, 0.8), WOOD, hand + Vector3(0, 0.15, 0))
			_add(p, _box(0.3, 0.25, 0.05), METAL, hand + Vector3(0.12, 0.45, 0))
		"hammer":
			_add(p, _cyl(0.025, 0.025, 0.8), WOOD, hand + Vector3(0, 0.15, 0))
			_add(p, _box(0.34, 0.2, 0.2), METAL, hand + Vector3(0, 0.55, 0))
		"staff":
			_add(p, _cyl(0.025, 0.03, 1.2), WOOD, hand + Vector3(0.02, 0.25, 0))
			_add(p, _sphere(0.09), col.lightened(0.35), hand + Vector3(0.02, 0.9, 0))
		"lance":
			_add(p, _cyl(0.02, 0.025, 1.3), WOOD, hand + Vector3(0, 0.3, 0), Vector3(-0.2, 0, 0))
			_add(p, _cyl(0.0, 0.06, 0.22), METAL, hand + Vector3(0, 1.0, -0.2), Vector3(-0.2, 0, 0))
		"scythe":
			_add(p, _cyl(0.025, 0.025, 1.2), WOOD, hand + Vector3(0, 0.25, 0))
			_add(p, _box(0.38, 0.05, 0.03), METAL, hand + Vector3(-0.15, 0.85, 0), Vector3(0, 0, 0.35))
		"bow":
			_add(p, _cyl(0.02, 0.02, 0.8), WOOD, hand + Vector3(0.0, 0.1, 0.04), Vector3(0, 0, 0.2))
		"sack":
			_add(p, _sphere(0.2), Color("#a7814f"), hand + Vector3(0.12, -0.02, 0.05), Vector3.ZERO, Vector3(1, 1.1, 1))


## Empreinte textuelle de la structure (types de formes, positions arrondies) : sert à comparer deux constructions.
static func signature(n: Node) -> String:
	var s := ""
	if n is MeshInstance3D:
		var m: MeshInstance3D = n
		s += "%s@%s,%s" % [m.mesh.get_class(), str(m.position.snapped(Vector3.ONE * 0.001)), str(m.material_override.albedo_color)]
	for c in n.get_children():
		s += "[" + signature(c) + "]"
	return s
