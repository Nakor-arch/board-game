## Scène 3D de la table : plateau en bois (dessus, bord, épaisseur, pied), parquet, lumière et ombres,
## secteurs de peuple (shader sur le dessus) et figurines des serviteurs posées sur la table.
##
## Vue « assis à la table » : la caméra est basse (inclinée de `TILT_DEG` par rapport à la verticale), en perspective ;
## la table est une ellipse, le joueur d'en face est au fond. Unité du monde : le bord de la table a pour rayon `RIM_W`.
## La mise en page de `Sectors` (en « pixels de référence », table de 238 de rayon) se convertit par `ref_to_world`.
## La projection écran ↔ table est calculée ici, sans passer par la caméra : elle est testable sans rendu.
extends SubViewportContainer

const Art = preload("res://ui/art.gd")
const Figure = preload("res://visual/figure.gd")
const HeroFigure = preload("res://visual/hero_figure.gd")
const Sectors = preload("res://visual/sectors.gd")
const Board = preload("res://engine/board.gd")
const SECTOR_SHADER = preload("res://visual/table_top.gdshader")
const RIM_SHADER = preload("res://visual/rim_top.gdshader")

const TILT_DEG := 60.0          # inclinaison de la caméra par rapport à la verticale (90° = à hauteur de table)
const DIST_RATIO := 2.6         # distance de la caméra au centre de la table, en rayons du bord : la force de la perspective
const RIM_W := 1000.0           # rayon du bord de la table dans le monde
const REF_RIM := 238.0          # rayon du bord dans la mise en page de référence (`Sectors`)
const NODE_K := 3.2             # unités du monde par pixel d'un nœud de serviteur (au pied de son emplacement)
const FIGURE_SCALE := 34.0 * NODE_K   # unités du monde par unité de figurine (≈ 1,6 unité de haut)
const CANVAS := 2048.0          # unités « toile » du dessus (voir Sectors.TABLE)
const TOP_THICKNESS := 70.0     # épaisseur du plateau, en unités toile
const FLOOR_DEPTH := 900.0
const MAX_SECTORS := 4
const TILE_ROWS := ["sylvains", "fermiers", "nains", "nomades", "marchands", "orques"]   # rangées de la planche de tuiles (`table/hex_tiles`)

var vp: SubViewport
var cam: Camera3D
var table: Node3D
var top_material: ShaderMaterial
var rim_materials: Dictionary = {}   # côté ("mine", "top", "left", "right") -> matériau de la barre
var sun: DirectionalLight3D
var tilt_deg: float = TILT_DEG
var view_size: Vector2 = Vector2(1280, 720)
var s0: float = 0.4                          # pixels par unité du monde, au centre de la table
var off: Vector2 = Vector2.ZERO              # décalage du centre de la table par rapport au centre de la vue (pixels)
var rim_box: Rect2 = Rect2()                 # emprise du bord de la table à l'écran (repère de la vue)
var heroes: Dictionary = {}                  # id du joueur -> {holder, people}
var figures: Dictionary = {}                 # uid -> {holder, figure, ring, base, card_id, alpha}
var _sec: PackedVector4Array = PackedVector4Array()
var _col: PackedVector4Array = PackedVector4Array()


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#17110c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a89a88")
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)   # de haut, de la gauche et de l'avant
	sun.light_color = Color("#fff1da")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 4500.0
	vp.add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = 20.0
	cam.near = 200.0
	cam.far = 20000.0
	vp.add_child(cam)
	cam.current = true
	table = Node3D.new()
	vp.add_child(table)
	_build_table()
	_build_floor()
	_sec.resize(MAX_SECTORS)
	_col.resize(MAX_SECTORS)
	_push_sectors()
	set_view(view_size, Rect2(Vector2.ZERO, view_size))


# --- construction ----------------------------------------------------------------------------

