## Contrôleur d'une partie (port de apps/web/src/games/hexfight/controller.ts) : état, IA, enregistrement des actions.
## Une « frame » est une action appliquée et l'état juste après : l'interface les rejoue une par une.
extends RefCounted

const Game = preload("res://engine/game.gd")
const Actions = preload("res://engine/actions.gd")
const View = preload("res://engine/view.gd")
const Ai = preload("res://engine/ai.gd")

signal changed

var state: Dictionary
var human_id: String
var _frames: Array = []


## cfg : {name, aiCount (1 à 3), seed}. Joueurs « human », « ai0 »… ; le draft est activé.
static func create_game(cfg: Dictionary) -> Dictionary:
	var players: Array = [{"id": "human", "name": cfg.name, "isAI": false}]
	for i in int(cfg.aiCount):
		players.append({"id": "ai%d" % i, "name": "IA %d" % (i + 1), "isAI": true})
	return Game.new_game({"seed": cfg.seed, "players": players, "draft": true})


func _init(initial: Dictionary, human: String) -> void:
	state = initial
	human_id = human


func view() -> Dictionary:
	return View.view_for(state, human_id)


## Récupère (et vide) les actions appliquées depuis le dernier appel.
func take_frames() -> Array:
	var f: Array = _frames
	_frames = []
	return f


func _record(action: Dictionary, before: Dictionary) -> void:
	var frame: Dictionary = {"action": action, "player": action.player, "state": state}
	if action.type == "playCard":
		for p in before.players:
			if p.id == action.player and action.handIndex >= 0 and action.handIndex < p.hand.size():
				frame["cardId"] = p.hand[action.handIndex]
	_frames.append(frame)


## Joue les IA qui doivent l'être au départ, puis notifie.
func start() -> void:
	_run_ai()
	changed.emit()


## Renvoie le message d'erreur, ou null si l'action est acceptée.
func dispatch(action: Dictionary) -> Variant:
	var r: Dictionary = Actions.apply_action(state, action)
	if not r.ok:
		return r.error
	var before: Dictionary = state
	state = r.state
	_record(action, before)
	_run_ai()
	changed.emit()
	return null


## Une action d'IA refusée est remplacée par une échéance de chrono pour ne jamais bloquer la partie.
func _run_ai() -> void:
	var budget: int = 5000
	while not state.finished and state.players[state.current].isAI and budget > 0:
		budget -= 1
		var id: String = state.players[state.current].id
		var before: Dictionary = state
		var action: Dictionary = Ai.choose_action(View.view_for(state, id))
		var r: Dictionary = Actions.apply_action(state, action)
		if r.ok:
			state = r.state
			_record(action, before)
			continue
		var fallback: Dictionary = {"type": "timeout", "player": id}
		var t: Dictionary = Actions.apply_action(state, fallback)
		if not t.ok:
			break
		state = t.state
		_record(fallback, before)
