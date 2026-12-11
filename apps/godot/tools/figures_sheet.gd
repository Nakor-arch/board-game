## Planche-contact des personnages 3D (à lancer dans une fenêtre, pas en --headless) :
##   godot --path apps/godot -s res://tools/figures_sheet.gd -- /chemin/de/sortie.png
extends SceneTree

const Baker = preload("res://visual/figure_baker.gd")
const Cache = preload("res://visual/figure_cache.gd")
const Cards = preload("res://engine/cards.gd")


func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/figures.png"
	var baker := Baker.new()
	root.add_child(baker)
	var ids: Array = Baker.all_minions()
	baker.bake(ids)
	await baker.finished
	var cols := 6
	var rows: int = ceili(ids.size() / float(cols))
	var cell := 256
	var sheet := Image.create(cols * cell, rows * (cell + 24), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#2a241c"))
	var i := 0
	for id in ids:
		var t: Texture2D = Cache.get_texture(id)
		if t != null:
			var img: Image = t.get_image()
			img.convert(Image.FORMAT_RGBA8)
			sheet.blend_rect(img, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, (i / cols) * (cell + 24)))
		i += 1
	sheet.save_png(out)
	print("planche : %s (%d personnages)" % [out, baker.baked])
	quit()
