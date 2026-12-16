## Extrait l'animation d'un FBX/glTF d'animation de héros vers un petit fichier `.anim` (sans le maillage ni les textures) :
##   godot --headless --path apps/godot -s res://tools/extract_anim.gd -- res://chemin/anim.fbx <peuple> <idle|death|stomp|cheer>
## Écrit assets/models/anims/hero-<peuple>_<genre>.anim ; le modèle du héros (hero-<peuple>.fbx|glb) doit avoir le même squelette.
extends SceneTree


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("usage : extract_anim.gd -- <fbx> <peuple> <genre>")
		quit(1)
		return
	var scene: PackedScene = load(args[0])
	var inst: Node = scene.instantiate()
	var found: Array = inst.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty() or (found[0] as AnimationPlayer).get_animation_list().is_empty():
		push_error("aucune animation dans " + args[0])
		quit(1)
		return
	var ap: AnimationPlayer = found[0]
	var anim: Animation = ap.get_animation(ap.get_animation_list()[0])
	var out: String = "res://assets/models/anims/hero-%s_%s.anim" % [args[1], args[2]]
	var err: int = ResourceSaver.save(anim, out)
	print("animation « %s » (%.2f s, %d pistes) -> %s (code %d)" % [ap.get_animation_list()[0], anim.length, anim.get_track_count(), out, err])
	quit(0 if err == OK else 1)
