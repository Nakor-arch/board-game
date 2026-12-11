## Parties entières à travers la session : un « humain scripté » clique comme le ferait un joueur.
extends RefCounted

const Session = preload("res://game/session.gd")
const Ai = preload("res://engine/ai.gd")


## Rejoue une action choisie par l'IA en passant par les clics de la session.
static func _click_action(s, a: Dictionary) -> void:
	match a.type:
		"playCard":
			s.click_hand(a.handIndex)
			if s.mode.kind == "cardTarget" and a.has("target"):
				_click_target(s, a.target)
		"heroPower":
			s.click_power()
			if s.mode.kind == "powerTarget" and a.has("target"):
				_click_target(s, a.target)
			elif s.mode.kind == "powerDiscard":
				s.click_hand(a.handIndex)
		"attack":
			s.click_minion(a.attacker)
			if s.mode.kind == "attack":
				_click_target(s, a.target)
		_:
			s.click_step()


static func _click_target(s, target: Dictionary) -> void:
	if target.kind == "hero":
		s.click_hero(target.player)
	else:
		s.click_minion(target.uid)


## Joue une partie. mode : "ai" (clique comme l'IA), "passive" (ne fait rien, les chronos jouent).
static func play(s, mode: String, stats: Dictionary) -> void:
	var errors: Array = []
	s.changed.connect(func(): if s.error != "": errors.append(s.error))
	var steps: int = 0
	var t: float = 0.0
	while not s.view.finished and steps < 400000:
		steps += 1
		if s.locked:
			s.pump(0.2)
			t += 0.2
		elif s.view.phase == "draft":
			if s.view.draft.offers.size() > 0:
				s.choose_people(s.view.draft.offers[0])
			else:
				s.pump(0.2)
		elif s.my_turn and mode == "ai":
			_click_action(s, Ai.choose_action(s.view))
		else:
			s.pump(1.0)
			t += 1.0
	stats["errors"] = errors
	stats["steps"] = steps


static func run(t) -> void:
	for n in [2, 3, 4]:
		for seed in [1, 2, 3]:
			var s := Session.new({"name": "Moi", "aiCount": n - 1, "seed": seed})
			var stats: Dictionary = {}
			play(s, "ai", stats)
			var label: String = "%d joueurs graine %d" % [n, seed]
			t.ok(s.view.finished and s.view.round > 3, label + " : partie terminée (%d pas, manche %d)" % [stats.steps, s.view.round])
			print("  ", label, " : ", stats.steps, " pas, manche ", s.view.round, ", vainqueur ", s.view.get("winner"))
			t.ok(stats.errors.is_empty(), label + " : aucune erreur affichée " + str(stats.errors.slice(0, 2)))
			var board_ok: bool = true
			for p in s.view.players:
				board_ok = board_ok and p.board.size() <= 5 and p.hp <= 30
			t.ok(board_ok, label + " : plateaux et vie dans les limites")
			s.dispose()
	# humain passif : tout se joue par les chronos (dont un humain éliminé qui regarde les IA finir)
	for n in [2, 4]:
		var s := Session.new({"name": "Moi", "aiCount": n - 1, "seed": 9})
		var stats: Dictionary = {}
		play(s, "passive", stats)
		t.ok(s.view.finished, "%d joueurs, humain passif : partie terminée" % n)
		s.dispose()
