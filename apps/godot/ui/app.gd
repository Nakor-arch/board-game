## Racine de l'interface : configuration → draft → partie → « Rejouer ». Fait avancer le temps de la session.
extends Control

const Theme_ = preload("res://ui/theme.gd")
const Session = preload("res://game/session.gd")
const SetupScreen = preload("res://ui/setup_screen.gd")
const DraftScreen = preload("res://ui/draft_screen.gd")
const Platform = preload("res://ui/platform.gd")

var session: Session = null
var screen: Control = null
var _kind: String = ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Theme_.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)


func _ready() -> void:
	_fit_window()
	get_window().size_changed.connect(_fit_window)
	if screen == null:
		show_setup()


## Mobile : fait tenir l'interface dans la zone sûre (encoche, barre de gestes) ; sans effet ailleurs.
func _fit_window() -> void:
	var size: Vector2i = Platform.update(Vector2(DisplayServer.window_get_size()))
	if size == Vector2i.ZERO:
		return
	if get_window().content_scale_size != size:
		get_window().content_scale_size = size
	if screen != null and screen.has_method("apply_safe"):
		screen.apply_safe()


func _process(delta: float) -> void:
	if session != null:
		session.pump(delta)


func _set_screen(kind: String, node: Control) -> void:
	if screen != null:
		remove_child(screen)
		screen.queue_free()
	screen = node
	_kind = kind
	add_child(node)


func show_setup() -> void:
	if session != null:
		session.dispose()
		session = null
	var s := SetupScreen.new()
	s.started.connect(start)
	_set_screen("setup", s)


## Lance une partie depuis une configuration {name, aiCount, seed}.
func start(cfg: Dictionary) -> void:
	if session != null:
		session.dispose()
	session = Session.new(cfg)
	session.changed.connect(_on_changed)
	_on_changed()


func screen_kind() -> String:
	return _kind


func _on_changed() -> void:
	if session == null:
		return
	var want: String = "draft" if session.view.phase == "draft" else "game"
	if want == _kind:
		return
	if want == "draft":
		var d := DraftScreen.new()
		d.bind(session)
		_set_screen("draft", d)
	else:
		var GameScreen = load("res://ui/game_screen.gd")
		var g = GameScreen.new()
		g.bind(session)
		g.replay_requested.connect(show_setup)
		_set_screen("game", g)
