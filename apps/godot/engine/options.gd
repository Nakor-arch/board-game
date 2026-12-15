## Validation et options d'action côté joueur (port de packages/hexfight/src/options.ts).
extends RefCounted

const Actions = preload("res://engine/actions.gd")
const FromView = preload("res://engine/from_view.gd")
const Board = preload("res://engine/board.gd")


## null si l'action est légale, sinon la raison du refus. Ne modifie pas la vue.
static func check_action(view: Dictionary, action: Dictionary) -> Variant:
	var res: Dictionary = Actions.apply_action(FromView.state_from_view(view), action)
	return null if res.ok else res.error


## Cibles légales pour un serviteur de view.me : les créatures adverses et les capitales au contact (cases voisines).
static func attack_targets(view: Dictionary, attacker_uid: int) -> Array:
	var out: Array = []
	var at: int = -1
	for p in view.players:
		if p.id == view.me:
			for m in p.board:
				if m.uid == attacker_uid:
					at = m.cell
	if at < 0:
		return out
	for p in view.players:
		if p.id == view.me or not p.alive:
			continue
		if Board.adjacent(at, p.capital):
			out.append({"kind": "hero", "player": p.id})
		for m in p.board:
			if Board.adjacent(at, m.cell):
				out.append({"kind": "minion", "uid": m.uid})
	return out