func _std(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _build_table() -> void:
	var rim_outer: float = float(Sectors.TABLE.rim_outer)
	var surf: float = float(Sectors.TABLE.surface)
	# dessus : le bois marqueté de l'illustration, projeté à plat ; la grille hexagonale et les secteurs de peuple s'y dessinent
	var top := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(surf * 2.0, TOP_THICKNESS, surf * 2.0)
	top.mesh = box
	top.position = Vector3(0, -TOP_THICKNESS / 2.0, 0)
	top_material = ShaderMaterial.new()
	top_material.shader = SECTOR_SHADER
	var wood: Texture2D = Art.texture("table", "surface")
	if wood != null:
		top_material.set_shader_parameter("wood", wood)
	var tiles: Texture2D = Art.texture("table", "hex_tiles")
	if tiles != null:
		top_material.set_shader_parameter("tiles", tiles)
		top_material.set_shader_parameter("tile_rows", float(TILE_ROWS.size()))
		top_material.set_shader_parameter("use_tiles", 1.0)
	top.material_override = top_material
	table.add_child(top)
	# bord : quatre barres de bois sombre qui dépassent un peu du dessus
	var band: float = rim_outer - surf
	var ry: float = 8.0 - 56.0 / 2.0   # le haut de la barre dépasse de 8 unités du dessus
	var strips: Texture2D = Art.texture("table", "border_strips")
	var corner_art: Texture2D = Art.texture("table", "border_corners")
	var pair_art: Texture2D = Art.texture("table", "border_pairs")
	for side in [["mine", Vector3(rim_outer * 2.0, 56.0, band), Vector3(0, ry, surf + band / 2.0), 1.0, 1.0], ["top", Vector3(rim_outer * 2.0, 56.0, band), Vector3(0, ry, -(surf + band / 2.0)), 1.0, -1.0],
			["right", Vector3(band, 56.0, surf * 2.0), Vector3(surf + band / 2.0, ry, 0), 0.0, 1.0], ["left", Vector3(band, 56.0, surf * 2.0), Vector3(-(surf + band / 2.0), ry, 0), 0.0, -1.0]]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = side[1]
		bar.mesh = bm
		bar.position = side[2]
		var mat := ShaderMaterial.new()
		mat.shader = RIM_SHADER
		mat.set_shader_parameter("along_x", side[3])
		mat.set_shader_parameter("outward", side[4])
		mat.set_shader_parameter("band", band)
		mat.set_shader_parameter("height", 56.0)
		mat.set_shader_parameter("inner_len", surf if side[3] > 0.5 else 0.0)   # les barres du haut et du bas portent les pièces d'angle
		mat.set_shader_parameter("module", band * 1024.0 / 192.0)   # la bande garde ses proportions (1024 × 192)
		mat.set_shader_parameter("rows", float(TILE_ROWS.size() + 1))
		mat.set_shader_parameter("row", float(TILE_ROWS.size()))
		if strips != null:
			mat.set_shader_parameter("strips", strips)
			if pair_art != null:
				mat.set_shader_parameter("pairs", pair_art)
				mat.set_shader_parameter("use_pairs", 1.0)
			if corner_art != null:
				mat.set_shader_parameter("corners", corner_art)
			mat.set_shader_parameter("use_strips", 1.0)
		bar.material_override = mat
		rim_materials[side[0]] = mat
		table.add_child(bar)
	# tranche du plateau, jupe et pied
	var apron := MeshInstance3D.new()
	var ab := BoxMesh.new()
	ab.size = Vector3((rim_outer - 4.0) * 2.0, TOP_THICKNESS + 40.0, (rim_outer - 4.0) * 2.0)
	apron.mesh = ab
	apron.position = Vector3(0, -(TOP_THICKNESS + 40.0) / 2.0 - 6.0, 0)
	apron.material_override = _std(Color("#4b2f1a"), 0.5)
	table.add_child(apron)
	var foot := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 150.0
	fc.bottom_radius = 260.0
	fc.height = FLOOR_DEPTH - TOP_THICKNESS
	foot.mesh = fc
	foot.position = Vector3(0, -(TOP_THICKNESS + 40.0) - (FLOOR_DEPTH - TOP_THICKNESS) / 2.0, 0)
	foot.material_override = _std(Color("#3d2616"), 0.6)
	table.add_child(foot)


func _build_floor() -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40000, 40000)
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(0, -FLOOR_DEPTH * 1.02, 0)
	var m := StandardMaterial3D.new()
	var room: Texture2D = Art.texture("table", "room")
	if room != null:
		m.albedo_texture = room
		m.uv1_scale = Vector3(20, 20, 1)
		m.albedo_color = Color(0.7, 0.66, 0.62)
	else:
		m.albedo_color = Color("#2a1d14")
	m.roughness = 0.8
	floor_mesh.material_override = m
	floor_mesh.name = "Floor"
	vp.add_child(floor_mesh)


