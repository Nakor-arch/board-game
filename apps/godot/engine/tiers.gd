## Paliers de territoire (4 / 7 / 10 cases) : aura sur les créatures « de peuple » et réduction de nourriture.
## Palier 1 : +1/+1 ; palier 2 : +2/+2 et nourriture 2 → 1 ; palier 3 : aucun effet pour l'instant (point d'accroche).
extends RefCounted

const Config = preload("res://engine/config.gd")
const Cards = preload("res://engine/cards.gd")
const Territory = preload("res://engine/territory.gd")


static func level(count: int) -> int:
	if count >= Config.TIER_3:
		return 3
	if count >= Config.TIER_2:
		return 2
	if count >= Config.TIER_1:
		return 1
	return 0


## Bonus d'attaque et de vie donné par un palier.
static func bonus(lvl: int) -> int:
	return [0, 1, 2, 2][lvl]


## Une carte « de peuple » porte le peuple du joueur (les neutres n'en profitent jamais).
static func is_people_card(card_id: String, player: Dictionary) -> bool:
	return Cards.CARDS[card_id].get("peopleId") == player.peopleId


## Recalcule l'aura de chaque créature de peuple ; une aura retirée peut mener une créature à 0 PV (le caller appelle remove_dead).
static func apply(state: Dictionary) -> void:
	for p in state.players:
		var b: int = bonus(level(Territory.count(state, p.id))) if p.alive else 0
		for m in p.board:
			var have: int = m.get("aura", 0)
			var want: int = b if is_people_card(m.cardId, p) else 0
			if want != have:
				var d: int = want - have
				m.attack += d
				m.health += d
				m.maxHealth += d
				m.aura = want
