## Effets, invocations, morts et fin de partie (port de packages/hexfight/src/effects.ts).
## Les joueurs et serviteurs sont des Dictionary (types référence) : les mutations se propagent comme en TS.
## Les joueurs se comparent par `id` (jamais par `==`, qui compare les contenus).
extends RefCounted

const Config = preload("res://engine/config.gd")
const Cards = preload("res://engine/cards.gd")
const Util = preload("res://engine/util.gd")
const Territory = preload("res://engine/territory.gd")
const Tiers = preload("res://engine/tiers.gd")


static func find_player(state: Dictionary, id: Variant) -> Variant:
	for p in state.players:
		if Util.same(p.id, id):
			return p
	return null


## Renvoie {owner, minion} ou null.
static func find_minion(state: Dictionary, uid: Variant) -> Variant:
	for owner in state.players:
		for m in owner.board:
			if Util.same(m.uid, uid):
				return {"owner": owner, "minion": m}
	return null


static func damage_hero(p: Dictionary, amount: int, ignore_armor: bool = false) -> void:
	var left: int = amount
	if not ignore_armor:
		var absorbed: int = mini(p.armor, left)
		p.armor -= absorbed
		left -= absorbed
	p.hp -= left


static func draw_card(state: Dictionary, p: Dictionary) -> void:
	if p.deck.size() == 0:
		damage_hero(p, Config.FATIGUE_DAMAGE, true)
		state.log.append("%s n'a plus de cartes et perd %d point de vie." % [p.name, Config.FATIGUE_DAMAGE])
		return
	var card: String = p.deck.pop_front()
	if p.hand.size() >= Config.MAX_HAND:
		state.log.append("%s a la main pleine : une carte est détruite." % p.name)
	else:
		p.hand.append(card)


## Invoque un serviteur sur la case `cell` ; renvoie le serviteur ou null si la case est invalide ou occupée. `exhausted` : null = selon Charge.
static func summon_minion(state: Dictionary, owner: Dictionary, card_id: String, cell: int, exhausted: Variant = null) -> Variant:
	if cell < 0 or cell >= state.cells.size() or state.cells[cell].uid != 0:
		return null
	var def: Dictionary = Cards.CARDS[card_id]
	var keywords: Array = def.get("keywords", []).duplicate()
	var uid: int = state.nextUid
	state.nextUid += 1
	var m: Dictionary = {
		"uid": uid, "cardId": card_id, "attack": def.attack, "health": def.health, "maxHealth": def.health,
		"keywords": keywords, "exhausted": (not keywords.has("charge")) if exhausted == null else exhausted,
		"attacked": false, "bonusAttack": 0, "cell": cell, "moved": false,
	}
	owner.board.append(m)
	Territory.occupy(state, owner, cell, uid)
	return m


static func check_end(state: Dictionary) -> void:
	if state.finished:
		return
	var alive: Array = []
	for p in state.players:
		if p.alive:
			alive.append(p)
	if alive.size() <= 1:
		state.finished = true
		state.winner = alive[0].id if alive.size() > 0 else null
		state.log.append("%s remporte la partie." % alive[0].name if alive.size() > 0 else "Partie terminée sans vainqueur.")


## Applique les paliers, retire les serviteurs morts, élimine les héros à 0, puis teste la fin de partie. Recommence tant que
## l'élimination d'un joueur change le territoire (et donc les paliers).
static func remove_dead(state: Dictionary) -> void:
	for _round in 4:
		Tiers.apply(state)
		var eliminated: bool = false
		for p in state.players:
			var kept: Array = []
			var fallen: Array = []
			for m in p.board:
				if m.health > 0:
					kept.append(m)
				else:
					Territory.release(state, m)
					fallen.append(m)
			p.board = kept
			if p.alive and p.hp > 0:   # un joueur à 0 PV est éliminé : pas de râle d'agonie qui le sauverait
				for m in fallen:
					_deathrattle(state, p, m)
			if p.alive and p.hp <= 0:
				eliminated = true
				p.alive = false
				p.hand = []
				p.deck = []
				for m in p.board:
					Territory.release(state, m)
				p.board = []
				Territory.abandon(state, p.id)
				state.log.append("%s est éliminé." % p.name)
		if not eliminated:
			break
	check_end(state)


