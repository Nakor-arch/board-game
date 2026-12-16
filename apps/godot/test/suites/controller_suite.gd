## Contrôleur de partie et textes de cartes (portés de controller.test.ts et cardText.test.ts de l'interface web).
extends RefCounted

const DataSuite = preload("res://test/suites/data_suite.gd")

const Util = preload("res://engine/util.gd")
const Cards = preload("res://engine/cards.gd")
const Controller = preload("res://game/controller.gd")
const CardText = preload("res://game/card_text.gd")
const H = preload("res://test/helpers.gd")


static func _cfg(n: int) -> Dictionary:
	return {"name": "Moi", "aiCount": n, "seed": 7}


static func _started(n: int = 1) -> Controller:
	var c := Controller.new(Controller.create_game(_cfg(n)), "human")
	c.start()
	return c


static func run(t) -> void:
	# create_game : joueurs et draft
	var s: Dictionary = Controller.create_game(_cfg(3))
	t.eq(s.players.map(func(p): return p.id), ["human", "ai0", "ai1", "ai2"], "create_game : identifiants")
	t.eq(s.players.map(func(p): return p.name), ["Moi", "IA 1", "IA 2", "IA 3"], "create_game : noms")
	t.eq(s.players.map(func(p): return p.isAI), [false, true, true, true], "create_game : IA")
	t.ok(s.phase == "draft", "create_game : draft")

	# draft puis début au tour de l'humain
	var c := _started(2)
	t.ok(c.view().draft.offers.size() == 6, "les six peuples sont proposés")
	t.ok(c.dispatch({"type": "choosePeople", "player": "human", "peopleId": c.view().draft.offers[0]}) == null, "choix accepté")
	t.ok(c.view().phase == "play", "phase de jeu après le draft")
	t.ok(c.view().players[c.view().current].id == "human", "tour de l'humain")
	var kinds: Dictionary = {}
	for p in c.view().players:
		kinds[p.peopleId] = true
	t.ok(kinds.size() == 3, "trois peuples différents")

	# action refusée : message, état inchangé, aucune notification
	var c2 := _started()
	var count := [0]
	c2.changed.connect(func(): count[0] += 1)
	var before: String = Util.canonical(c2.state)
	var err: Variant = c2.dispatch({"type": "nextStep", "player": "human"})
	t.ok(err != null and str(err).contains("peuple"), "refus avec message : %s" % str(err))
	t.ok(Util.canonical(c2.state) == before, "état inchangé après un refus")
	t.ok(count[0] == 0, "aucune notification après un refus")

	# une notification par dispatch réussi ; les IA jouent puis rendent la main
	var c3 := _started()
	c3.dispatch({"type": "choosePeople", "player": "human", "peopleId": c3.view().draft.offers[0]})
	var n3 := [0]
	c3.changed.connect(func(): n3[0] += 1)
	c3.dispatch({"type": "nextStep", "player": "human"})
	t.ok(c3.view().phase == "combat", "phase de combat")
	c3.dispatch({"type": "nextStep", "player": "human"})
	t.ok(n3[0] == 2, "deux notifications (%d)" % n3[0])
	t.ok(c3.view().finished or c3.view().players[c3.view().current].id == "human", "les IA rendent la main")

	# frames : enregistrées dans l'ordre, vidées par take_frames, carte jouée identifiée
	var f: Array = c3.take_frames()
	t.ok(f.size() > 2, "frames enregistrées (%d)" % f.size())
	t.ok(c3.take_frames().size() == 0, "take_frames vide la file")
	t.ok(f[0].action.type == "choosePeople" and f[0].player == "human", "première frame : mon choix de peuple")
	var played: Array = f.filter(func(fr): return fr.action.type == "playCard")
	for fr in played:
		t.ok(fr.has("cardId") and Cards.CARDS.has(fr.cardId), "frame carte jouée : cardId connu")
	t.ok(f.all(func(fr): return fr.has("state") and fr.has("player")), "chaque frame porte son état")

	# partie entière en passant les étapes : se termine
	var c4 := _started(2)
	c4.dispatch({"type": "choosePeople", "player": "human", "peopleId": c4.view().draft.offers[0]})
	var guard := 0
	while not c4.state.finished and guard < 2000:
		guard += 1
		t.ok(c4.state.players[c4.state.current].id == "human", "tour de l'humain attendu")
		if c4.state.players[c4.state.current].id != "human":
			break
		c4.dispatch({"type": "nextStep", "player": "human"})
	t.ok(c4.state.finished, "la partie se termine")

	# une action d'IA refusée est remplacée par un timeout (jamais de blocage)
	var st: Dictionary = H.mk_state(2)
	st.players[0].isAI = true
	st.players[0].hand = ["soldat"]
	st.players[0].mana = 0
	st.phase = "play"
	var c5 := Controller.new(st, "ai0")
	c5.start()
	t.ok(c5.state.players[c5.state.current].id != "human" or c5.state.finished, "les IA ont joué sans blocage")

	# textes de cartes : sans undefined ni NaN ; spot-checks ; égalité avec le TS
	for id in Cards.CARDS:
		var txt: String = CardText.describe_card(Cards.CARDS[id])
		t.ok(not txt.contains("null") and not txt.contains("nan"), "texte sain : " + id)
		var cd: Dictionary = Cards.CARDS[id]
		if cd.type == "spell" or cd.has("battlecry") or cd.get("keywords", []).size() > 0:
			t.ok(txt.length() > 0, "texte non vide : " + id)
	t.ok(CardText.describe_card(Cards.CARDS["eclair"]).contains("3 dégâts"), "éclair")
	t.ok(CardText.describe_card(Cards.CARDS["sentinelle"]).contains("Provocation"), "provocation")
	t.ok(CardText.describe_card(Cards.CARDS["cavalier"]).contains("Charge"), "charge")
	t.ok(CardText.describe_card(Cards.CARDS["seigneur-orque"]).contains("Cri de guerre"), "cri de guerre")
	t.ok(CardText.describe_card(Cards.CARDS["floraison"]).contains("Invoque 2 Rejeton"), "invocation")
	t.ok(CardText.describe_card(Cards.CARDS["soldat"]) == "", "soldat sans texte")
	t.ok(CardText.describe_effect({"kind": "damage", "amount": 2, "target": "allEnemyMinions"}).contains("tous les serviteurs"), "dégâts de zone")
	t.ok(CardText.describe_effect({"kind": "heal", "amount": 3, "target": "friendlyAny"}) == "Soigne 3", "soin")
	t.ok(CardText.describe_effect({"kind": "buff", "attack": 2, "health": 2, "target": "friendlyMinion"}) == "+2/+2 à un serviteur allié", "buff")
	t.ok(CardText.describe_effect({"kind": "draw", "amount": 2}) == "Pioche 2 cartes", "pioche 2")
	t.ok(CardText.describe_effect({"kind": "draw", "amount": 1}) == "Pioche 1 carte", "pioche 1")
	t.ok(CardText.describe_effect({"kind": "armor", "amount": 2}) == "+2 armure", "armure")
	var st_static: Dictionary = Util.load_json("res://test/golden/static.json")
	if st_static.has("cardTexts"):
		for id in st_static.cardTexts:
			if DataSuite.REBALANCED.has(id):
				continue
			t.eq(CardText.describe_card(Cards.CARDS[id]), st_static.cardTexts[id], "texte identique au TS : " + id)
	else:
		t.ok(false, "static.json : cardTexts absent (régénérer avec npm run godot:golden)")
