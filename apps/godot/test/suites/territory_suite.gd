## Mode territoire : création, pose, terraformation, conversion, isolement.
extends RefCounted

const Game = preload("res://engine/game.gd")
const Board = preload("res://engine/board.gd")
const Territory = preload("res://engine/territory.gd")
const View = preload("res://engine/view.gd")
const FromView = preload("res://engine/from_view.gd")
const Actions = preload("res://engine/actions.gd")
const Effects = preload("res://engine/effects.gd")


static func _new(n: int) -> Dictionary:
	var players: Array = []
	for i in n:
		players.append({"id": "p%d" % i, "name": "J%d" % i, "isAI": i > 0})
	return Game.new_game({"seed": 7, "players": players})


static func run(t) -> void:
	_creation(t)
	_placement(t)


## Partie à 2 en étape de jeu : le joueur p0 a 10 de mana et trois Soldats en main.
static func _play_state() -> Dictionary:
	var s: Dictionary = _new(2)
	s.phase = "play"
	s.current = 0
	s.players[0].mana = 10
	s.players[0].maxMana = 10
	s.players[0].hand = ["soldat", "soldat", "soldat", "sentinelle"]
	return s


static func _free_neighbors(s: Dictionary, cell: int) -> Array:
	return Board.neighbors(cell).filter(func(c): return s.cells[c].kind == "neutral" and s.cells[c].uid == 0)


static func _play(s: Dictionary, hand_index: int, cell: int) -> Dictionary:
	return Actions.apply_action(s, {"type": "playCard", "player": "p0", "handIndex": hand_index, "cell": cell})


## Place une créature adverse (avec ou sans Provocation) sur une case, sans passer par les règles.
static func _put_enemy(s: Dictionary, cell: int, taunt: bool) -> void:
	var m: Dictionary = Effects.summon_minion(s, s.players[1], "sentinelle" if taunt else "soldat", cell)
	s.cells[cell].kind = "terraformed"
	s.cells[cell].owner = "p1"
	m.exhausted = false


