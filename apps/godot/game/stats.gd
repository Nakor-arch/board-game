## Chiffres du mode territoire pour l'affichage : cases tenues, palier, nourriture.
extends RefCounted

const Territory = preload("res://engine/territory.gd")
const Tiers = preload("res://engine/tiers.gd")
const Food = preload("res://engine/food.gd")
const Config = preload("res://engine/config.gd")


## « 7 cases · palier 2 · nourriture 6/10 » pour le joueur `p` de la vue.
static func line(view: Dictionary, p: Dictionary) -> String:
	var cells: int = Territory.count(view, p.id)
	var tier: int = Tiers.level(cells)
	return "%d case%s · palier %d · nourriture %d/%d" % [cells, "s" if cells > 1 else "", tier, Food.used(view, p), Config.FOOD_CAPACITY]