## Râle d'agonie d'un serviteur mort : invocation sur une case libre proche de la sienne, ou soin de la capitale de son propriétaire.
static func _deathrattle(state: Dictionary, owner: Dictionary, m: Dictionary) -> void:
	var effect: Variant = Cards.CARDS[m.cardId].get("deathrattle")
	if effect == null:
		return
	match effect.kind:
		"summon":
			apply_effect(state, owner, effect, null, m.cell)
		"heal":
			owner.hp = mini(Config.HERO_HP, owner.hp + effect.amount)


static func needs_target(effect: Dictionary) -> bool:
	return (effect.kind == "damage" and effect.target == "enemyAny") or effect.kind == "heal" or effect.kind == "buff"


static func has_valid_target(state: Dictionary, owner: Dictionary, effect: Dictionary) -> bool:
	if effect.kind == "buff":
		return owner.board.size() > 0
	if effect.kind == "damage" and effect.target == "enemyAny":
		for p in state.players:
			if p.alive and p.id != owner.id:
				return true
		return false
	return true


static func _owns_minion(owner: Dictionary, uid: Variant) -> bool:
	for m in owner.board:
		if Util.same(m.uid, uid):
			return true
	return false


static func _validate_target(state: Dictionary, owner: Dictionary, effect: Dictionary, target: Variant) -> Variant:
	if not Util.truthy(target):
		return "Cette carte demande une cible."
	var kind: Variant = Util.field(target, "kind")
	if effect.kind == "buff":
		if not Util.same(kind, "minion") or not _owns_minion(owner, Util.field(target, "uid")):
			return "La cible doit être un de vos serviteurs."
	elif effect.kind == "heal":
		var bad: bool = (not Util.same(Util.field(target, "player"), owner.id)) if Util.same(kind, "hero") else (not _owns_minion(owner, Util.field(target, "uid")))
		if bad:
			return "La cible doit être votre héros ou un de vos serviteurs."
	elif effect.kind == "damage":
		if Util.same(kind, "hero"):
			var p: Variant = find_player(state, Util.field(target, "player"))
			if p == null or not p.alive or p.id == owner.id:
				return "La cible doit être un adversaire encore en jeu."
		else:
			var f: Variant = find_minion(state, Util.field(target, "uid"))
			if f == null or f.owner.id == owner.id or not f.owner.alive:
				return "La cible doit être un serviteur adverse."
	return null


## Applique un effet. Renvoie un message d'erreur de cible, sinon null. N'appelle pas remove_dead.
## `near` : case de départ pour placer les invocations (par défaut la capitale du joueur).
static func apply_effect(state: Dictionary, owner: Dictionary, effect: Dictionary, target: Variant = null, near: int = -1) -> Variant:
	if needs_target(effect):
		var err: Variant = _validate_target(state, owner, effect, target)
		if err != null:
			return err
	match effect.kind:
		"damage":
			if effect.target == "allEnemyMinions":
				for p in state.players:
					if p.id != owner.id and p.alive:
						for m in p.board:
							m.health -= effect.amount
			elif Util.same(Util.field(target, "kind"), "hero"):
				damage_hero(find_player(state, target.player), effect.amount)
			else:
				find_minion(state, target.uid).minion.health -= effect.amount
		"heal":
			if Util.same(Util.field(target, "kind"), "hero"):
				owner.hp = mini(Config.HERO_HP, owner.hp + effect.amount)
			else:
				var m: Dictionary = find_minion(state, target.uid).minion
				m.health = mini(m.maxHealth, m.health + effect.amount)
		"buff":
			var m2: Dictionary = find_minion(state, target.uid).minion
			m2.attack += effect.attack
			m2.health += effect.health
			m2.maxHealth += effect.health
		"draw":
			for i in effect.amount:
				draw_card(state, owner)
		"armor":
			owner.armor += effect.amount
		"summon":
			for i in effect.count:
				var cell: int = Territory.summon_cell(state, owner, near if near >= 0 else owner.capital)
				if cell < 0:
					break
				summon_minion(state, owner, effect.cardId, cell)
	return null
