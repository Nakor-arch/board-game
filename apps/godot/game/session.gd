## Session de jeu : porte tout l'état d'interface d'une partie contre les IA (sans nœuds ni horloge système).
## Reprend index.ts (chrono, rejeu), playback.ts (verrouillage) et hud.ts (modes de ciblage) de l'interface web.
## Le temps n'avance que par `pump(delta)`.
extends RefCounted

const Controller = preload("res://game/controller.gd")
const Interaction = preload("res://game/interaction.gd")
const Territory = preload("res://visual/territory.gd")
const Pace = preload("res://game/pace.gd")
const TurnTimer = preload("res://game/turn_timer.gd")
const View = preload("res://engine/view.gd")
const Options = preload("res://engine/options.gd")
const Config = preload("res://engine/config.gd")

signal changed
## Une action vient d'être affichée : pour les animations (étape 3).
signal frame_shown(frame: Dictionary, previous_view: Dictionary, view: Dictionary)
## Une attaque commence : sa créature prend son élan (l'état n'est montré qu'après l'élan).
signal frame_started(frame: Dictionary, view: Dictionary)

const HUMAN := "human"
## Chrono du joueur désactivé le temps de tester les règles du mode territoire (remettre à true pour le rétablir).
const TIMER_ENABLED := false

var controller: Controller
var view: Dictionary                 # vue affichée, décalée par le rejeu
var mode: Dictionary = {"kind": "idle"}
var error: String = ""
var locked: bool = false
var seconds_left: int = Config.STEP_SECONDS.play

var _queue: Array = []
var _pending: Variant = null         # frame dont l'affichage attend la fin de son élan
var _delay: float = 0.0
var _step_key: String = ""
var _timer: TurnTimer = null
var _disposed: bool = false
## En pause (application en arrière-plan, confirmation ouverte) : le temps n'avance plus (chrono, rejeu, message d'erreur).
var paused: bool = false
var _error_age: float = 0.0

const ERROR_SECONDS := 3.0


## `ctrl` : contrôleur fabriqué (tests) ; sinon une partie est créée depuis `cfg` ({name, aiCount, seed}).
## Qui tient le secteur de chaque joueur (joueur -> propriétaire, "" = vacant) : change à chaque élimination.
var sector_owner: Dictionary = {}


func _init(cfg: Dictionary, ctrl: Controller = null) -> void:
	controller = ctrl if ctrl != null else Controller.new(Controller.create_game(cfg), HUMAN)
	view = controller.view()
	sector_owner = Territory.initial(view.players)
	controller.changed.connect(_on_controller_changed)
	controller.start()


var my_turn: bool:
	get:
		return Interaction.is_my_turn(view)


static func step_key_of(v: Dictionary) -> String:
	return "%d:%d:%s:%s" % [v.round, v.current, v.phase, v.finished]


func dispose() -> void:
	_disposed = true
	_queue = []
	_pending = null
	locked = false
	if _timer != null:
		_timer.stop()
		_timer = null  # la lambda de `ticked` référence la session : sans cela, cycle et fuite
	if controller.changed.is_connected(_on_controller_changed):
		controller.changed.disconnect(_on_controller_changed)


# --- temps -------------------------------------------------------------------

func set_paused(p: bool) -> void:
	paused = p


func pump(delta: float) -> void:
	if _disposed or paused:
		return
	if locked:
		_delay -= delta
		while locked and _delay <= 0.0:
			_advance()
		return
	if error != "":
		_error_age += delta
		if _error_age >= ERROR_SECONDS:
			error = ""
			changed.emit()
	if _timer != null:
		_timer.tick(delta)


func _set_error(msg: String) -> void:
	error = msg
	_error_age = 0.0


func _on_controller_changed() -> void:
	var frames: Array = controller.take_frames()
	if frames.is_empty():
		view = controller.view()
		_sync_timer()
		changed.emit()
		return
	# Si la lecture quitte mon étape, l'ancien chrono ne doit pas continuer pendant que les IA jouent.
	for f in frames:
		if step_key_of(View.view_for(f.state, HUMAN)) != _step_key:
			_stop_timer()
			_step_key = ""
			break
	_queue.append_array(frames)
	if not locked:
		locked = true
		_delay = 0.0
		_advance()


## Passe à la suite du rejeu : montre la frame en attente, ou prend la suivante, ou termine.
func _advance() -> void:
	if _pending != null:
		var f: Dictionary = _pending
		_pending = null
		_show(f)
		return
	if _queue.is_empty():
		locked = false
		_sync_timer()
		changed.emit()
		return
	var frame: Dictionary = _queue.pop_front()
	var pre: float = Pace.pre_delay(frame)
	if pre > 0.0:
		_pending = frame
		_delay = pre
		frame_started.emit(frame, view)
		return
	_show(frame)


func _show(frame: Dictionary) -> void:
	var prev: Dictionary = view
	view = View.view_for(frame.state, HUMAN)
	sector_owner = Territory.after_action(sector_owner, prev.players, view.players, frame.get("player"))
	var is_minion: bool = false
	if frame.action.type == "playCard":
		is_minion = _new_uids(prev, view) > 0
	_delay = Pace.delay_for(frame, HUMAN, is_minion)
	frame_shown.emit(frame, prev, view)
	changed.emit()


static func _new_uids(before: Dictionary, after: Dictionary) -> int:
	var known: Dictionary = {}
	for p in before.players:
		for m in p.board:
			known[m.uid] = true
	var n: int = 0
	for p in after.players:
		for m in p.board:
			if not known.has(m.uid):
				n += 1
	return n


# --- chrono ------------------------------------------------------------------