# --- caméra et projection ---------------------------------------------------------------------

func dist() -> float:
	return DIST_RATIO * RIM_W


func focal_px() -> float:
	return s0 * dist()


## Axes de la caméra dans le monde : x = droite, y = haut de l'écran, z = vers l'arrière de la caméra.
func cam_basis() -> Basis:
	var t: float = deg_to_rad(tilt_deg)
	return Basis(Vector3(1, 0, 0), Vector3(0, sin(t), -cos(t)), Vector3(0, cos(t), sin(t)))


func cam_position() -> Vector3:
	var b: Basis = cam_basis()
	return b.z * dist() - b.x * (off.x / s0) + b.y * (off.y / s0)


## Convertit un point de la mise en page de référence (relatif au centre de la table, y vers le bas) en point du monde.
static func ref_to_world(v: Vector2) -> Vector3:
	var u: float = RIM_W / REF_RIM
	return Vector3(v.x * u, 0.0, v.y * u)


## Pixels de la vue par unité du monde, à l'endroit du point `world` (la perspective rapetisse le fond de la table).
func screen_scale_at(world: Vector3) -> float:
	var rel: Vector3 = cam_basis().transposed() * (world - cam_position())
	return focal_px() / -rel.z


func _rim_points(height: float) -> Array:   # contour carré du bord, 16 points par côté
	var pts: Array = []
	for i in 16:
		var t: float = -RIM_W + 2.0 * RIM_W * i / 16.0
		pts.append(Vector3(t, height, RIM_W))
		pts.append(Vector3(RIM_W, height, -t))
		pts.append(Vector3(-t, height, -RIM_W))
		pts.append(Vector3(-RIM_W, height, t))
	return pts


func _bbox_of(points: Array) -> Rect2:
	var r := Rect2(project(points[0]), Vector2.ZERO)
	for p in points:
		r = r.expand(project(p))
	return r


## Place la table pour que son emprise (bord et tranche) remplisse au mieux `target` (repère de la vue), sans la déformer.
func set_view(size_px: Vector2, target: Rect2) -> void:
	view_size = Vector2(maxf(size_px.x, 1.0), maxf(size_px.y, 1.0))
	var k: float = RIM_W / float(Sectors.TABLE.rim_outer)
	table.scale = Vector3.ONE * k
	var side: float = -(TOP_THICKNESS + 46.0) * k   # bas de la tranche du plateau
	var pts: Array = _rim_points(0.0) + _rim_points(side)
	s0 = 1.0
	off = Vector2.ZERO
	var b: Rect2 = _bbox_of(pts)
	s0 = maxf(minf(target.size.x / b.size.x, target.size.y / b.size.y), 0.0001)
	for _i in 3:   # le décalage latéral de la caméra déplace un peu différemment chaque profondeur : quelques passes
		var cur: Rect2 = _bbox_of(pts)
		off += target.get_center() - cur.get_center()
	rim_box = _bbox_of(_rim_points(0.0))
	var floor_mesh: Node = vp.get_node_or_null("Floor")
	if floor_mesh != null:
		floor_mesh.position.y = -(FLOOR_DEPTH + 46.0) * k
	cam.fov = rad_to_deg(2.0 * atan((view_size.y / 2.0) / focal_px()))
	cam.transform = Transform3D(cam_basis(), cam_position())
	for uid in figures:
		_place(figures[uid])


## Point du plan horizontal y = `height` que l'on voit au pixel `px` (repère de la vue).
func plane_point(px: Vector2, height: float = 0.0) -> Vector3:
	var f: float = focal_px()
	var dir: Vector3 = cam_basis() * Vector3((px.x - view_size.x / 2.0) / f, -(px.y - view_size.y / 2.0) / f, -1.0)
	var o: Vector3 = cam_position()
	return o + dir * ((height - o.y) / dir.y)


## Pixel de la vue où l'on voit le point `world`.
func project(world: Vector3) -> Vector2:
	var rel: Vector3 = cam_basis().transposed() * (world - cam_position())
	var f: float = focal_px()
	return Vector2(view_size.x / 2.0 + f * rel.x / -rel.z, view_size.y / 2.0 - f * rel.y / -rel.z)


