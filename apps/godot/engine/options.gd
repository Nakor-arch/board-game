## Validation et options d'action côté joueur (port de packages/hexfight/src/options.ts).
extends RefCounted

const Actions = preload("res://engine/actions.gd")
const FromView = preload("res://engine/from_view.gd")


## null si l'action est légale, sinon la raison du refus. Ne modifie pas la vue.
static func check_action(view: Dictionary, action: Dictionary) -> Variant:
	var res: Dictionary = Actions.apply_action(FromView.state_from_view(view), action)
	return null if res.ok else res.error


## Cibles légales pour un serviteur de view.me (Provocation respectée).
static func attack_targets(view: Dictionary, _attacker_uid: int) -> Array:
	var out: Array = []
	for p in view.players:
		if p.id == view.me or not p.alive:
			continue
		var taunts: Array = []
		for m in p.board:
			if m.keywords.has("taunt"):
				taunts.append(m)
		if taunts.size() > 0:
			for m in taunts:
				out.append({"kind": "minion", "uid": m.uid})
			continue
		out.append({"kind": "hero", "player": p.id})
		for m in p.board:
			out.append({"kind": "minion", "uid": m.uid})
	return out
