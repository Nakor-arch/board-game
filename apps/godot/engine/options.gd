## Validation et options d'action côté joueur (port de packages/hexfight/src/options.ts).
extends RefCounted

const Actions = preload("res://engine/actions.gd")
const FromView = preload("res://engine/from_view.gd")
const Board = preload("res://engine/board.gd")
const Territory = preload("res://engine/territory.gd")


## null si l'action est légale, sinon la raison du refus. Ne modifie pas la vue.
static func check_action(view: Dictionary, action: Dictionary) -> Variant:
	var res: Dictionary = Actions.apply_action(FromView.state_from_view(view), action)
	return null if res.ok else res.error


## Cibles légales pour un serviteur de view.me : les créatures adverses et les capitales au contact (cases voisines).
static func attack_targets(view: Dictionary, attacker_uid: int) -> Array:
	var out: Array = []
	var state: Dictionary = FromView.state_from_view(view)
	var at: int = -1
	for p in state.players:
		if p.id == view.me:
			for m in p.board:
				if m.uid == attacker_uid:
					at = m.cell
	if at < 0:
		return out
	for p in state.players:
		if p.id == view.me or not p.alive:
			continue
		if Territory.can_hit(state, at, p, null) == null:
			out.append({"kind": "hero", "player": p.id})
		for m in p.board:
			if Territory.can_hit(state, at, p, m) == null:
				out.append({"kind": "minion", "uid": m.uid})
	return out


static func _me(view: Dictionary) -> Dictionary:
	for p in view.players:
		if p.id == view.me:
			return p
	return {}


## Cases où view.me peut poser la carte `hand_index` (règles de pose ; nourriture et mana restent à `check_action`).
static func place_cells(view: Dictionary, hand_index: int) -> Array:
	var out: Array = []
	var state: Dictionary = FromView.state_from_view(view)
	var me: Dictionary = {}
	for p in state.players:
		if p.id == view.me:
			me = p
	if hand_index < 0 or hand_index >= me.hand.size():
		return out
	for cell in state.cells.size():
		if Territory.can_place(state, me, cell) == null:
			out.append(cell)
	return out


## Cases voisines où le serviteur `uid` de view.me peut avancer.
static func move_cells(view: Dictionary, uid: int) -> Array:
	var out: Array = []
	var me: Dictionary = _me(view)
	var at: int = -1
	for m in me.board:
		if m.uid == uid:
			at = m.cell
	if at < 0:
		return out
	var state: Dictionary = FromView.state_from_view(view)
	for cell in Board.neighbors(at):
		var probe: Dictionary = state.duplicate(true)
		var pl: Dictionary = {}
		for p in probe.players:
			if p.id == view.me:
				pl = p
		var m: Variant = null
		for x in pl.board:
			if x.uid == uid:
				m = x
		if Territory.move(probe, pl, m, cell) == null:
			out.append(cell)
	return out
