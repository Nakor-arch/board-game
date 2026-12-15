## Nourriture : chaque joueur a 10 ; une créature en occupe 1 ou 2 tant qu'elle est en vie.
extends RefCounted

const Config = preload("res://engine/config.gd")
const Cards = preload("res://engine/cards.gd")
const Territory = preload("res://engine/territory.gd")
const Tiers = preload("res://engine/tiers.gd")


## Nourriture occupée par une créature de cette carte pour ce joueur : 0 (sorts, Rejeton à 0 de coût), 1 (coût 1 à 3), 2 (coût 4 et plus) ;
## au palier 2 les créatures de peuple à 2 passent à 1 (les neutres jamais).
static func cost(state: Dictionary, player: Dictionary, card_id: String) -> int:
	var card: Dictionary = Cards.CARDS[card_id]
	if card.type != "minion" or card.cost <= 0:
		return 0
	if card.cost <= 3:
		return 1
	if Tiers.level(Territory.count(state, player.id)) >= 2 and Tiers.is_people_card(card_id, player):
		return 1
	return 2


static func used(state: Dictionary, player: Dictionary) -> int:
	var n: int = 0
	for m in player.board:
		n += cost(state, player, m.cardId)
	return n


static func available(state: Dictionary, player: Dictionary) -> int:
	return Config.FOOD_CAPACITY - used(state, player)
