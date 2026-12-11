## Racine de l'interface : configuration → draft → partie → « Rejouer ». Fait avancer le temps de la session.
extends Control

const Theme_ = preload("res://ui/theme.gd")
const Session = preload("res://game/session.gd")
const SetupScreen = preload("res://ui/setup_screen.gd")
const DraftScreen = preload("res://ui/draft_screen.gd")
const Platform = preload("res://ui/platform.gd")
const FigureBaker = preload("res://visual/figure_baker.gd")

var session: Session = null
var screen: Control = null
var keep_awake: bool = false         # écran maintenu allumé (en partie)
var quit_func: Callable = Callable()  # surcharge des tests ; par défaut : quitter l'application
var _kind: String = ""
var _background: bool = false
var _confirm: Control = null

## Une image très longue (retour d'arrière-plan, gel) ne doit pas faire expirer le chrono d'un coup.
const MAX_FRAME := 0.25


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Theme_.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)


var baker: Node   # rend les personnages 3D des serviteurs une fois, au démarrage (sans effet en --headless)


func _ready() -> void:
	baker = FigureBaker.new()
	add_child(baker)
	baker.bake(FigureBaker.all_minions())
	get_tree().quit_on_go_back = false   # le bouton Retour d'Android passe par `_notification`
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
		session.pump(minf(delta, MAX_FRAME))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_background = true
			_refresh_pause()
		NOTIFICATION_APPLICATION_RESUMED:
			_background = false
			_refresh_pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_on_back()
		NOTIFICATION_PREDELETE, NOTIFICATION_EXIT_TREE:
			if keep_awake:
				_set_keep_awake(false)


func _refresh_pause() -> void:
	var paused: bool = _background or _confirm != null
	if session != null:
		session.set_paused(paused)
	if screen != null and screen.get("fx") != null:
		screen.fx.set_paused(paused)


func _set_keep_awake(on: bool) -> void:
	keep_awake = on
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_keep_on(on)


## Bouton Retour : sur l'accueil on quitte ; en partie on demande confirmation (un second Retour la ferme).
func _on_back() -> void:
	if _confirm != null:
		confirm_no()
	elif _kind == "setup" or _kind == "":
		if quit_func.is_valid():
			quit_func.call()
		else:
			get_tree().quit()
	else:
		_open_confirm()


func confirm_open() -> bool:
	return _confirm != null


func confirm_no() -> void:
	if _confirm != null:
		_confirm.queue_free()
		_confirm = null
	_refresh_pause()


func confirm_yes() -> void:
	confirm_no()
	show_setup()


func _button_height() -> float:
	return maxf(56.0, Platform.min_target()) if Platform.is_touch() else 56.0


func _open_confirm() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Theme_.box(Theme_.PANEL, Theme_.MUTED, 2, 10))
	centre.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(Theme_.label("Quitter la partie ?", 22))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var no := Button.new()
	no.text = "Reprendre"
	no.custom_minimum_size = Vector2(160, _button_height())
	no.pressed.connect(confirm_no)
	row.add_child(no)
	var yes := Button.new()
	yes.text = "Quitter"
	yes.custom_minimum_size = Vector2(160, _button_height())
	yes.pressed.connect(confirm_yes)
	row.add_child(yes)
	_confirm = dim
	add_child(dim)
	_refresh_pause()


func _set_screen(kind: String, node: Control) -> void:
	if screen != null:
		remove_child(screen)
		screen.queue_free()
	screen = node
	_kind = kind
	add_child(node)
	if _confirm != null:
		move_child(_confirm, get_child_count() - 1)
	_set_keep_awake(kind != "setup")


func show_setup() -> void:
	if _confirm != null:
		_confirm.queue_free()
		_confirm = null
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
