## Application d'une action (port de packages/hexfight/src/actions.ts).
extends RefCounted

const Config = preload("res://engine/config.gd")
const Cards = preload("res://engine/cards.gd")
const Effects = preload("res://engine/effects.gd")
const HeroPowerUse = preload("res://engine/hero_power_use.gd")
const Turn = preload("res://engine/turn.gd")
const Draft = preload("res://engine/draft.gd")
const Util = preload("res://engine/util.gd")
const Territory = preload("res://engine/territory.gd")
const Board = preload("res://engine/board.gd")
const Food = preload("res://engine/food.gd")


static func _fail(error: String) -> Dictionary:
	return {"ok": false, "error": error}


static func _play_card(state: Dictionary, p: Dictionary, a: Dictionary) -> Variant:
	var hi: Variant = a.get("handIndex")
	if typeof(hi) != TYPE_INT or hi < 0 or hi >= p.hand.size():
		return "Carte introuvable dans votre main."
	var card: Variant = Cards.CARDS.get(p.hand[hi])
	if card == null:
		return "Carte inconnue."
	if p.mana < card.cost:
		return "Pas assez de mana."
	if card.type == "minion" and Food.cost(state, p, card.id) > Food.available(state, p):
		return "Pas assez de nourriture."
	if card.type == "minion":
		var cell_err: Variant = Territory.can_place(state, p, a.get("cell"))
		if cell_err != null:
			return cell_err
	var effect: Variant = card.effect if card.type == "spell" else card.get("battlecry")
	if card.type == "spell" and Effects.needs_target(effect) and not Effects.has_valid_target(state, p, effect):
		return "Aucune cible valide pour ce sort."
	p.mana -= card.cost
	p.hand.remove_at(hi)
	if card.type == "minion":
		Effects.summon_minion(state, p, card.id, a.cell)
	if effect != null:
		var skip: bool = card.type == "minion" and Effects.needs_target(effect) and not Effects.has_valid_target(state, p, effect)
		if not skip:
			var err: Variant = Effects.apply_effect(state, p, effect, a.get("target"), a.get("cell", -1) if card.type == "minion" else -1)
			if err != null:
				return err
	state.log.append("%s joue %s." % [p.name, card.name])
	return null


static func _move(state: Dictionary, p: Dictionary, a: Dictionary) -> Variant:
	var m: Variant = null
	for x in p.board:
		if Util.same(x.uid, a.get("uid")):
			m = x
			break
	if m == null:
		return "Serviteur introuvable."
	var err: Variant = Territory.move(state, p, m, a.get("cell"))
	if err == null:
		state.log.append("%s avance un serviteur." % p.name)
	return err


static func _attack(state: Dictionary, p: Dictionary, a: Dictionary) -> Variant:
	var m: Variant = null
	for x in p.board:
		if Util.same(x.uid, a.get("attacker")):
			m = x
			break
	if m == null:
		return "Serviteur introuvable."
	if m.exhausted:
		return "Ce serviteur vient d’arriver et ne peut pas encore attaquer."
	if m.attacked:
		return "Ce serviteur a déjà attaqué ce tour."
	var power: int = m.attack + m.bonusAttack
	if power <= 0:
		return "Ce serviteur n’a aucune attaque."
	var target: Variant = a.get("target")
	if typeof(target) != TYPE_DICTIONARY:
		# le TS lève une exception ici ; le port refuse proprement (comportement non défini côté TS)
		return "Cible introuvable."
	var defender_owner: Variant = null
	var defender_minion: Variant = null
	if Util.same(target.get("kind"), "hero"):
		defender_owner = Effects.find_player(state, target.get("player"))
	else:
		var f: Variant = Effects.find_minion(state, target.get("uid"))
		if f != null:
			defender_owner = f.owner
			defender_minion = f.minion
	if defender_owner == null or not defender_owner.alive:
		return "Cible introuvable."
	if defender_owner.id == p.id:
		return "Vous ne pouvez pas attaquer vos propres unités."
	var target_cell: int = defender_minion.cell if defender_minion != null else defender_owner.capital
	if not Board.adjacent(m.cell, target_cell):
		return "Cette cible est trop loin : on attaque au contact."
	if defender_minion != null:
		defender_minion.health -= power
		m.health -= defender_minion.attack + defender_minion.bonusAttack
	else:
		var left: int = power
		var absorbed: int = mini(defender_owner.armor, left)
		defender_owner.armor -= absorbed
		left -= absorbed
		defender_owner.hp -= left
	if m.keywords.has("lifesteal"):
		p.hp = mini(Config.HERO_HP, p.hp + power)   # vol de vie : la capitale récupère les dégâts infligés
	m.attacked = true
	state.log.append("%s attaque %s." % [p.name, defender_owner.name])
	return null


## Applique une action sur une copie de l'état. Renvoie {ok: true, state} ou {ok: false, error}.
static func apply_action(state: Dictionary, action: Dictionary) -> Dictionary:
	if state.finished:
		return _fail("La partie est terminée.")
	action = Util.normalize(action)  # le JSON de Godot lit tous les nombres en flottants : 1.0 vaut l'entier 1
	var s: Dictionary = state.duplicate(true)
	var p: Dictionary = s.players[s.current]
	if not Util.same(p.id, action.get("player")):
		return _fail("Ce n’est pas votre tour.")
	var res: Dictionary
	match action.get("type"):
		"choosePeople":
			return Draft.choose_people(s, action)
		"timeout":
			res = Turn.timeout(s, action)
		"nextStep":
			if s.phase == "draft":
				return _fail("Choisissez d’abord votre peuple.")
			res = Turn.next_step(s, action)
		"playCard":
			if s.phase != "play":
				return _fail("Les cartes se jouent pendant l’étape de jeu.")
			var err: Variant = _play_card(s, p, action)
			if err != null:
				return _fail(err)
			Effects.remove_dead(s)
			res = {"ok": true, "state": s}
		"heroPower":
			if s.phase != "play":
				return _fail("Le pouvoir de héros s’utilise pendant l’étape de jeu.")
			var err2: Variant = HeroPowerUse.use_hero_power(s, p, action)
			if err2 != null:
				return _fail(err2)
			Effects.remove_dead(s)
			res = {"ok": true, "state": s}
		"move":
			if s.phase != "combat":
				return _fail("On déplace ses serviteurs pendant l’étape de combat.")
			var err4: Variant = _move(s, p, action)
			if err4 != null:
				return _fail(err4)
			Effects.remove_dead(s)
			res = {"ok": true, "state": s}
		"attack":
			if s.phase != "combat":
				return _fail("On attaque pendant l’étape de combat.")
			var err3: Variant = _attack(s, p, action)
			if err3 != null:
				return _fail(err3)
			Effects.remove_dead(s)
			res = {"ok": true, "state": s}
		_:
			return _fail("Action inconnue.")
	if res.ok:
		Turn.settle(res.state)
	return res
