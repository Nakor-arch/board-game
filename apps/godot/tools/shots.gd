## Captures d'écran de l'écran de partie sur des états fabriqués (à lancer dans une fenêtre, pas en --headless) :
##   godot --path apps/godot -s res://tools/shots.gd -- /chemin/de/sortie
extends SceneTree

const H = preload("res://test/helpers.gd")
const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const Baker = preload("res://visual/figure_baker.gd")


func _state(n: int, scenario: String) -> Dictionary:
	var peoples: Array = ["sylvains", "orques", "nains", "marchands"]
	var s: Dictionary = H.mk_state(n, peoples.slice(0, n))
	s.phase = "play"
	s.round = 4
	for p in s.players:
		p.mana = 6
		p.maxMana = 6
		p.board = [H.mk(100 + s.players.find(p) * 10 + 1, "soldat"), H.mk(100 + s.players.find(p) * 10 + 2, "sentinelle"), H.mk(100 + s.players.find(p) * 10 + 3, "recrue"), H.mk(100 + s.players.find(p) * 10 + 4, "soldat"), H.mk(100 + s.players.find(p) * 10 + 5, "cavalier")]
	s.players[0].hand = ["soldat", "eclair", "renfort", "sentinelle", "cavalier", "floraison", "recrue"]
	if scenario == "combat":
		s.phase = "combat"
	if scenario == "conquest":   # IA 2 va être éliminée par moi : son secteur passe à ma couleur
		s.phase = "combat"
		s.players[1].hp = 1
		s.players[1].board = []
	if scenario == "end":
		s.finished = true
		s.winner = "human"
	return s


func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	# Taille de fenêtre optionnelle (formats d'écran) : HEXFIGHT_SHOT_SIZE=1600x720
	var size_env: String = OS.get_environment("HEXFIGHT_SHOT_SIZE")
	if size_env != "":
		var wh: PackedStringArray = size_env.split("x")
		root.size = Vector2i(int(wh[0]), int(wh[1]))
		DisplayServer.window_set_size(root.size)
		await process_frame
	var baker := Baker.new()   # personnages 3D des serviteurs (comme au démarrage de l'application)
	root.add_child(baker)
	baker.bake(Baker.all_minions())
	await baker.finished
	for spec in [[2, "play"], [3, "play"], [4, "play"], [4, "combat"], [3, "end"], [4, "conquest"]]:
		var st: Dictionary = _state(spec[0], spec[1])
		var s := Session.new({}, Controller.new(st, "human"))
		var g := GameScreen.new()
		root.add_child(g)
		g.bind(s)
		if spec[1] == "play":
			s.click_hand(1)  # mode ciblage visible
		elif spec[1] == "combat":
			s.click_minion(101)
		elif spec[1] == "conquest":
			s.click_minion(101)
			s.click_hero("ai0")
			while s.locked:
				s.pump(0.2)
			await create_timer(0.5).timeout   # l'éclat de changement de couleur est à mi-parcours
		await process_frame
		await process_frame
		await process_frame
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png("%s/hexfight-%dj-%s.png" % [out, spec[0], spec[1]])
		g.queue_free()
		await process_frame
	var App = load("res://ui/app.gd")
	var app = App.new()
	root.add_child(app)
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/hexfight-setup.png" % out)
	app.start({"name": "Moi", "aiCount": 2, "seed": 7})
	while app.session.locked:
		app.session.pump(0.2)
	await process_frame
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/hexfight-draft.png" % out)
	quit()
