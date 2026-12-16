## Héros de peuple en formes simples (modèle provisoire en attendant les modèles 3D du catalogue) : posé sur la capitale, il ne bouge pas.
## Un socle hexagonal aux couleurs du peuple, un personnage deux fois plus imposant qu'une créature, un accessoire propre au peuple.
extends RefCounted

const Figure = preload("res://visual/figure.gd")

const HERO_SCALE := 1.9
const MODEL_HEIGHT := 3.1   # hauteur d'un modèle de héros fourni, dans le repère d'une figurine (≈ 1,6)

## Recette de chaque héros (corps, coiffe, accessoire) : voir le catalogue « Héros de peuple ».
const RECIPES := {
	"sylvains": {"body": "slim", "head": "leaf", "gear": "staff", "scale": HERO_SCALE},
	"fermiers": {"body": "round", "head": "straw", "gear": "scythe", "scale": HERO_SCALE},
	"nains": {"body": "broad", "head": "crown", "gear": "hammer", "scale": 1.6},
	"nomades": {"body": "slim", "head": "hood", "gear": "staff", "scale": HERO_SCALE},
	"marchands": {"body": "round", "head": "hat", "gear": "sack", "scale": HERO_SCALE},
	"orques": {"body": "broad", "head": "horns", "gear": "axe", "scale": 2.1},
}

const BASE_RADIUS := 0.95


static func build(people_id: String) -> Node3D:
	var root := Node3D.new()
	var col: Color = Figure.accent(people_id)
	# socle hexagonal (pointes en haut comme les cases)
	var plate := CylinderMesh.new()
	plate.top_radius = BASE_RADIUS
	plate.bottom_radius = BASE_RADIUS * 1.06
	plate.height = 0.12
	plate.radial_segments = 6
	var pm: MeshInstance3D = Figure._add(root, plate, col.darkened(0.35), Vector3(0, 0.06, 0), Vector3(0, PI / 6.0, 0))
	pm.name = "Base"
	var rim := CylinderMesh.new()
	rim.top_radius = BASE_RADIUS * 0.82
	rim.bottom_radius = BASE_RADIUS * 0.86
	rim.height = 0.05
	rim.radial_segments = 6
	Figure._add(root, rim, Color("#e5b83a"), Vector3(0, 0.14, 0), Vector3(0, PI / 6.0, 0))
	var provided: Node3D = Figure.model("hero-" + people_id, MODEL_HEIGHT, false)   # modèle fourni (assets/models/hero-<peuple>.glb ou .fbx)
	if provided != null:
		provided.position.y = 0.16
		provided.name = "Hero"
		root.add_child(provided)
		_setup_animations(root, people_id)
		return root
	var fig: Node3D = Figure.build_recipe(RECIPES.get(people_id, RECIPES["nains"]), people_id)
	fig.position.y = 0.16
	fig.name = "Hero"
	root.add_child(fig)
	_extra(fig, people_id, col)
	return root


# --- animations ----------------------------------------------------------------------------------------
## Un héros fourni peut jouer : « idle » (en boucle, par défaut), « death » (quand le joueur perd), « stomp » (il tape du pied quand il perd
## une créature), « cheer » (il lève les bras quand il en tue une), « point » (il tourne vers la case et la désigne du doigt quand le joueur pose
## une créature depuis sa main). Les animations viennent du modèle (reconnues à leur nom : idle, death /
## die, stomp, cheer / victory, point) et de fichiers `assets/models/anims/hero-<peuple>_<idle|death|stomp|cheer|point>.anim` (voir `tools/extract_anim.gd`).
## Sans animation fournie, un mouvement simple les remplace (chute, saut) ; sans « idle », le héros reste dans la pose du modèle.
const KINDS := ["idle", "death", "stomp", "cheer", "cheer2", "point"]   # « cheer2 » : seconde danse, tirée au hasard avec « cheer »
const ANIM_DIR := "res://assets/models/anims/"
const LOOPED := ["idle"]


## Genre (idle, death, stomp, cheer) d'une animation d'après son nom ; "" si inconnue.
static func kind_of(anim_name: String) -> String:
	var n: String = anim_name.to_lower()
	if n.contains("stomp"):
		return "stomp"
	if n.contains("death") or n.contains("dying") or n.contains("die") or n.contains("dead"):
		return "death"
	if n.contains("cheer") or n.contains("victory") or n.contains("celebr") or n.contains("raise") or n.contains("win"):
		return "cheer"
	if n.contains("point"):
		return "point"
	if n.contains("idle"):
		return "idle"
	return ""


static func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r: AnimationPlayer = _find_player(c)
		if r != null:
			return r
	return null


static func _setup_animations(root: Node3D, people_id: String) -> void:
	var model: Node = root.get_node("Hero")
	var ap: AnimationPlayer = _find_player(model)
	var kinds: Dictionary = {}   # genre -> nom d'animation dans le lecteur
	if ap != null:
		for n in ap.get_animation_list():
			var k: String = kind_of(n)
			if k != "" and not kinds.has(k):
				kinds[k] = n
		var lib: AnimationLibrary = ap.get_animation_library("")
		for k in KINDS:
			var path: String = "%shero-%s_%s.anim" % [ANIM_DIR, people_id, k]
			if lib != null and ResourceLoader.exists(path):
				var a: Animation = load(path)
				if a != null:
					lib.add_animation("hero_" + k, a.duplicate())
					kinds[k] = "hero_" + k
		for k in kinds:
			ap.get_animation(kinds[k]).loop_mode = Animation.LOOP_LINEAR if LOOPED.has(k) else Animation.LOOP_NONE
	root.set_meta("hero_anims", kinds)
	root.set_meta("hero_player", ap)
	if ap != null:
		ap.animation_finished.connect(func(_n: StringName) -> void: _back_to_idle(root))
		_back_to_idle(root)


