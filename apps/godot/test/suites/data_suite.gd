extends RefCounted

const Util = preload("res://engine/util.gd")
const Config = preload("res://engine/config.gd")
const Peoples = preload("res://engine/peoples.gd")
const Rng = preload("res://engine/rng.gd")
const DraftOffers = preload("res://engine/draft_offers.gd")
const Cards = preload("res://engine/cards.gd")
const Decks = preload("res://engine/decks.gd")
const HeroPowers = preload("res://engine/hero_powers.gd")


## Cartes d'origine rééquilibrées depuis (simulations IA, `tools/balance.gd`) : elles diffèrent volontairement de l'archive TypeScript.
const REBALANCED := ["berserker", "hurlement", "seigneur-orque", "brute", "epouvantail", "moisson", "taureau", "grange", "vieux-paysan", "forgeron", "garde-de-pierre", "chamane", "cavalier-des-dunes", "dryade", "floraison", "ent"]


static func run(t) -> void:
	var st: Dictionary = Util.load_json("res://test/golden/static.json")
	var c: Dictionary = st.config.duplicate()
	c.erase("MAX_BOARD")   # ces deux constantes ont changé avec le mode territoire (nourriture, decks de 30)
	c.erase("DECK_SIZE")
	t.eq({
		"HERO_HP": Config.HERO_HP, "MAX_MANA": Config.MAX_MANA, "START_HAND": Config.START_HAND, "MAX_HAND": Config.MAX_HAND,
		"MAX_ROUNDS": Config.MAX_ROUNDS, "HERO_POWER_COST": Config.HERO_POWER_COST, "FATIGUE_DAMAGE": Config.FATIGUE_DAMAGE,
		"STEP_SECONDS": Config.STEP_SECONDS,
	}, c, "config (hors constantes du nouveau mode)")
	t.eq(Peoples.IDS, st.peoples.ids, "peuples : ordre")
	t.eq(Peoples.IDENTITY, st.peoples.identity, "peuples : identités")
	var kept: Array = st.cards.map(func(card: Dictionary) -> Dictionary: return Cards.CARDS[card.id] if REBALANCED.has(card.id) else card)
	t.eq(Cards.list.slice(0, st.cards.size()), kept, "cartes d'origine : liste ordonnée (les nouvelles sont ajoutées à la suite)")
	for card in st.cards:
		if not REBALANCED.has(card.id):
			t.eq(Cards.CARDS[card.id], card, "carte " + card.id)
	for p in Peoples.IDS:
		var deck: Array = Decks.build_deck(p)
		t.ok(deck.size() == Config.DECK_SIZE and Config.DECK_SIZE == 30, "deck de 30 cartes : " + p)
		var own: int = 0
		for id in deck:
			t.ok(Cards.CARDS.has(id), "carte connue du deck : " + id)
			if Cards.CARDS[id].get("peopleId") == p:
				own += 1
		t.ok(own == 15 and deck.size() - own == 15, "deck 15 de peuple + 15 neutres : " + p)
		for entry in Decks.SIGNATURE[p]:
			t.ok(deck.count(entry[0]) == entry[1] and entry[1] >= 2 and entry[1] <= 4, "%d exemplaires de %s chez %s" % [entry[1], entry[0], p])
	var d: Array = Decks.build_deck("orques")
	d.append("x")
	t.ok(Decks.PEOPLE_DECKS["orques"].size() == Config.DECK_SIZE, "build_deck renvoie une copie")
	var powers: Dictionary = st.heroPowers.duplicate(true)
	powers["orques"] = HeroPowers.HERO_POWERS["orques"]   # Rage rééquilibrée : +2 attaque
	powers["nains"] = HeroPowers.HERO_POWERS["nains"]     # Bouclier de pierre rééquilibré : +1 armure
	t.eq(HeroPowers.HERO_POWERS, powers, "pouvoirs de héros")
	for entry in st.rng:
		var seed: int = entry.seed
		for i in entry.steps.size():
			var r: Array = Rng.next_u32(seed)
			t.eq({"u32": r[0], "next": r[1]}, entry.steps[i], "rng graine %d tirage %d" % [entry.seed, i])
			seed = r[1]
	t.ok(Rng.imul(0xFFFFFFFF, 0xFFFFFFFF) == 1, "imul(-1,-1) = 1")
	t.ok(Rng.imul(0x80000000, 2) == 0, "imul déborde modulo 2^32")
	# draft : tous les peuples libres sont proposés ; un tirage (graine) pour les IA
	var all: Dictionary = DraftOffers.draw_offers(5, [])
	t.eq(all.offers, Peoples.IDS, "draft : les six peuples sont proposés")
	t.ok(Peoples.IDS.has(all.pick), "draft : un peuple tiré pour les IA")
	var rest: Dictionary = DraftOffers.draw_offers(all.rng, ["orques", "nains"])
	t.ok(rest.offers.size() == 4 and not rest.offers.has("orques") and not rest.offers.has("nains") and rest.offers.has(rest.pick), "draft : seuls les peuples libres sont proposés")
	t.ok(DraftOffers.draw_offers(5, []) == all, "draft : tirage déterministe")
