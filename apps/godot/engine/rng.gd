## mulberry32 (port de packages/shared/src/rng.ts). Tout est calculé modulo 2^32 sur des entiers 64 bits.
extends RefCounted

const M := 0xFFFFFFFF


## Équivalent de Math.imul, par moitiés de 16 bits : jamais de dépassement d'un entier signé 64 bits.
static func imul(a: int, b: int) -> int:
	a &= M
	b &= M
	var ah: int = a >> 16
	var al: int = a & 0xFFFF
	var bh: int = b >> 16
	var bl: int = b & 0xFFFF
	return (al * bl + (((ah * bl + al * bh) & 0xFFFF) << 16)) & M


## Renvoie [u32, graine suivante] ; la valeur de l'original est u32 / 2^32.
static func next_u32(seed: int) -> Array:
	var s: int = (seed + 0x6d2b79f5) & M
	var t: int = s
	t = imul(t ^ (t >> 15), t | 1)
	t = (t ^ ((t + imul(t ^ (t >> 7), t | 61)) & M)) & M
	return [(t ^ (t >> 14)) & M, s]


## Renvoie [v dans [0,1), graine suivante].
static func next_random(seed: int) -> Array:
	var r: Array = next_u32(seed)
	return [float(r[0]) / 4294967296.0, r[1]]


static func roll_die(seed: int) -> Array:
	var r: Array = next_random(seed)
	return [int(floor(r[0] * 6.0)) + 1, r[1]]