## Retour à l'état de repos : l'animation « idle » en boucle, sinon la pose du modèle.
static func _back_to_idle(root: Node3D) -> void:
	var ap: AnimationPlayer = root.get_meta("hero_player") if root.has_meta("hero_player") else null
	if ap == null or not is_instance_valid(ap) or root.get_meta("hero_dead", false):
		return
	var kinds: Dictionary = root.get_meta("hero_anims", {})
	if kinds.has("idle"):
		ap.play(kinds.idle)
	else:
		ap.stop()
		for sk in root.find_children("*", "Skeleton3D", true, false):
			(sk as Skeleton3D).reset_bone_poses()


## Joue « stomp », « cheer » ou « death » ; renvoie la durée (secondes) de l'animation, ou 0 si aucune n'existe (mouvement de remplacement).
static func play(root: Node3D, kind: String) -> float:
	if not is_instance_valid(root) or root.get_meta("hero_dead", false):
		return 0.0
	if kind == "death":
		root.set_meta("hero_dead", true)
	var ap: AnimationPlayer = root.get_meta("hero_player") if root.has_meta("hero_player") else null
	var kinds: Dictionary = root.get_meta("hero_anims", {})
	if kind == "cheer" and kinds.has("cheer2") and randi() % 2 == 0:
		kind = "cheer2"   # danse de victoire tirée au hasard
	if ap != null and is_instance_valid(ap) and kinds.has(kind):
		ap.play(kinds[kind])
		return ap.get_animation(kinds[kind]).length
	_fallback(root, kind)
	return 0.0


## Mouvement de remplacement quand le modèle n'a pas l'animation.
static func _fallback(root: Node3D, kind: String) -> void:
	var hero: Node3D = root.get_node_or_null("Hero")
	if hero == null:
		return
	var tw: Tween = root.create_tween()
	var y0: float = hero.position.y
	match kind:
		"death":   # tombe en arrière
			tw.set_parallel(true)
			tw.tween_property(hero, "rotation:x", -PI / 2.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(hero, "position:y", y0 + 0.1, 0.9)
		"cheer":   # deux petits sauts
			for _i in 2:
				tw.tween_property(hero, "position:y", y0 + 0.35, 0.16).set_ease(Tween.EASE_OUT)
				tw.tween_property(hero, "position:y", y0, 0.16).set_ease(Tween.EASE_IN)
		"point":   # se penche vers la case visée
			tw.tween_property(hero, "rotation:x", 0.22, 0.2).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.5)
			tw.tween_property(hero, "rotation:x", 0.0, 0.25)
		"stomp":   # trépigne
			for _i in 3:
				tw.tween_property(hero, "rotation:z", 0.12, 0.07)
				tw.tween_property(hero, "rotation:z", -0.12, 0.07)
			tw.tween_property(hero, "rotation:z", 0.0, 0.07)


## Un détail propre au peuple, à hauteur d'épaule (le même repère que la figurine, avant mise à l'échelle).
static func _extra(fig: Node3D, people_id: String, col: Color) -> void:
	match people_id:
		"sylvains":   # pousse lumineuse dans la main gauche
			Figure._add(fig, Figure._sphere(0.1), Color("#8be28b"), Vector3(-0.42, 0.75, 0.18))
		"fermiers":   # gerbe de blé à la ceinture
			Figure._add(fig, Figure._cyl(0.0, 0.16, 0.34), Color("#e0b84a"), Vector3(0.3, 0.55, 0.2), Vector3(0.0, 0.0, 0.4))
		"nains":   # bouclier de pierre dans le dos
			Figure._add(fig, Figure._cyl(0.34, 0.34, 0.07), Color("#6b7a8c"), Vector3(0, 0.78, -0.34), Vector3(PI / 2.0, 0, 0))
		"nomades":   # voile turquoise sur les épaules
			Figure._add(fig, Figure._box(0.7, 0.1, 0.5), col.lightened(0.1), Vector3(0, 0.98, 0.0))
		"marchands":   # petite balance en laiton
			Figure._add(fig, Figure._cyl(0.01, 0.01, 0.3), Color("#d9b34a"), Vector3(-0.36, 0.75, 0.2))
			Figure._add(fig, Figure._box(0.3, 0.02, 0.02), Color("#d9b34a"), Vector3(-0.36, 0.9, 0.2))
		"orques":   # bannière noire plantée dans le dos
			Figure._add(fig, Figure._cyl(0.025, 0.025, 1.3), Color("#5a4630"), Vector3(0.0, 0.95, -0.4))
			Figure._add(fig, Figure._box(0.4, 0.5, 0.03), Color("#2a1f1f"), Vector3(0.22, 1.25, -0.4))