# --- secteurs -------------------------------------------------------------------------------

## entries : [{start, width, color, flash, people}] (au plus 4 ; `people` choisit la tuile des cases) ; une entrée absente laisse le bois nu.
func set_sectors(entries: Array) -> void:
	for i in MAX_SECTORS:
		if i < entries.size():
			var e: Dictionary = entries[i]
			_sec[i] = Vector4(float(e.start), float(e.width), float(e.get("flash", 0.0)), 1.0 + float(maxi(0, TILE_ROWS.find(str(e.get("people", ""))))))
			var c: Color = e.color
			_col[i] = Vector4(c.r, c.g, c.b, 1.0)
		else:
			_sec[i] = Vector4(0, 0, 0, 0)
			_col[i] = Vector4(1, 1, 1, 1)
	_push_sectors()
	_push_borders(entries)


## Chaque côté de la table prend la bande de bordure du peuple dont le secteur couvre son milieu ; si aucun ne le couvre (le milieu tombe
## à la frontière de deux secteurs, ex. les côtés d'une partie à 2), chaque moitié du côté prend la bande du peuple dont le secteur la couvre
## (le neutre s'il n'y en a pas). `rows_for_sides` : côté -> [rangée de la première moitié, rangée de la seconde].
func _push_borders(entries: Array) -> void:
	var rows: Dictionary = rows_for_sides(entries)
	for side in rows:
		if rim_materials.has(side):
			rim_materials[side].set_shader_parameter("row", float(rows[side][0]))
			rim_materials[side].set_shader_parameter("row2", float(rows[side][1]))
	# équerres d'angle : le bras vertical vient de la barre voisine (côté de l'écran : le fond avec la barre du haut, le devant avec la barre « mine »)
	if rim_materials.has("top") and rim_materials.has("mine"):
		rim_materials["top"].set_shader_parameter("corner_a_neg", float(rows["left"][0]))
		rim_materials["top"].set_shader_parameter("corner_a_pos", float(rows["right"][0]))
		rim_materials["mine"].set_shader_parameter("corner_a_neg", float(rows["left"][1]))
		rim_materials["mine"].set_shader_parameter("corner_a_pos", float(rows["right"][1]))


static func rows_for_sides(entries: Array) -> Dictionary:
	# milieu du côté et milieux de ses deux moitiés (la première = coordonnée négative le long de la barre : gauche, ou haut de l'écran)
	var pts: Dictionary = {"top": [Vector2(0, -1), Vector2(-0.5, -1), Vector2(0.5, -1)], "mine": [Vector2(0, 1), Vector2(-0.5, 1), Vector2(0.5, 1)],
			"left": [Vector2(-1, 0), Vector2(-1, -0.5), Vector2(-1, 0.5)], "right": [Vector2(1, 0), Vector2(1, -0.5), Vector2(1, 0.5)]}
	var out: Dictionary = {}
	for side in pts:
		var whole: int = _row_at(entries, pts[side][0])
		if whole < TILE_ROWS.size():
			out[side] = [whole, whole]
		else:
			out[side] = [_row_at(entries, pts[side][1]), _row_at(entries, pts[side][2])]
	return out


## Rangée de tuiles du secteur strictement autour du point `p` (0° en haut de l'écran, sens horaire) ; le neutre sinon.
static func _row_at(entries: Array, p: Vector2) -> int:
	var ang: float = fposmod(rad_to_deg(atan2(p.x, -p.y)), 360.0)
	for e in entries:
		var t: float = fposmod(ang - float(e.start), 360.0)
		if t > 0.01 and t < float(e.width) - 0.01 and TILE_ROWS.has(str(e.get("people", ""))):
			return TILE_ROWS.find(str(e.people))
	return TILE_ROWS.size()


## Case survolée : `px` = pixel de la vue ; null = aucune. La case s'éclaircit sur le dessus.
func set_hover(px: Variant) -> void:
	if px == null:
		top_material.set_shader_parameter("hover_on", 0.0)
		return
	var w: Vector3 = plane_point(px)
	var k: float = RIM_W / float(Sectors.TABLE.rim_outer)
	var half: float = float(Sectors.TABLE.surface) * k
	top_material.set_shader_parameter("hover", Vector2(w.x, w.z) / k)
	top_material.set_shader_parameter("hover_on", 1.0 if absf(w.x) <= half and absf(w.z) <= half else 0.0)