static func _placement(t) -> void:
	var s: Dictionary = _play_state()
	var cap: int = s.players[0].capital
	var nb: Array = _free_neighbors(s, cap)
	t.ok(nb.size() >= 2, "la capitale a au moins deux voisines libres")
	# case neutre voisine du territoire : posée, elle passe en terraformation
	var r: Dictionary = _play(s, 0, nb[0])
	t.ok(r.ok, "pose sur une case neutre voisine de la capitale")
	var s1: Dictionary = r.state
	t.ok(s1.cells[nb[0]].kind == "terraforming" and s1.cells[nb[0]].owner == "p0" and s1.cells[nb[0]].uid != 0, "la case est en terraformation du joueur")
	t.ok(s1.players[0].terraUsed, "la terraformation du tour est utilisée")
	t.ok(s1.players[0].board.size() == 1 and s1.players[0].board[0].cell == nb[0], "la créature connaît sa case")
	# une seule terraformation par tour
	var r2: Dictionary = _play(s1, 0, nb[1])
	t.ok(not r2.ok and r2.error.contains("Une seule"), "deuxième terraformation du tour refusée")
	# case déjà occupée
	var r3: Dictionary = _play(s1, 0, nb[0])
	t.ok(not r3.ok and r3.error.contains("occupée"), "case occupée refusée")
	# la capitale ne se couvre pas
	var r4: Dictionary = _play(s, 0, cap)
	t.ok(not r4.ok and r4.error.contains("capitale"), "case de capitale refusée")
	# case neutre loin du territoire
	var far: int = -1
	for i in s.cells.size():
		if s.cells[i].kind == "neutral" and Board.distance(cap, i) >= 3:
			far = i
			break
	var r5: Dictionary = _play(s, 0, far)
	t.ok(not r5.ok and r5.error.contains("toucher"), "case neutre non adjacente refusée")
	# case terraformée du joueur : permise même après la terraformation du tour
	var s2: Dictionary = _play_state()
	s2.cells[nb[1]].kind = "terraformed"
	s2.cells[nb[1]].owner = "p0"
	var r6: Dictionary = Actions.apply_action(_play_after_terra(s2, nb[0]), {"type": "playCard", "player": "p0", "handIndex": 0, "cell": nb[1]})
	t.ok(r6.ok, "pose sur une case déjà terraformée, même après une terraformation")
	# case terraformée d'un adversaire
	var s3: Dictionary = _play_state()
	s3.cells[nb[0]].kind = "terraformed"
	s3.cells[nb[0]].owner = "p1"
	var r7: Dictionary = _play(s3, 0, nb[0])
	t.ok(not r7.ok and r7.error.contains("adversaire"), "case terraformée d'un adversaire refusée")
	# pas de case : indice hors plateau ou absent
	var r8: Dictionary = Actions.apply_action(s, {"type": "playCard", "player": "p0", "handIndex": 0})
	t.ok(not r8.ok, "une créature se pose toujours sur une case")
	# barrage de Provocation adverse : les voisines de la créature sont interdites (pose et invocation)
	var s4: Dictionary = _play_state()
	var guard_cell: int = -1
	for c in Board.neighbors(nb[0]):
		if s4.cells[c].kind == "neutral" and c != cap and not Board.adjacent(c, cap):
			guard_cell = c
			break
	_put_enemy(s4, guard_cell, true)
	var banned: Dictionary = Territory.barrage(s4, "p0")
	t.ok(banned.has(nb[0]) and not banned.has(guard_cell), "le barrage couvre les voisines de la Provocation, pas sa propre case")
	var r9: Dictionary = _play(s4, 0, nb[0])
	t.ok(not r9.ok and r9.error.contains("barrage"), "pose dans la zone de barrage refusée")
	t.ok(Territory.summon_cell(s4, s4.players[0], cap) != nb[0], "une invocation ne se pose pas dans la zone de barrage")
	var s5: Dictionary = _play_state()
	_put_enemy(s5, guard_cell, false)
	t.ok(Territory.barrage(s5, "p0").is_empty(), "une créature sans Provocation ne forme pas de barrage")
	# invocation : le Rejeton du pouvoir des Sylvains va sur une case libre terraformée la plus proche de la capitale
	var s6: Dictionary = _play_state()
	s6.players[0].peopleId = "sylvains"
	var none: Dictionary = Actions.apply_action(s6, {"type": "heroPower", "player": "p0"})
	t.ok(not none.ok and none.error.contains("case libre"), "Pousse sans case terraformée libre échoue")
	s6.cells[nb[0]].kind = "terraformed"
	s6.cells[nb[0]].owner = "p0"
	var pow: Dictionary = Actions.apply_action(s6, {"type": "heroPower", "player": "p0"})
	t.ok(pow.ok and pow.state.players[0].board.size() == 1 and pow.state.players[0].board[0].cell == nb[0], "Pousse invoque un Rejeton sur la case terraformée libre")
	t.ok(pow.ok and pow.state.cells[nb[0]].kind == "terraformed", "une invocation ne lance pas de terraformation")


## Pose une créature sur `cell` comme si la terraformation du tour avait déjà eu lieu.
static func _play_after_terra(s: Dictionary, cell: int) -> Dictionary:
	var out: Dictionary = s.duplicate(true)
	out.players[0].terraUsed = true
	return out


static func _creation(t) -> void:
	for n in [2, 3, 4]:
		var s: Dictionary = _new(n)
		t.ok(s.cells.size() == Board.count(), "%d joueurs : une case par case du plateau" % n)
		var caps: int = 0
		for c in s.cells:
			if c.kind == "capital":
				caps += 1
			else:
				t.ok(c.kind == "neutral" and c.owner == "" and c.uid == 0, "%d joueurs : le reste du plateau est neutre" % n)
		t.ok(caps == n, "%d joueurs : %d capitales" % [n, n])
		for i in n:
			var p: Dictionary = s.players[i]
			t.ok(s.cells[p.capital].kind == "capital" and s.cells[p.capital].owner == p.id, "%d joueurs : la capitale de %s lui appartient" % [n, p.id])
			t.ok(Territory.count(s, p.id) == 1, "%d joueurs : le territoire de départ vaut 1" % n)
			t.ok(not p.terraUsed, "%d joueurs : aucune terraformation utilisée" % n)
		var v: Dictionary = View.view_for(s, "p0")
		t.eq(v.cells, s.cells, "%d joueurs : la vue garde le plateau" % n)
		t.eq(FromView.state_from_view(v).cells, s.cells, "%d joueurs : l'état reconstruit garde le plateau" % n)
