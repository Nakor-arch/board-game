## Particules d'ambiance par peuple (port de ambient.ts) : positions et mouvements déterministes.
extends RefCounted

const Rng = preload("res://engine/rng.gd")
const Sectors = preload("res://visual/sectors.gd")

const BASE_COUNT := 16

## Mouvement par peuple : size, dx, dy, rot (px, degrés), dur (secondes).
const AMBIENT := {
	"sylvains": {"size": [10, 16], "dx": [-45, 45], "dy": [50, 95], "rot": [-220, 220], "dur": [9, 14]},   # feuilles
	"fermiers": {"size": [4, 7], "dx": [30, 70], "dy": [-50, -20], "rot": [0, 0], "dur": [8, 12]},         # grains
	"nains": {"size": [3, 5], "dx": [-14, 14], "dy": [-110, -60], "rot": [0, 0], "dur": [2.2, 4]},         # étincelles
	"nomades": {"size": [3, 5], "dx": [120, 220], "dy": [-14, 14], "rot": [0, 0], "dur": [6, 10]},         # sable
	"marchands": {"size": [8, 12], "dx": [0, 0], "dy": [0, 0], "rot": [0, 0], "dur": [2.5, 4.5]},          # pièces
	"orques": {"size": [4, 8], "dx": [-25, 25], "dy": [-90, -40], "rot": [0, 0], "dur": [4, 7]},           # braises
}


## Arrondi de JavaScript (la moitié va vers +∞).
static func js_round(x: float) -> int:
	return int(floor(x + 0.5))


static func _hash(s: String) -> int:
	var a: int = 7
	for c in s.to_utf8_buffer():
		a = (Rng.imul(a, 31) + c) & 0xFFFFFFFF
	return a


## Particules d'un secteur : {left, top (% de la toile), size, dx, dy, rot, durMs, offsetMs}.
static func for_sector(people: String, sec: Dictionary, density: float = 1.0) -> Array:
	var n: int = js_round(BASE_COUNT * density * sec.width / 120.0)
	var m: Dictionary = AMBIENT[people]
	var seed: int = _hash("%s:%s" % [people, sec.pos])
	var state := [seed]
	var rnd := func(lo: float, hi: float) -> float:
		var r: Array = Rng.next_random(state[0])
		state[0] = r[1]
		return lo + r[0] * (hi - lo)
	var radius: float = 900.0 / float(Sectors.TABLE.canvas) * 100.0   # étendue des particules (en % de la toile), indépendante de la forme de la table
	var out: Array = []
	for _i in n:
		var theta: float = (sec.start + rnd.call(0.1, 0.9) * sec.width) * PI / 180.0
		var r: float = rnd.call(0.3, 0.92) * radius
		var dur_ms: int = js_round(rnd.call(m.dur[0], m.dur[1]) * 1000.0)
		var p := {"left": 50.0 + r * sin(theta), "top": 50.0 - r * cos(theta)}
		p["size"] = js_round(rnd.call(m.size[0], m.size[1]))
		p["dx"] = js_round(rnd.call(m.dx[0], m.dx[1]))
		p["dy"] = js_round(rnd.call(m.dy[0], m.dy[1]))
		p["rot"] = js_round(rnd.call(m.rot[0], m.rot[1]))
		p["durMs"] = dur_ms
		p["offsetMs"] = js_round(rnd.call(0.0, float(dur_ms)))
		out.append(p)
	return out
