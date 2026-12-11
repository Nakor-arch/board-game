## Offres de peuples du draft (port de packages/shared/src/draft.ts).
extends RefCounted

const Peoples = preload("res://engine/peoples.gd")
const Rng = preload("res://engine/rng.gd")


## Tire 3 peuples au hasard parmi ceux qui ne sont pas encore pris. Renvoie {offers, rng}.
static func draw_offers(rng: int, taken: Array) -> Dictionary:
	var pool: Array = []
	for p in Peoples.IDS:
		if not taken.has(p):
			pool.append(p)
	var offers: Array = []
	var seed: int = rng
	while offers.size() < 3 and pool.size() > 0:
		var r: Array = Rng.next_random(seed)
		seed = r[1]
		offers.append(pool.pop_at(int(floor(r[0] * pool.size()))))
	return {"offers": offers, "rng": seed}
