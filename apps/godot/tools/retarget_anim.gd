## Reporte l'animation d'un héros sur le squelette d'un autre (os nommés pareil, poses de repos différentes) vers un fichier `.anim` :
##   godot --headless --path apps/godot -s res://tools/retarget_anim.gd -- <modèle source avec l'animation> <modèle cible> <sortie.anim> [animation source]
## Méthode : à chaque image (30/s), la rotation de chaque os est calculée dans le repère du modèle, relativement à sa pose de repos, puis réappliquée
## à la pose de repos de la cible (puis ramenée dans le repère du parent). Le bassin ne se déplace pas ; les os absents de la cible sont ignorés.
extends SceneTree

const FPS := 30.0


func _skeleton(root: Node) -> Skeleton3D:
	return root.find_children("*", "Skeleton3D", true, false)[0]


## Rotations globales (dans le repère du squelette) de tous les os pour des rotations locales données (nom d'os -> Quaternion ; repos sinon).
func _globals(sk: Skeleton3D, locals: Dictionary) -> Array:
	var out: Array = []
	out.resize(sk.get_bone_count())
	for i in sk.get_bone_count():   # les parents précèdent leurs enfants dans un squelette importé
		var q: Quaternion = locals.get(sk.get_bone_name(i), sk.get_bone_rest(i).basis.get_rotation_quaternion())
		var parent: int = sk.get_bone_parent(i)
		out[i] = (q if parent < 0 else (out[parent] as Quaternion) * q).normalized()
	return out


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("usage : retarget_anim.gd -- <source> <cible> <sortie.anim> [animation]")
		quit(1)
		return
	var src_root: Node = (load(args[0]) as PackedScene).instantiate()
	var dst_root: Node = (load(args[1]) as PackedScene).instantiate()
	var sk_s: Skeleton3D = _skeleton(src_root)
	var sk_d: Skeleton3D = _skeleton(dst_root)
	var ap: AnimationPlayer = src_root.find_children("*", "AnimationPlayer", true, false)[0]
	var anim_name: String = args[3] if args.size() > 3 else ap.get_animation_list()[0]
	var anim: Animation = ap.get_animation(anim_name)
	var rest_s: Array = _globals(sk_s, {})
	var rest_d: Array = _globals(sk_d, {})
	# piste de rotation de chaque os de la source
	var tracks: Dictionary = {}
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			tracks[str(anim.track_get_path(i)).get_slice(":", 1)] = i
	var base: String = str(dst_root.get_path_to(sk_d))
	var out := Animation.new()
	out.length = anim.length
	var shared: Array = []   # os de la cible présents dans la source, dans l'ordre du squelette
	for i in sk_d.get_bone_count():
		if sk_s.find_bone(sk_d.get_bone_name(i)) >= 0:
			shared.append(i)
	var idx: Dictionary = {}
	for i in shared:
		var j: int = out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(j, NodePath("%s:%s" % [base, sk_d.get_bone_name(i)]))
		idx[i] = j
	var frames: int = int(ceil(anim.length * FPS))
	for f in range(frames + 1):
		var t: float = minf(f / FPS, anim.length)
		var locals: Dictionary = {}
		for name in tracks:
			locals[name] = anim.rotation_track_interpolate(tracks[name], t)
		var g_s: Array = _globals(sk_s, locals)
		var g_d: Array = []
		g_d.resize(sk_d.get_bone_count())
		for i in sk_d.get_bone_count():
			var name: String = sk_d.get_bone_name(i)
			var rest_local: Quaternion = sk_d.get_bone_rest(i).basis.get_rotation_quaternion()
			var parent: int = sk_d.get_bone_parent(i)
			var local: Quaternion = rest_local
			var si: int = sk_s.find_bone(name)
			if si >= 0:
				var delta: Quaternion = (g_s[si] as Quaternion) * (rest_s[si] as Quaternion).inverse()
				var target_global: Quaternion = delta * (rest_d[i] as Quaternion)
				local = target_global if parent < 0 else (g_d[parent] as Quaternion).inverse() * target_global
			g_d[i] = (local if parent < 0 else (g_d[parent] as Quaternion) * local).normalized()
			if idx.has(i):
				out.rotation_track_insert_key(idx[i], t, local.normalized())
	var err: int = ResourceSaver.save(out, args[2])
	print("retarget : %d os, %d images, %s -> %s (code %d)" % [shared.size(), frames + 1, args[0], args[2], err])
	quit(0 if err == OK else 1)