# --- cases du mode territoire ---------------------------------------------------------------

const GRID_W := 40
const GRID_H := 16
const KIND_VALUE := {"neutral": 0.0, "terraforming": 0.33, "terraformed": 0.66, "capital": 1.0}
const HL_VALUE := {"": 0.0, "place": 0.33, "move": 0.66, "attack": 1.0}

var _cells_col: Image
var _cells_fx: Image
var _cells_ready: bool = false


## Texel de la texture de données pour la case de centre `c` (pixels de référence) : demi-colonne et rangée de la grille.
static func texel_of(c: Vector2) -> Vector2i:
	return Vector2i(int(round(c.x / Sectors.HEX_W * 2.0)) + GRID_W / 2, int(round(c.y / Sectors.HEX_ROW)) + GRID_H / 2)


## items : un par case de `Board` (même ordre) : {kind, color, people, hl} ; kind "neutral" = case nue. Active l'affichage par case.
func set_cells(items: Array) -> void:
	if not _cells_ready:
		_cells_col = Image.create(GRID_W, GRID_H, false, Image.FORMAT_RGBA8)
		_cells_fx = Image.create(GRID_W, GRID_H, false, Image.FORMAT_RGBA8)
		_cells_ready = true
	_cells_col.fill(Color(0, 0, 0, 0))
	_cells_fx.fill(Color(0, 0, 0, 0))
	for i in items.size():
		var it: Dictionary = items[i]
		var t: Vector2i = texel_of(Board.center(i))
		if t.x < 0 or t.y < 0 or t.x >= GRID_W or t.y >= GRID_H:
			continue
		var kind: String = str(it.get("kind", "neutral"))
		var row: int = TILE_ROWS.find(str(it.get("people", ""))) if kind != "neutral" else -1
		var c: Color = it.get("color", Color(1, 1, 1))
		_cells_col.set_pixel(t.x, t.y, Color(c.r, c.g, c.b, float(row + 1) / 8.0 if row >= 0 else 0.0))
		_cells_fx.set_pixel(t.x, t.y, Color(KIND_VALUE.get(kind, 0.0), HL_VALUE.get(str(it.get("hl", "")), 0.0), 0.0, 1.0))
	top_material.set_shader_parameter("cell_col", ImageTexture.create_from_image(_cells_col))
	top_material.set_shader_parameter("cell_fx", ImageTexture.create_from_image(_cells_fx))
	top_material.set_shader_parameter("grid_size", Vector2(GRID_W, GRID_H))
	top_material.set_shader_parameter("use_cells", 1.0)


## Temps (secondes) pour la pulsation des cases jouables.
func set_pulse(t: float) -> void:
	top_material.set_shader_parameter("pulse", t)


## Case de `Board` sous le pixel `px` de la vue, ou -1 s'il n'y en a pas.
func cell_at(px: Vector2) -> int:
	var w: Vector3 = plane_point(px)
	var u: float = RIM_W / REF_RIM
	var ref := Vector2(w.x / u, w.z / u)
	var best: int = -1
	var best_d: float = Sectors.HEX_W * 0.58
	for i in Board.count():
		var d: float = ref.distance_to(Board.center(i))
		if d < best_d:
			best_d = d
			best = i
	return best


func _push_sectors() -> void:
	top_material.set_shader_parameter("sec", _sec)
	top_material.set_shader_parameter("col", _col)
	top_material.set_shader_parameter("radius", float(Sectors.TABLE.surface) / float(Sectors.TABLE.canvas))
	top_material.set_shader_parameter("hex_w", Sectors.HEX_W * float(Sectors.TABLE.rim_outer) / REF_RIM)   # largeur d'une case, en unités de la toile


# --- figurines ------------------------------------------------------------------------------

