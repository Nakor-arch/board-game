## Offres de peuples du draft (port de packages/shared/src/draft.ts).
extends RefCounted

const Peoples = preload("res://engine/peoples.gd")
const Rng = preload("res://engine/rng.gd")


## Tous les peuples encore libres sont proposés (dans l'ordre de `Peoples.IDS`). `pick` : un peuple tiré au hasard parmi eux, pour les IA.
## Renvoie {offers, rng, pick}.
static func draw_offers(rng: int, taken: Array) -> Dictionary:
	var free: Array = []
	for p in Peoples.IDS:
		if not taken.has(p):
			free.append(p)
	var r: Array = Rng.next_random(rng)
	var pick: Variant = free[int(floor(r[0] * free.size()))] if not free.is_empty() else null
	return {"offers": free, "rng": r[1], "pick": pick}
