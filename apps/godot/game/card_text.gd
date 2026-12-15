## Texte des cartes (port de packages/hexfight/src/presentation/cardText.ts).
extends RefCounted

const Cards = preload("res://engine/cards.gd")


static func describe_effect(e: Dictionary) -> String:
	match e.kind:
		"damage":
			if e.target == "allEnemyMinions":
				return "Inflige %d dégâts à tous les serviteurs adverses" % e.amount
			return "Inflige %d dégâts à un adversaire" % e.amount
		"heal":
			return "Soigne %d" % e.amount
		"buff":
			return "+%d/+%d à un serviteur allié" % [e.attack, e.health]
		"draw":
			return "Pioche %d cartes" % e.amount if e.amount > 1 else "Pioche 1 carte"
		"armor":
			return "+%d armure" % e.amount
		"summon":
			var c: Variant = Cards.CARDS.get(e.cardId)
			return "Invoque %d %s" % [e.count, c.name if c != null else e.cardId]
	return ""


static func describe_card(c: Dictionary) -> String:
	var parts: PackedStringArray = []
	var kw: Array = c.get("keywords", [])
	if kw.has("taunt"):
		parts.append("Provocation")
	if kw.has("charge"):
		parts.append("Charge")
	if kw.has("lifesteal"):
		parts.append("Vol de vie")
	if c.has("battlecry"):
		parts.append("Cri de guerre : " + describe_effect(c.battlecry))
	if c.has("deathrattle"):
		var d: Dictionary = c.deathrattle
		parts.append("Râle d'agonie : " + ("soigne %d à votre capitale" % d.amount if d.kind == "heal" else describe_effect(d).to_lower()))
	if c.has("effect"):
		parts.append(describe_effect(c.effect))
	return " · ".join(parts)
