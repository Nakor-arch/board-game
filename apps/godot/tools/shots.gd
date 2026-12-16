## Captures d'écran de l'écran de partie sur des états fabriqués (à lancer dans une fenêtre, pas en --headless) :
##   godot --path apps/godot -s res://tools/shots.gd -- /chemin/de/sortie
extends SceneTree

const H = preload("res://test/helpers.gd")
const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")
const Actions = preload("res://engine/actions.gd")
const Ai = preload("res://engine/ai.gd")
const View = preload("res://engine/view.gd")
const Interaction = preload("res://game/interaction.gd")


## Partie jouée par l'IA (tous les joueurs) jusqu'à la manche `rounds`, puis rendue au joueur humain au début de son étape de jeu.
func _state(n: int, scenario: String) -> Dictionary:
	var peoples: Array = ["orques", "sylvains", "fermiers", "nains"]
	var s: Dictionary = H.mk_state(n, peoples.slice(0, n))
	var guard: int = 0
	while not s.finished and guard < 2000 and not (s.round >= 6 and s.current == 0 and s.phase == "play"):
		var id: String = s.players[s.current].id
		var r: Dictionary = Actions.apply_action(s, Ai.choose_action(View.view_for(s, id)))
		if not r.ok:
			break
		s = r.state
		guard += 1
	if scenario == "combat":
		s = Actions.apply_action(s, {"type": "nextStep", "player": "human"}).state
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
	for spec in [[2, "play"], [3, "play"], [4, "play"], [4, "combat"], [3, "end"], [4, "spin"], [2, "stomp"]]:
		var st: Dictionary = _state(spec[0], spec[1])
		var s := Session.new({}, Controller.new(st, "human"))
		var g := GameScreen.new()
		root.add_child(g)
		g.bind(s)
		if spec[1] == "stomp":
			g.table_view.scene.hero_event("human", "stomp")
			await create_timer(0.9).timeout
		if spec[1] == "spin":
			g.set_spin(75.0)   # table tournée
		if spec[1] == "play":
			s.click_hand(0)   # cases de pose en surbrillance
		elif spec[1] == "combat":
			for m in s.view.players[0].board:
				if Interaction.ready_attackers(s.view).has(m.uid):
					s.click_minion(m.uid)
					break
		if spec[1] == "combat" and g.hand_box.get_child_count() > 3:
			g.hand_box.get_child(3).mouse_entered.emit()   # survol : carte mise en avant
			await create_timer(0.3).timeout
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
