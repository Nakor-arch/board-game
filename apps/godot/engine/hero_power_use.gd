## Pouvoir de héros (port de packages/hexfight/src/heroPowerUse.ts).
extends RefCounted

const Config = preload("res://engine/config.gd")
const HeroPowers = preload("res://engine/hero_powers.gd")
const Effects = preload("res://engine/effects.gd")
const Util = preload("res://engine/util.gd")


## Résout le pouvoir de héros. Renvoie une erreur ou null. N'appelle pas remove_dead.
static func use_hero_power(state: Dictionary, p: Dictionary, a: Dictionary) -> Variant:
	if p.heroPowerUsed:
		return "Le pouvoir de héros a déjà servi ce tour."
	if p.mana < Config.HERO_POWER_COST:
		return "Pas assez de mana pour le pouvoir de héros."
	var needs: String = HeroPowers.HERO_POWERS[p.peopleId].needs
	var t: Variant = a.get("target")
	var minion: Variant = null
	if Util.same(Util.field(t, "kind"), "minion"):
		for m in p.board:
			if Util.same(m.uid, Util.field(t, "uid")):
				minion = m
				break
	if needs == "friendlyMinion" and minion == null:
		return "Choisissez un de vos serviteurs."
	match p.peopleId:
		"orques":
			minion.bonusAttack += 1
		"nomades":
			if not minion.exhausted:
				return "Ce serviteur peut déjà attaquer."
			minion.exhausted = false
		"fermiers":
			var err: Variant = Effects.apply_effect(state, p, {"kind": "heal", "amount": 2, "target": "friendlyAny"}, t)
			if err != null:
				return err
		"nains":
			p.armor += 2
		"marchands":
			var hi: Variant = a.get("handIndex")
			if typeof(hi) != TYPE_INT or hi < 0 or hi >= p.hand.size():
				return "Choisissez une carte à défausser."
			p.hand.remove_at(hi)
			Effects.draw_card(state, p)
		"sylvains":
			if p.board.size() >= Config.MAX_BOARD:
				return "Votre plateau est plein."
			Effects.summon_minion(state, p, "rejeton")
	p.mana -= Config.HERO_POWER_COST
	p.heroPowerUsed = true
	return null