func _stop_timer() -> void:
	if _timer != null:
		_timer.stop()


## Le chrono repart à chaque nouvelle étape de mon tour, avec la durée de cette étape.
func _sync_timer() -> void:
	if _disposed or locked:
		return
	var key: String = step_key_of(view)
	if key == _step_key:
		return
	_step_key = key
	_stop_timer()
	if TIMER_ENABLED and Interaction.is_my_turn(view) and (view.phase == "play" or view.phase == "combat"):
		_timer = TurnTimer.new(Config.STEP_SECONDS[view.phase])
		_timer.ticked.connect(func(n: int) -> void:
			seconds_left = n
			changed.emit())
		_timer.expired.connect(_expire)
		_timer.start()


func _expire() -> void:
	if _disposed or locked:
		return
	mode = {"kind": "idle"}
	var err: Variant = controller.dispatch({"type": "timeout", "player": HUMAN})
	_set_error(str(err) if err != null else "")
	if error != "":
		changed.emit()


# --- entrées -----------------------------------------------------------------

func _act(action: Dictionary) -> void:
	if _disposed or locked:
		return
	var prev: Dictionary = mode
	mode = {"kind": "idle"}
	_set_error("")
	var err: Variant = controller.dispatch(action)
	if err != null:
		mode = prev
		_set_error(str(err))
		changed.emit()


func _set_mode(m: Dictionary) -> void:
	if _disposed or locked:
		return
	mode = m
	_set_error("")
	changed.emit()


func _block(reason: String) -> void:
	if _disposed or locked:
		return
	_set_error(reason)
	changed.emit()


func choose_people(people_id: String) -> void:
	_act({"type": "choosePeople", "player": HUMAN, "peopleId": people_id})


func click_hand(i: int) -> void:
	if _disposed or locked:
		return
	if mode.kind == "powerDiscard":
		if mode.indexes.has(i):
			_act({"type": "heroPower", "player": HUMAN, "handIndex": i})
		return
	var a: Dictionary = Interaction.analyze_card(view, i)
	match a.kind:
		"direct":
			_act({"type": "playCard", "player": HUMAN, "handIndex": i})
		"cell":
			_set_mode({"kind": "placeCell", "handIndex": i, "cells": a.cells})
		"target":
			_set_mode({"kind": "cardTarget", "handIndex": i, "targets": a.targets})
		"blocked":
			_block(a.reason)


func is_target(t: Dictionary) -> bool:
	return mode.get("targets", []).has(t)


func _resolve(t: Dictionary) -> void:
	match mode.kind:
		"cardTarget":
			var play: Dictionary = {"type": "playCard", "player": HUMAN, "handIndex": mode.handIndex, "target": t}
			if mode.has("cell"):
				play["cell"] = mode.cell
			_act(play)
		"powerTarget":
			_act({"type": "heroPower", "player": HUMAN, "target": t})
		"attack":
			_act({"type": "attack", "player": HUMAN, "attacker": mode.uid, "target": t})


## Clic sur une case du plateau : pose d'une créature, déplacement du serviteur choisi, ou sélection de son occupant.
func click_cell(cell: int) -> void:
	if _disposed or locked:
		return
	if mode.kind == "placeCell" and mode.cells.has(cell):
		var play: Dictionary = {"type": "playCard", "player": HUMAN, "handIndex": mode.handIndex, "cell": cell}
		var why: Variant = Options.check_action(view, play)
		if why == null:
			_act(play)
		else:
			var a: Dictionary = Interaction._targeted_or_blocked(view, play, str(why))
			if a.kind == "target":
				_set_mode({"kind": "cardTarget", "handIndex": mode.handIndex, "cell": cell, "targets": a.targets})
			else:
				_block(str(why))
		return
	if mode.kind == "attack" and mode.get("cells", []).has(cell):
		_act({"type": "move", "player": HUMAN, "uid": mode.uid, "cell": cell})
		return
	var occupant: int = int(view.cells[cell].uid) if cell >= 0 and cell < view.cells.size() else 0
	if occupant != 0:
		click_minion(occupant)
	elif cell >= 0 and cell < view.cells.size() and view.cells[cell].kind == "capital":
		click_hero(str(view.cells[cell].owner))   # le héros se cible sur le plateau (sa figurine, posée sur la capitale)


func click_hero(player_id: String) -> void:
	if _disposed or locked:
		return
	var t: Dictionary = {"kind": "hero", "player": player_id}
	if is_target(t):
		_resolve(t)


func click_minion(uid: int) -> void:
	if _disposed or locked:
		return
	var t: Dictionary = {"kind": "minion", "uid": uid}
	if is_target(t):
		_resolve(t)
		return
	if mode.kind == "attack" and mode.uid == uid:
		_set_mode({"kind": "idle"})
		return
	if Interaction.ready_attackers(view).has(uid):
		_set_mode({"kind": "attack", "uid": uid, "targets": Interaction.attack_options(view, uid), "cells": Interaction.move_options(view, uid)})


func click_power() -> void:
	if _disposed or locked or view.phase == "draft":
		return
	var a: Dictionary = Interaction.analyze_hero_power(view)
	match a.kind:
		"direct":
			_act({"type": "heroPower", "player": HUMAN})
		"target":
			_set_mode({"kind": "powerTarget", "targets": a.targets})
		"discard":
			_set_mode({"kind": "powerDiscard", "indexes": a.indexes})
		"blocked":
			_block(a.reason)


func click_step() -> void:
	_act({"type": "nextStep", "player": HUMAN})


func cancel() -> void:
	_set_mode({"kind": "idle"})
