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
	var provided: Node3D = Figure.model("hero-" + people_id, MODEL_HEIGHT, false)   # modèle fourni (assets/models/hero-<peuple>.glb) : figé, sans animation
	if provided != null:
		provided.position.y = 0.16
		provided.name = "Hero"
		root.add_child(provided)
		return root
	var fig: Node3D = Figure.build_recipe(RECIPES.get(people_id, RECIPES["nains"]), people_id)
	fig.position.y = 0.16
	fig.name = "Hero"
	root.add_child(fig)
	_extra(fig, people_id, col)
	return root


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