## items : [{uid, card_id, people, foot (pixel de la vue), scale, alpha, ring}] — l'état courant des serviteurs visibles.
## Les figurines absentes de la liste disparaissent (elles se réduisent en un instant).
func sync_minions(items: Array) -> void:
	var seen: Dictionary = {}
	for it in items:
		seen[it.uid] = true
		var f: Dictionary = figures.get(it.uid, {})
		if f.is_empty() or f.card_id != it.card_id:
			if not f.is_empty():
				f.holder.free()
			f = _make_figure(it)
			figures[it.uid] = f
		f.foot = it.foot
		f.scale = float(it.scale)
		_place(f)
		_style(f, float(it.alpha), str(it.get("ring", "")))
	for uid in figures.keys():
		if not seen.has(uid):
			var f2: Dictionary = figures[uid]
			figures.erase(uid)
			_fade_out(f2.holder)


## items : [{id, people, ref (case de la capitale, pixels de référence)}] — un héros par joueur en vie, posé sur sa capitale ; il ne bouge pas.
func set_heroes(items: Array) -> void:
	var seen: Dictionary = {}
	for it in items:
		seen[it.id] = true
		var h: Dictionary = heroes.get(it.id, {})
		if h.is_empty() or h.people != it.people:
			if not h.is_empty():
				h.holder.free()
			var holder := Node3D.new()
			holder.add_child(HeroFigure.build(str(it.people)))
			vp.add_child(holder)
			h = {"holder": holder, "people": it.people}
			heroes[it.id] = h
		var w: Vector3 = ref_to_world(it.ref)
		h.holder.position = w
		h.holder.scale = Vector3.ONE * FIGURE_SCALE
		if Vector2(w.x, w.z).length() > 1.0:   # il regarde le centre de la table
			h.holder.rotation.y = atan2(-w.x, -w.z)
	for id in heroes.keys():
		if not seen.has(id):
			heroes[id].holder.free()
			heroes.erase(id)


func _make_figure(it: Dictionary) -> Dictionary:
	var holder := Node3D.new()
	var fig: Node3D = Figure.build(it.card_id)
	holder.add_child(fig)
	var accent: Color = Figure.accent(it.get("people"))
	var base := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.46
	bc.bottom_radius = 0.5
	bc.height = 0.1
	bc.radial_segments = 24
	base.mesh = bc
	base.position.y = 0.05
	var owner_color: Color = Figure.accent(it.get("owner_people")) if it.get("owner_people") != null else accent
	base.material_override = _std(owner_color.darkened(0.15), 0.5)
	holder.add_child(base)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.52
	tm.outer_radius = 0.62
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.scale = Vector3(1, 0.3, 1)
	ring.position.y = 0.06
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.visible = false
	holder.add_child(ring)
	fig.position.y = 0.1
	vp.add_child(holder)
	return {"holder": holder, "figure": fig, "base": base, "ring": ring, "card_id": it.card_id, "foot": it.foot, "scale": 1.0, "alpha": 1.0, "ring_kind": ""}


func _place(f: Dictionary) -> void:
	var holder: Node3D = f.holder
	holder.position = plane_point(f.foot)
	var p := Vector2(holder.position.x, holder.position.z)
	if p.length() > 1.0:   # la figurine regarde le centre de la table (sa face est +z)
		f.figure.rotation.y = atan2(-p.x, -p.y)
	holder.scale = Vector3.ONE * (FIGURE_SCALE * maxf(float(f.scale), 0.01))


const RING_COLORS := {"ready": Color("#4ade80"), "selected": Color("#fbbf24"), "target": Color("#f87171")}


func _style(f: Dictionary, alpha: float, ring: String) -> void:
	if ring != f.ring_kind:
		f.ring_kind = ring
		var r: MeshInstance3D = f.ring
		r.visible = RING_COLORS.has(ring)
		if r.visible:
			r.material_override.albedo_color = RING_COLORS[ring]
	var a: float = clampf(alpha, 0.0, 1.0)
	if absf(a - float(f.alpha)) > 0.02:
		f.alpha = a
		_set_transparency(f.holder, 1.0 - a)


static func _set_transparency(n: Node, tr: float) -> void:
	if n is GeometryInstance3D:
		n.transparency = tr
	for c in n.get_children():
		_set_transparency(c, tr)


func _fade_out(holder: Node3D) -> void:
	if not is_instance_valid(holder):
		return
	var tw: Tween = holder.create_tween()
	tw.tween_property(holder, "scale", Vector3.ONE * 0.01, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(holder.queue_free)
