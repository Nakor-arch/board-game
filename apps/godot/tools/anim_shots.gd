## Séquence de captures pendant une attaque, puis un sort (fenêtre requise) :
##   godot --path apps/godot -s res://tools/anim_shots.gd -- /dossier
extends SceneTree

const H = preload("res://test/helpers.gd")
const Session = preload("res://game/session.gd")
const Controller = preload("res://game/controller.gd")
const GameScreen = preload("res://ui/game_screen.gd")


func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var st: Dictionary = H.mk_state(3, ["sylvains", "orques", "nains"])
	st.phase = "combat"
	for p in st.players:
		p.mana = 6
		p.maxMana = 6
	st.players[0].board = [H.mk(70, "soldat", {"health": 9, "maxHealth": 9}), H.mk(71, "cavalier")]
	st.players[1].board = [H.mk(72, "soldat", {"health": 6, "maxHealth": 6})]
	st.players[2].board = [H.mk(73, "sentinelle")]
	st.players[0].hand = ["eclair", "soldat"]
	var s := Session.new({}, Controller.new(st, "human"))
	var g := GameScreen.new()
	root.add_child(g)
	g.bind(s)
	for i in 3:
		await process_frame
	s.click_minion(70)
	s.click_minion(72)
	var t: float = 0.0
	var i: int = 0
	while t < 1.6:
		await process_frame
		var d: float = 1.0 / 60.0
		s.pump(d)
		t += d
		if i % 6 == 0:
			root.get_viewport().get_texture().get_image().save_png("%s/anim-%02d.png" % [out, i / 6])
		i += 1
	quit()
