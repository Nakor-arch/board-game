extends RefCounted

const Util = preload("res://engine/util.gd")
const Config = preload("res://engine/config.gd")
const Peoples = preload("res://engine/peoples.gd")
const Rng = preload("res://engine/rng.gd")
const DraftOffers = preload("res://engine/draft_offers.gd")
const Cards = preload("res://engine/cards.gd")
const Decks = preload("res://engine/decks.gd")
const HeroPowers = preload("res://engine/hero_powers.gd")


static func run(t) -> void:
	var st: Dictionary = Util.load_json("res://test/golden/static.json")
	var c: Dictionary = st.config
	t.eq({
		"HERO_HP": Config.HERO_HP, "MAX_MANA": Config.MAX_MANA, "START_HAND": Config.START_HAND, "MAX_HAND": Config.MAX_HAND,
		"MAX_BOARD": Config.MAX_BOARD, "DECK_SIZE": Config.DECK_SIZE, "MAX_ROUNDS": Config.MAX_ROUNDS,
		"HERO_POWER_COST": Config.HERO_POWER_COST, "FATIGUE_DAMAGE": Config.FATIGUE_DAMAGE, "STEP_SECONDS": Config.STEP_SECONDS,
	}, c, "config")
	t.eq(Peoples.IDS, st.peoples.ids, "peuples : ordre")
	t.eq(Peoples.IDENTITY, st.peoples.identity, "peuples : identités")
	t.eq(Cards.list, st.cards, "cartes : liste ordonnée")
	for card in st.cards:
		t.eq(Cards.CARDS[card.id], card, "carte " + card.id)
	t.eq(Decks.PEOPLE_DECKS, st.decks, "decks")
	for p in Peoples.IDS:
		t.ok(Decks.build_deck(p).size() == Config.DECK_SIZE, "deck de 20 cartes : " + p)
	var d: Array = Decks.build_deck("orques")
	d.append("x")
	t.ok(Decks.PEOPLE_DECKS["orques"].size() == Config.DECK_SIZE, "build_deck renvoie une copie")
	t.eq(HeroPowers.HERO_POWERS, st.heroPowers, "pouvoirs de héros")
	for entry in st.rng:
		var seed: int = entry.seed
		for i in entry.steps.size():
			var r: Array = Rng.next_u32(seed)
			t.eq({"u32": r[0], "next": r[1]}, entry.steps[i], "rng graine %d tirage %d" % [entry.seed, i])
			seed = r[1]
	t.ok(Rng.imul(0xFFFFFFFF, 0xFFFFFFFF) == 1, "imul(-1,-1) = 1")
	t.ok(Rng.imul(0x80000000, 2) == 0, "imul déborde modulo 2^32")
	for o in st.offers:
		var r: Dictionary = DraftOffers.draw_offers(o.rng, o.taken)
		t.eq(r, {"offers": o.offers, "rng": o.rngOut}, "offres rng=%d taken=%d" % [o.rng, o.taken.size()])
