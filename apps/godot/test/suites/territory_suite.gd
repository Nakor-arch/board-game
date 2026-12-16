## Mode territoire : création, pose, terraformation, conversion, isolement.
extends RefCounted

const Game = preload("res://engine/game.gd")
const Board = preload("res://engine/board.gd")
const Territory = preload("res://engine/territory.gd")
const View = preload("res://engine/view.gd")
const FromView = preload("res://engine/from_view.gd")
const Actions = preload("res://engine/actions.gd")
const Effects = preload("res://engine/effects.gd")
const Turn = preload("res://engine/turn.gd")
const Options = preload("res://engine/options.gd")
const Cards = preload("res://engine/cards.gd")
const Ai = preload("res://engine/ai.gd")
const Food = preload("res://engine/food.gd")
const Tiers = preload("res://engine/tiers.gd")


static func _new(n: int) -> Dictionary:
	var players: Array = []
	for i in n:
		players.append({"id": "p%d" % i, "name": "J%d" % i, "isAI": i > 0})
	return Game.new_game({"seed": 7, "players": players})


static func run(t) -> void:
	_creation(t)
	_placement(t)
	_turn_start(t)
	_moves(t)
	_disconnected(t)
	_attacks(t)
	_endgame(t)
	_new_cards(t)
	_mechanics(t)
	_food(t)
	_tiers(t)
	_scripted(t)
	_ai(t)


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
	# mur de Provocation : tout le territoire d'un joueur qui a une Provocation est interdit aux créatures ennemies
	var s4: Dictionary = _play_state()
	var guard_cell: int = -1
	for c in Board.neighbors(nb[0]):
		if s4.cells[c].kind == "neutral" and c != cap and not Board.adjacent(c, cap):
			guard_cell = c
			break
	_put_enemy(s4, guard_cell, true)
	var banned: Dictionary = Territory.barrage(s4, "p0")
	var all_enemy: bool = true
	for i in s4.cells.size():
		if s4.cells[i].owner == "p1" and not banned.has(i):
			all_enemy = false
	t.ok(all_enemy and banned.has(guard_cell) and banned.has(s4.players[1].capital) and not banned.has(nb[0]), "le mur couvre tout le territoire adverse (capitale et case de la Provocation), pas les cases neutres")
	var r9: Dictionary = _play(s4, 0, guard_cell)
	t.ok(not r9.ok, "pose sur le territoire protégé refusée")
	var s5: Dictionary = _play_state()
	_put_enemy(s5, guard_cell, false)
	t.ok(Territory.barrage(s5, "p0").is_empty(), "sans Provocation, pas de mur")
	var s5b: Dictionary = _play_state()
	_put_enemy(s5b, guard_cell, true)
	s5b.players[1].board[0].health = 0
	Effects.remove_dead(s5b)
	t.ok(Territory.barrage(s5b, "p0").is_empty(), "la Provocation morte, le mur tombe")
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


## Un territoire coupé de la capitale devient neutre.
static func _disconnected(t) -> void:
	var s: Dictionary = _new(2)
	var cap: int = s.players[0].capital
	var near: int = Board.neighbors(cap)[0]
	var chain: int = -1
	for nb in Board.neighbors(near):
		if nb != cap and s.cells[nb].kind == "neutral" and not Board.adjacent(cap, nb):
			chain = nb
			break
	var far: int = -1
	for i in s.cells.size():
		if s.cells[i].kind == "neutral" and not Board.adjacent(near, i) and i != near and not Board.neighbors(i).has(chain) and i != chain:
			far = i
			break
	_own(s, near, "terraformed", "p0")
	_own(s, chain, "terraformed", "p0")
	_own(s, far, "terraformed", "p0")
	Territory.settle_isolated(s)
	t.ok(s.cells[near].kind == "terraformed" and s.cells[chain].kind == "terraformed", "territoire relié à la capitale : conservé")
	t.ok(s.cells[far].kind == "neutral" and s.cells[far].owner == "", "case coupée de la capitale : neutre")
	# la case qui reliait est reprise : la suite est coupée à son tour
	_own(s, near, "neutral", "")
	Territory.settle_isolated(s)
	t.ok(s.cells[chain].kind == "neutral", "la chaîne coupée de la capitale devient neutre")
	# une terraformation qui ne touche plus de case reliée est abandonnée
	var s2: Dictionary = _new(2)
	_own(s2, far, "terraforming", "p0")
	s2.players[0].terraUsed = true
	Territory.settle_isolated(s2)
	t.ok(s2.cells[far].kind == "neutral" and not s2.players[0].terraUsed, "terraformation coupée de la capitale : abandonnée")


static func _own(s: Dictionary, cell: int, kind: String, owner: String) -> void:
	s.cells[cell].kind = kind
	s.cells[cell].owner = owner


## Une case de l'intérieur (6 voisines) dont chaque voisine touche une case hors de l'anneau (l'isolement ne se propage pas).
static func _inner_cell(s: Dictionary) -> int:
	for i in s.cells.size():
		var ring: Array = Board.neighbors(i)
		if ring.size() != 6 or s.cells[i].kind != "neutral" or not ring.all(func(n): return s.cells[n].kind == "neutral"):
			continue
		var open_ring: bool = ring.all(func(n): return Board.neighbors(n).any(func(m): return m != i and not ring.has(m) and s.cells[m].kind == "neutral"))
		if open_ring:
			return i
	return -1


static func _turn_start(t) -> void:
	# conversion au début du tour du poseur seulement, et seulement si la créature vit
	var s: Dictionary = _play_state()
	var cap: int = s.players[0].capital
	var nb: Array = _free_neighbors(s, cap)
	var posed: Dictionary = _play(s, 0, nb[0]).state
	posed.current = 0
	var other_turn: Dictionary = posed.duplicate(true)
	Turn.advance_turn(other_turn)   # tour de p1 : la case de p0 reste en terraformation
	t.ok(other_turn.cells[nb[0]].kind == "terraforming", "la conversion attend le prochain tour du poseur")
	Turn.advance_turn(other_turn)   # retour à p0 (p1 passe)
	t.ok(other_turn.cells[nb[0]].kind == "terraformed" and other_turn.cells[nb[0]].owner == "p0", "au début de son tour, la case devient terraformée")
	t.ok(Territory.count(other_turn, "p0") == 2 and not other_turn.players[0].terraUsed, "territoire 2 et terraformation de nouveau disponible")
	# créature disparue : la case retombe neutre
	var dead: Dictionary = posed.duplicate(true)
	dead.players[0].board = []
	dead.cells[nb[0]].uid = 0
	Turn.advance_turn(dead)
	Turn.advance_turn(dead)
	t.ok(dead.cells[nb[0]].kind == "neutral" and dead.cells[nb[0]].owner == "", "sans créature, la conversion échoue : case neutre")
	# case isolée : entourée d'un seul peuple → ce peuple
	var s2: Dictionary = _new(2)
	var mid: int = _inner_cell(s2)
	for n in Board.neighbors(mid):
		_own(s2, n, "terraformed", "p0")
	for i in s2.cells.size():   # territoire relié à la capitale : toutes les cases libres autour de la case du milieu, jusqu'à la capitale
		if s2.cells[i].kind == "neutral" and i != mid and s2.cells[i].owner == "":
			_own(s2, i, "terraformed", "p0")
	_own(s2, mid, "neutral", "")
	Territory.settle_isolated(s2)
	t.ok(s2.cells[mid].kind == "terraformed" and s2.cells[mid].owner == "p0", "case isolée : prend le peuple qui l'entoure")
	# entre deux peuples → neutre (même si elle appartenait à l'un d'eux)
	var s3: Dictionary = _new(2)
	var nbs: Array = Board.neighbors(mid)
	for k in nbs.size():
		_own(s3, nbs[k], "terraformed", "p0" if k % 2 == 0 else "p1")
	_own(s3, mid, "terraformed", "p0")
	Territory.settle_isolated(s3)
	t.ok(s3.cells[mid].kind == "neutral" and s3.cells[mid].owner == "", "case entre deux peuples : neutre")
	# une voisine neutre ou en terraformation empêche l'isolement
	var s4: Dictionary = _new(2)
	for n in nbs:
		_own(s4, n, "terraformed", "p0")
	_own(s4, nbs[0], "terraforming", "p0")
	Territory.settle_isolated(s4)
	t.ok(s4.cells[mid].kind == "neutral", "une voisine en terraformation empêche l'isolement")
	# la capitale n'est jamais convertie
	var s5: Dictionary = _new(2)
	var cap1: int = s5.players[1].capital
	for n in Board.neighbors(cap1):
		_own(s5, n, "terraformed", "p0")
	Territory.settle_isolated(s5)
	t.ok(s5.cells[cap1].kind == "capital" and s5.cells[cap1].owner == "p1", "la capitale n'est jamais convertie")
	# le bord du plateau compte comme un mur : une case de bord entourée par un seul peuple est reprise
	var edge: int = -1
	var s6: Dictionary = _new(2)
	for i in s6.cells.size():
		if Board.neighbors(i).size() < 6 and s6.cells[i].kind == "neutral" and Board.neighbors(i).all(func(n): return s6.cells[n].kind == "neutral"):
			edge = i
			break
	for n in Board.neighbors(edge):
		_own(s6, n, "terraformed", "p1")
	Territory.settle_isolated(s6)
	t.ok(s6.cells[edge].kind == "terraformed" and s6.cells[edge].owner == "p1", "case de bord entourée d'un seul peuple : reprise")
	# damier à deux peuples : la résolution se termine
	var s7: Dictionary = _new(2)
	for i in s7.cells.size():
		if s7.cells[i].kind != "capital":
			_own(s7, i, "terraformed", "p0" if (i % 2 == 0) else "p1")
	Territory.settle_isolated(s7)
	t.ok(true, "damier à deux peuples : fin de la résolution sans boucle infinie")


## Partie à 2 en étape de combat : un Soldat prêt de p0 sur une case terraformée voisine de sa capitale.
static func _combat_state() -> Array:
	var s: Dictionary = _new(2)
	s.phase = "combat"
	s.current = 0
	var cap: int = s.players[0].capital
	var home: int = _free_neighbors(s, cap)[0]
	_own(s, home, "terraformed", "p0")
	var m: Dictionary = Effects.summon_minion(s, s.players[0], "soldat", home)
	m.exhausted = false
	return [s, m, home]


static func _move_to(s: Dictionary, uid: int, cell: int) -> Dictionary:
	return Actions.apply_action(s, {"type": "move", "player": "p0", "uid": uid, "cell": cell})


static func _moves(t) -> void:
	var r: Array = _combat_state()
	var s: Dictionary = r[0]
	var m: Dictionary = r[1]
	var home: int = r[2]
	var targets: Array = _free_neighbors(s, home)
	# vers une case neutre : terraformation, la case de départ reste terraformée
	var a: Dictionary = _move_to(s, m.uid, targets[0])
	t.ok(a.ok, "déplacement vers une case neutre voisine")
	var s1: Dictionary = a.state
	t.ok(s1.cells[targets[0]].kind == "terraforming" and s1.cells[targets[0]].owner == "p0" and s1.cells[targets[0]].uid == m.uid, "la case d'arrivée passe en terraformation")
	t.ok(s1.cells[home].uid == 0 and s1.cells[home].kind == "terraformed", "la case de départ est libérée et reste terraformée")
	t.ok(s1.players[0].terraUsed and s1.players[0].board[0].cell == targets[0] and s1.players[0].board[0].moved, "terraformation du tour utilisée, serviteur déplacé")
	# un seul déplacement par tour
	var b: Dictionary = _move_to(s1, m.uid, home)
	t.ok(not b.ok and b.error.contains("déjà bougé"), "un seul déplacement par tour")
	# quitter une case en terraformation l'abandonne
	var s1b: Dictionary = s1.duplicate(true)
	s1b.players[0].board[0].moved = false
	var c: Dictionary = _move_to(s1b, m.uid, home)
	t.ok(c.ok and c.state.cells[targets[0]].kind == "neutral" and c.state.cells[targets[0]].owner == "", "quitter une case en terraformation la rend neutre")
	t.ok(not c.state.players[0].terraUsed, "abandonner une terraformation libère celle du tour")
	# la créature quitte une case en terraformation vers une autre case neutre collée au territoire : celle-ci est terraformée à son tour
	var chain: Array = _free_neighbors(s1b, home)
	chain.erase(targets[0])
	var hop: int = -1
	for i in chain:
		if Board.adjacent(targets[0], i):
			hop = i
			break
	if hop >= 0:
		var c2: Dictionary = _move_to(s1b, m.uid, hop)
		t.ok(c2.ok and c2.state.cells[hop].kind == "terraforming" and c2.state.cells[targets[0]].kind == "neutral", "déplacement d'une case en terraformation vers une case voisine du territoire : la nouvelle est terraformée")
	# case d'arrivée qui ne touche aucune case du territoire : pas de terraformation
	var away: int = -1
	for i in Board.neighbors(targets[0]):
		if s1b.cells[i].kind == "neutral" and s1b.cells[i].uid == 0 and not Territory._touches_territory(s1b, "p0", i):
			away = i
			break
	if away >= 0:
		var c3: Dictionary = _move_to(s1b, m.uid, away)
		t.ok(c3.ok and c3.state.cells[away].kind == "neutral" and c3.state.cells[away].uid == m.uid, "case non collée au territoire : elle reste neutre")
	t.ok(away >= 0 and hop >= 0, "les deux scénarios de chaîne de déplacements sont exercés")
	# limite atteinte : la case neutre reste neutre
	var s2: Dictionary = s.duplicate(true)
	s2.players[0].terraUsed = true
	var d: Dictionary = _move_to(s2, m.uid, targets[0])
	t.ok(d.ok and d.state.cells[targets[0]].kind == "neutral" and d.state.cells[targets[0]].uid == m.uid, "terraformation du tour déjà prise : la case reste neutre")
	# case ennemie vide : neutre puis terraformation du joueur
	var s3: Dictionary = s.duplicate(true)
	_own(s3, targets[0], "terraformed", "p1")
	var e: Dictionary = _move_to(s3, m.uid, targets[0])
	t.ok(e.ok and e.state.cells[targets[0]].kind == "terraforming" and e.state.cells[targets[0]].owner == "p0", "case ennemie vide : conquête lancée")
	# refus
	var f: Dictionary = _move_to(s, m.uid, s.players[0].capital)
	t.ok(not f.ok and f.error.contains("capitale"), "on n'entre pas sur une capitale")
	var far: int = -1
	for i in s.cells.size():
		if not Board.adjacent(home, i) and i != home and s.cells[i].kind == "neutral":
			far = i
			break
	var g: Dictionary = _move_to(s, m.uid, far)
	t.ok(not g.ok and g.error.contains("voisine"), "déplacement non adjacent refusé")
	var s4: Dictionary = s.duplicate(true)
	var blocker: Dictionary = Effects.summon_minion(s4, s4.players[0], "recrue", targets[1])
	var h: Dictionary = _move_to(s4, m.uid, targets[1])
	t.ok(not h.ok and h.error.contains("occupée"), "case occupée refusée")
	var s5: Dictionary = s.duplicate(true)
	s5.phase = "play"
	t.ok(not _move_to(s5, m.uid, targets[0]).ok, "on ne déplace pas pendant l'étape de jeu")
	var s6: Dictionary = s.duplicate(true)
	s6.players[0].board[0].exhausted = true
	t.ok(not _move_to(s6, m.uid, targets[0]).ok, "un serviteur épuisé ne bouge pas")
	# mur : une case vide du territoire d'un joueur à Provocation est interdite ; sans Provocation, on peut la prendre
	var s7: Dictionary = s.duplicate(true)
	s7.cells[targets[0]].kind = "terraformed"
	s7.cells[targets[0]].owner = "p1"
	var far_cell: int = -1
	for n in Board.neighbors(s7.players[1].capital):
		if s7.cells[n].kind == "neutral" and s7.cells[n].uid == 0:
			far_cell = n
			break
	_put_enemy(s7, far_cell, true)
	var k: Dictionary = _move_to(s7, m.uid, targets[0])
	t.ok(not k.ok and k.error.contains("barrage"), "mur : on n'entre pas sur une case vide d'un territoire protégé par une Provocation")
	# Charge : une créature à Charge posée ce tour peut bouger au combat
	var s8: Dictionary = _play_state()
	s8.players[0].hand = ["cavalier"]
	var cap0: int = s8.players[0].capital
	var spot: int = _free_neighbors(s8, cap0)[0]
	var posed: Dictionary = _play(s8, 0, spot).state
	posed.phase = "combat"
	var uid: int = posed.players[0].board[0].uid
	var nxt: int = _free_neighbors(posed, spot)[0]
	t.ok(_move_to(posed, uid, nxt).ok, "Charge : la créature peut bouger le tour de sa pose")
	# une créature posée sans Charge ne bouge pas le tour de sa pose
	var s9: Dictionary = _play_state()
	var posed2: Dictionary = _play(s9, 0, spot).state
	posed2.phase = "combat"
	t.ok(not _move_to(posed2, posed2.players[0].board[0].uid, _free_neighbors(posed2, spot)[0]).ok, "sans Charge, pas de déplacement le tour de la pose")


static func _hit(s: Dictionary, attacker: int, target: Dictionary) -> Dictionary:
	return Actions.apply_action(s, {"type": "attack", "player": "p0", "attacker": attacker, "target": target})


static func _attacks(t) -> void:
	var r: Array = _combat_state()
	var s: Dictionary = r[0]
	var m: Dictionary = r[1]
	var home: int = r[2]
	var nbs: Array = _free_neighbors(s, home)
	# créature adverse au contact : les deux se blessent (contre-attaque)
	var s1: Dictionary = s.duplicate(true)
	_put_enemy(s1, nbs[0], false)   # Soldat 3/3 adverse
	var foe: Dictionary = s1.players[1].board[0]
	var a: Dictionary = _hit(s1, m.uid, {"kind": "minion", "uid": foe.uid})
	t.ok(a.ok, "attaque d'une créature adjacente")
	t.ok(a.state.players[1].board.is_empty() and a.state.players[0].board.is_empty(), "3/3 contre 3/3 : les deux meurent (contre-attaque)")
	t.ok(a.state.cells[home].uid == 0 and a.state.cells[nbs[0]].uid == 0, "les cases des morts sont libérées")
	t.ok(a.state.cells[nbs[0]].kind == "terraformed", "une case terraformée le reste si la créature meurt")
	# cible trop loin
	var s2: Dictionary = s.duplicate(true)
	var far: int = -1
	for i in s2.cells.size():
		if Board.distance(home, i) == 3 and s2.cells[i].kind == "neutral":
			far = i
			break
	_put_enemy(s2, far, false)
	var b: Dictionary = _hit(s2, m.uid, {"kind": "minion", "uid": s2.players[1].board[0].uid})
	t.ok(not b.ok and b.error.contains("contact"), "cible non adjacente refusée")
	# Provocation : seules ses Provocations sont des cibles, même éloignées, pour qui touche le territoire ; l'attaquant choisit
	var s3: Dictionary = s.duplicate(true)
	_own(s3, nbs[1], "terraformed", "p1")
	var guard: Dictionary = Effects.summon_minion(s3, s3.players[1], "sentinelle", nbs[1])
	guard.exhausted = false
	var back: int = -1
	for c in s3.cells.size():
		if s3.cells[c].kind == "neutral" and s3.cells[c].uid == 0 and Board.distance(c, home) >= 3:
			back = c
			break
	_own(s3, back, "terraformed", "p1")
	var guard2: Dictionary = Effects.summon_minion(s3, s3.players[1], "rempart", back)
	var plain: Dictionary = Effects.summon_minion(s3, s3.players[1], "recrue", nbs[0])
	_own(s3, nbs[0], "terraformed", "p1")
	var c1: Dictionary = _hit(s3, m.uid, {"kind": "minion", "uid": plain.uid})
	t.ok(not c1.ok and c1.error.contains("Provocation"), "une créature voisine mais non protectrice ne se frappe pas tant qu'une Provocation protège")
	var c2: Dictionary = _hit(s3, m.uid, {"kind": "hero", "player": "p1"})
	t.ok(not c2.ok, "la capitale est protégée par la Provocation")
	var c3: Dictionary = _hit(s3, m.uid, {"kind": "minion", "uid": guard2.uid})
	t.ok(c3.ok, "on peut frapper une Provocation même éloignée (le territoire est touché) : %s" % c3.get("error", ""))
	var c4: Dictionary = _hit(s3, m.uid, {"kind": "minion", "uid": guard.uid})
	t.ok(c4.ok, "l'attaquant choisit parmi les Provocations")
	t.ok(c4.state.players[0].board.is_empty() or c4.state.players[0].board[0].health < 3, "la Provocation contre-attaque")
	var s3b: Dictionary = s3.duplicate(true)
	s3b.players[1].board = s3b.players[1].board.filter(func(x): return not x.keywords.has("taunt"))
	t.ok(_hit(s3b, m.uid, {"kind": "minion", "uid": plain.uid}).ok, "sans Provocation, on retrouve le contact simple")
	# loin du territoire : rien n'est atteignable
	var s3c: Dictionary = s3.duplicate(true)
	s3c.players[0].board[0].cell = _far_from(s3c, "p1")
	t.ok(not _hit(s3c, m.uid, {"kind": "minion", "uid": guard2.uid}).ok, "trop loin du territoire : pas d'attaque à distance")
	# capitale au contact : dégâts sans contre-attaque, armure d'abord
	var s4: Dictionary = s.duplicate(true)
	var cap1: int = s4.players[1].capital
	var next_to_cap: int = _free_neighbors(s4, cap1)[0]
	_own(s4, next_to_cap, "terraformed", "p0")
	var raider: Dictionary = Effects.summon_minion(s4, s4.players[0], "soldat", next_to_cap)
	raider.exhausted = false
	s4.players[1].armor = 1
	var d: Dictionary = _hit(s4, raider.uid, {"kind": "hero", "player": "p1"})
	t.ok(d.ok and d.state.players[1].hp == 30 - 2 and d.state.players[1].armor == 0, "la capitale encaisse (armure d'abord)")
	t.ok(d.state.players[0].board[0].health == 3, "la capitale ne contre-attaque pas")
	var e: Dictionary = _hit(s4, m.uid, {"kind": "hero", "player": "p1"})
	t.ok(not e.ok and e.error.contains("contact"), "capitale non adjacente refusée")
	# la créature qui convertissait une case meurt : la case redevient neutre sur-le-champ
	var s5: Dictionary = s.duplicate(true)
	var grower: Dictionary = Effects.summon_minion(s5, s5.players[1], "recrue", nbs[0])
	s5.cells[nbs[0]].kind = "terraforming"
	s5.cells[nbs[0]].owner = "p1"
	var f: Dictionary = _hit(s5, m.uid, {"kind": "minion", "uid": grower.uid})
	t.ok(f.ok and f.state.cells[nbs[0]].kind == "neutral" and f.state.cells[nbs[0]].owner == "", "tuer le convertisseur annule la conversion")
	# options : cibles adjacentes seulement
	var view: Dictionary = View.view_for(s1, "p0")
	var opts: Array = Options.attack_targets(view, m.uid)
	t.ok(opts.size() == 1 and opts[0].kind == "minion" and opts[0].uid == foe.uid, "options : la seule cible légale est la créature au contact")


static func _endgame(t) -> void:
	# capitale à 0 PV : éliminé, créatures disparues, cases neutres, dernier en vie gagne
	var r: Array = _combat_state()
	var s: Dictionary = r[0]
	var cap1: int = s.players[1].capital
	var spot: int = _free_neighbors(s, cap1)[0]
	_own(s, spot, "terraformed", "p1")
	var guard: Dictionary = Effects.summon_minion(s, s.players[1], "recrue", spot)
	_own(s, Board.neighbors(spot)[0] if s.cells[Board.neighbors(spot)[0]].kind == "neutral" else _free_neighbors(s, cap1)[1], "terraformed", "p1")
	var raid_cell: int = -1
	for n in Board.neighbors(cap1):
		if n != spot and s.cells[n].kind == "neutral" and s.cells[n].uid == 0:
			raid_cell = n
			break
	_own(s, raid_cell, "terraformed", "p0")
	var raider: Dictionary = Effects.summon_minion(s, s.players[0], "geant", raid_cell)
	raider.exhausted = false
	s.players[1].hp = 5
	var f: Dictionary = _hit(s, raider.uid, {"kind": "hero", "player": "p1"})
	t.ok(f.ok and not f.state.players[1].alive, "capitale à 0 PV : le joueur est éliminé")
	t.ok(f.state.players[1].board.is_empty(), "ses créatures disparaissent")
	var left: int = 0
	for c in f.state.cells:
		if c.owner == "p1":
			left += 1
	t.ok(left == 0 and f.state.cells[cap1].kind == "neutral", "ses cases, capitale comprise, deviennent neutres")
	t.ok(f.state.cells[spot].uid == 0, "la case de sa créature est libérée")
	t.ok(f.state.finished and f.state.winner == "p0", "dernier joueur en vie : victoire")
	# à 3 joueurs, la partie continue après une élimination
	var s3: Dictionary = _new(3)
	s3.phase = "combat"
	s3.current = 0
	s3.players[2].hp = 0
	Effects.remove_dead(s3)
	t.ok(not s3.finished and not s3.players[2].alive, "à 3 joueurs, l'élimination d'un seul ne termine pas la partie")
	# limite de tours : le plus grand territoire gagne, à égalité les PV de capitale
	var lim: Dictionary = _new(2)
	lim.round = 20
	lim.current = 1
	lim.phase = "combat"
	_own(lim, _free_neighbors(lim, lim.players[0].capital)[0], "terraformed", "p0")
	var res: Dictionary = Actions.apply_action(lim, {"type": "nextStep", "player": "p1"})
	t.ok(res.ok and res.state.finished and res.state.winner == "p0", "limite de tours : le plus grand territoire l'emporte")
	var lim2: Dictionary = _new(2)
	lim2.round = 20
	lim2.current = 1
	lim2.phase = "combat"
	lim2.players[1].hp = 10
	lim2.players[0].hp = 12
	var res2: Dictionary = Actions.apply_action(lim2, {"type": "nextStep", "player": "p1"})
	t.ok(res2.ok and res2.state.winner == "p0", "limite de tours : à égalité de territoire, les PV de capitale")


# --- partie scriptée : un robot glouton joue des parties entières, uniquement par actions légales -------------------------

static func _nearest_enemy_capital(s: Dictionary, me: Dictionary, from: int) -> int:
	var best: int = 1 << 30
	for p in s.players:
		if p.id != me.id and p.alive:
			best = mini(best, Board.distance(from, p.capital))
	return best


static func _bot_turn(s: Dictionary, stats: Dictionary) -> Dictionary:
	var me: Dictionary = s.players[s.current]
	var id: String = me.id
	if s.phase == "play":
		var progress := true
		while progress:
			progress = false
			me = s.players[s.current]
			for hi in me.hand.size():
				var card: Dictionary = Cards.CARDS[me.hand[hi]]
				if card.type != "minion" or card.cost > me.mana or Food.cost(s, me, card.id) > Food.available(s, me) or (card.has("battlecry") and Effects.needs_target(card.battlecry)):
					continue
				var best: int = -1
				var best_d: int = 1 << 30
				for cell in s.cells.size():
					if Territory.can_place(s, me, cell) == null:
						var d: int = _nearest_enemy_capital(s, me, cell)
						if d < best_d:
							best_d = d
							best = cell
				if best < 0:
					continue
				var r: Dictionary = Actions.apply_action(s, {"type": "playCard", "player": id, "handIndex": hi, "cell": best})
				stats.actions += 1
				if not r.ok:
					stats.errors.append(r.error)
					continue
				s = r.state
				progress = true
				break
		return Actions.apply_action(s, {"type": "nextStep", "player": id})
	# étape de combat : attaquer au contact, sinon avancer vers la capitale adverse la plus proche
	for m in s.players[s.current].board.duplicate(true):
		var cur: Variant = null
		for x in s.players[s.current].board:
			if x.uid == m.uid:
				cur = x
		if cur == null:
			continue
		var view: Dictionary = View.view_for(s, id)
		var targets: Array = Options.attack_targets(view, cur.uid)
		targets.sort_custom(func(a, b): return a.kind == "hero" and b.kind != "hero")
		for tg in targets:
			var r2: Dictionary = Actions.apply_action(s, {"type": "attack", "player": id, "attacker": cur.uid, "target": tg})
			if r2.ok:
				s = r2.state
				stats.actions += 1
				break
		cur = null
		for x in s.players[s.current].board:
			if x.uid == m.uid:
				cur = x
		if cur == null:
			continue
		var steps: Array = Board.neighbors(cur.cell).duplicate()
		steps.sort_custom(func(a, b): return _nearest_enemy_capital(s, s.players[s.current], a) < _nearest_enemy_capital(s, s.players[s.current], b))
		for cell in steps:
			var r3: Dictionary = Actions.apply_action(s, {"type": "move", "player": id, "uid": cur.uid, "cell": cell})
			if r3.ok:
				s = r3.state
				stats.actions += 1
				break
	if s.finished:
		return {"ok": true, "state": s}
	return Actions.apply_action(s, {"type": "nextStep", "player": id})


static func _scripted(t) -> void:
	for n in [2, 3, 4]:
		for seed_value in [1, 2, 3]:
			var players: Array = []
			for i in n:
				players.append({"id": "p%d" % i, "name": "J%d" % i, "isAI": true, "peopleId": ["sylvains", "orques", "nains", "nomades"][i]})
			var s: Dictionary = Game.new_game({"seed": seed_value, "players": players})
			var stats: Dictionary = {"actions": 0, "errors": []}
			var guard: int = 0
			while not s.finished and guard < 600:
				var r: Dictionary = _bot_turn(s, stats)
				if not r.ok:
					stats.errors.append(r.error)
					break
				s = r.state
				guard += 1
			var tag: String = "partie scriptée %d joueurs, graine %d" % [n, seed_value]
			t.ok(s.finished, tag + " : se termine (%d actions)" % stats.actions)
			t.ok(stats.errors.is_empty(), tag + " : aucune action légale refusée (%s)" % str(stats.errors.slice(0, 2)))
			var total: int = 0
			for p in s.players:
				total += Territory.count(s, p.id)
			t.ok(total > s.players.filter(func(p): return p.alive).size(), tag + " : du territoire a été gagné")


# --- nourriture -------------------------------------------------------------------------------------------------------

static func _give_cells(s: Dictionary, pid: String, count: int) -> void:
	# transforme des cases neutres en cases du joueur (pour atteindre un palier), loin des capitales adverses
	var done: int = 0
	for i in s.cells.size():
		if done >= count:
			return
		if s.cells[i].kind == "neutral":
			s.cells[i].kind = "terraformed"
			s.cells[i].owner = pid
			done += 1


static func _food(t) -> void:
	var s: Dictionary = _play_state()
	var p: Dictionary = s.players[0]
	t.ok(Food.cost(s, p, "recrue") == 1 and Food.cost(s, p, "soldat") == 1 and Food.cost(s, p, "cavalier") == 2 and Food.cost(s, p, "geant") == 2, "coût 1 à 3 : 1 nourriture ; 4 et plus : 2")
	t.ok(Food.cost(s, p, "eclair") == 0 and Food.cost(s, p, "rejeton") == 0, "sorts et Rejeton : 0 nourriture")
	t.ok(Food.available(s, p) == 10, "10 nourritures libres au départ")
	# la nourriture borne le nombre de créatures
	var cap: int = p.capital
	var spots: Array = []
	for i in s.cells.size():
		if spots.size() < 8:
			spots.append(i)
	var owned: Array = []
	for i in s.cells.size():
		if s.cells[i].kind == "neutral" and owned.size() < 7:
			owned.append(i)
	for c in owned:
		_own(s, c, "terraformed", "p0")
	p.hand = ["geant", "geant", "geant", "geant", "geant", "geant"]
	p.mana = 10
	var placed: int = 0
	var refused: String = ""
	for k in 6:
		var free_cell: int = -1
		for c in owned:
			if s.cells[c].uid == 0 and Territory.can_place(s, p, c) == null:
				free_cell = c
				break
		var r: Dictionary = _play(s, 0, free_cell)
		if r.ok:
			s = r.state
			p = s.players[0]
			p.mana = 10
			placed += 1
		else:
			refused = r.error
			break
	t.ok(placed == 5 and refused.contains("nourriture"), "cinq Géants (2 chacun) remplissent les 10 nourritures, le sixième est refusé (%d, %s)" % [placed, refused])
	# la mort libère la nourriture
	var gone: Dictionary = s.duplicate(true)
	gone.players[0].board[0].health = 0
	Effects.remove_dead(gone)
	t.ok(Food.available(gone, gone.players[0]) == 2, "la mort d'un Géant libère 2 nourritures")
	# palier 7 : les créatures de peuple à 2 nourriture passent à 1, les neutres jamais
	var s2: Dictionary = _play_state()
	s2.players[0].peopleId = "nains"
	t.ok(Food.cost(s2, s2.players[0], "garde-de-pierre") == 2, "sous le palier 2, une carte de peuple à 4 mana et plus coûte 2")
	_give_cells(s2, "p0", 6)
	t.ok(Tiers.level(Territory.count(s2, "p0")) == 2, "7 cases : palier 2")
	t.ok(Food.cost(s2, s2.players[0], "garde-de-pierre") == 1, "au palier 2, une carte de peuple à 2 nourritures n'en coûte plus que 1")
	t.ok(Food.cost(s2, s2.players[0], "geant") == 2, "au palier 2, un neutre garde son coût")
	# perdre le palier ne tue personne mais peut bloquer les poses
	var s3: Dictionary = _play_state()
	s3.players[0].peopleId = "nains"
	_give_cells(s3, "p0", 6)
	for k in 5:
		var m: Dictionary = Effects.summon_minion(s3, s3.players[0], "garde-de-pierre", _free_owned(s3, "p0"))
	t.ok(Food.used(s3, s3.players[0]) == 5, "5 gardes de pierre à 1 nourriture au palier 2")
	for i in s3.cells.size():
		if s3.cells[i].owner == "p0" and s3.cells[i].kind == "terraformed" and s3.cells[i].uid == 0:
			s3.cells[i].kind = "neutral"
			s3.cells[i].owner = ""
	Effects.remove_dead(s3)
	t.ok(s3.players[0].board.size() == 5 and Food.used(s3, s3.players[0]) == 10, "perdre le palier : tout le monde vit, la nourriture grimpe à 10")


static func _free_owned(s: Dictionary, pid: String) -> int:
	for i in s.cells.size():
		if s.cells[i].owner == pid and s.cells[i].kind == "terraformed" and s.cells[i].uid == 0:
			return i
	return -1


# --- paliers ------------------------------------------------------------------------------------------------------------

static func _tiers(t) -> void:
	t.ok(Tiers.level(3) == 0 and Tiers.level(4) == 1 and Tiers.level(6) == 1 and Tiers.level(7) == 2 and Tiers.level(9) == 2 and Tiers.level(10) == 3, "seuils des paliers : 4, 7, 10")
	var s: Dictionary = _play_state()
	s.players[0].peopleId = "nains"
	_give_cells(s, "p0", 3)   # + la capitale : 4 cases
	var own: Dictionary = Effects.summon_minion(s, s.players[0], "garde-de-pierre", _free_owned(s, "p0"))   # peuple : 4/5
	var neutral_m: Dictionary = Effects.summon_minion(s, s.players[0], "soldat", _free_owned(s, "p0"))      # neutre : 3/3
	Effects.remove_dead(s)
	t.ok(own.attack == 5 and own.health == 6 and own.maxHealth == 6, "palier 1 : +1/+1 pour une créature de peuple")
	t.ok(neutral_m.attack == 3 and neutral_m.health == 3, "les neutres ne profitent jamais des paliers")
	_give_cells(s, "p0", 3)   # 7 cases
	Effects.remove_dead(s)
	t.ok(own.attack == 6 and own.health == 7, "palier 2 : +2/+2 au total (pas +3)")
	# perte de cases : le bonus disparaît, une créature qui tombe à 0 PV meurt, sa case et sa nourriture sont libérées
	own.health = 2   # blessée : 2/8 → 6 cases perdues ramène à 4/6 +... on retire 2 points de vie
	var lost: int = 0
	for i in s.cells.size():
		if lost < 4 and s.cells[i].owner == "p0" and s.cells[i].kind == "terraformed" and s.cells[i].uid == 0:
			s.cells[i].kind = "neutral"
			s.cells[i].owner = ""
			lost += 1
	var cell: int = own.cell
	Effects.remove_dead(s)   # 7 → 3 cases : palier 0, aura retirée (−2)
	t.ok(s.players[0].board.size() == 1 and s.players[0].board[0].cardId == "soldat", "aura retirée : la créature blessée à 2 PV meurt")
	t.ok(s.cells[cell].uid == 0, "sa case est libérée")
	# Rejeton : seulement chez les Sylvains
	var s2: Dictionary = _play_state()
	_give_cells(s2, "p0", 3)
	s2.players[0].peopleId = "sylvains"
	var rej: Dictionary = Effects.summon_minion(s2, s2.players[0], "rejeton", _free_owned(s2, "p0"))
	Effects.remove_dead(s2)
	t.ok(rej.attack == 2 and rej.health == 2, "un Rejeton de Sylvains profite du palier 1")
	var s3: Dictionary = _play_state()
	_give_cells(s3, "p0", 3)
	s3.players[0].peopleId = "nains"
	var rej2: Dictionary = Effects.summon_minion(s3, s3.players[0], "rejeton", _free_owned(s3, "p0"))
	Effects.remove_dead(s3)
	t.ok(rej2.attack == 1 and rej2.health == 1, "chez un autre peuple, le Rejeton est neutre : aucun bonus")


# --- IA : parties entières IA contre IA, uniquement par actions que le moteur accepte -----------------------------------

static func _ai(t) -> void:
	for n in [2, 3, 4]:
		for seed_value in [1, 2, 3, 4]:
			var players: Array = []
			for i in n:
				players.append({"id": "p%d" % i, "name": "IA%d" % i, "isAI": true, "peopleId": Peoples_ids(i)})
			var s: Dictionary = Game.new_game({"seed": seed_value, "players": players})
			var errors: Array = []
			var steps: int = 0
			var moved: int = 0
			var attacked: int = 0
			while not s.finished and steps < 4000:
				var id: String = s.players[s.current].id
				var action: Dictionary = Ai.choose_action(View.view_for(s, id))
				var r: Dictionary = Actions.apply_action(s, action)
				if not r.ok:
					errors.append("%s : %s" % [action.get("type"), r.error])
					break
				if action.type == "move":
					moved += 1
				elif action.type == "attack":
					attacked += 1
				s = r.state
				steps += 1
			var tag: String = "IA %d joueurs, graine %d" % [n, seed_value]
			t.ok(errors.is_empty(), tag + " : actions toujours légales " + str(errors))
			t.ok(s.finished, tag + " : la partie se termine (%d actions)" % steps)
			t.ok(moved > 0 and attacked > 0, tag + " : l'IA avance (%d) et attaque (%d)" % [moved, attacked])
	# jamais de pose sans case : la vue donne les cases légales
	var g: Dictionary = _play_state()
	g.players[0].hand = ["soldat"]
	var view: Dictionary = View.view_for(g, "p0")
	t.ok(Options.place_cells(view, 0).size() > 0, "Options.place_cells : des cases de pose existent")
	for c in Options.place_cells(view, 0):
		t.ok(Territory.can_place(g, g.players[0], c) == null, "case de pose légale %d" % c)


static func Peoples_ids(i: int) -> String:
	return ["sylvains", "orques", "nains", "nomades"][i]


# --- cartes ajoutées avec le mode territoire ---------------------------------------------------------------------------

static func _new_cards(t) -> void:
	var s: Dictionary = _play_state()
	var p: Dictionary = s.players[0]
	p.peopleId = "nains"
	var cap: int = p.capital
	var spot: int = _free_neighbors(s, cap)[0]
	p.hand = ["bastion", "rune-de-pierre"]
	p.mana = 10
	var r: Dictionary = _play(s, 0, spot)
	t.ok(r.ok and r.state.players[0].armor == 2 and r.state.players[0].board[0].health == 9 and "taunt" in r.state.players[0].board[0].keywords, "Bastion : 3/9, Provocation, +2 armure")
	var m: Dictionary = r.state.players[0].board[0]
	var r2: Dictionary = Actions.apply_action(r.state, {"type": "playCard", "player": "p0", "handIndex": 0, "target": {"kind": "minion", "uid": m.uid}})
	t.ok(r2.ok and r2.state.players[0].board[0].health == 12 and r2.state.players[0].board[0].attack == 3, "Rune de pierre : +0/+3")
	var s2: Dictionary = _play_state()
	s2.players[0].peopleId = "sylvains"
	for c in _free_neighbors(s2, s2.players[0].capital).slice(0, 5):
		_own(s2, c, "terraformed", "p0")   # les invocations se posent sur des cases terraformées libres
	s2.players[0].hand = ["racines", "druide-ancien"]
	s2.players[0].mana = 10
	var r3: Dictionary = Actions.apply_action(s2, {"type": "playCard", "player": "p0", "handIndex": 0})
	t.ok(r3.ok and r3.state.players[0].board.size() == 1 and r3.state.players[0].board[0].cardId == "rejeton", "Racines : invoque 1 Rejeton")
	var spot2: int = _free_owned(r3.state, "p0")
	var r4: Dictionary = _play(r3.state, 0, spot2)
	t.ok(r4.ok and r4.state.players[0].board.size() == 4, "Druide ancien : 1 + 2 Rejetons autour de lui (%d créatures)" % (r4.state.players[0].board.size() if r4.ok else -1))
	var s3: Dictionary = _play_state()
	s3.players[0].peopleId = "nomades"
	s3.players[0].hand = ["eclaireur-du-desert"]
	s3.players[0].mana = 10
	var before: int = s3.players[0].deck.size()
	var r5: Dictionary = _play(s3, 0, _free_neighbors(s3, s3.players[0].capital)[0])
	t.ok(r5.ok and r5.state.players[0].deck.size() == before - 1 and not r5.state.players[0].board[0].exhausted, "Éclaireur du désert : Charge et pioche 1")


# --- râle d'agonie et vol de vie ---------------------------------------------------------------------------------------

static func _mechanics(t) -> void:
	# vol de vie : la capitale récupère les dégâts infligés, jamais au-delà de 30
	var r: Array = _combat_state()
	var s: Dictionary = r[0]
	var home: int = r[2]
	var nb: int = _free_neighbors(s, home)[0]
	_put_enemy(s, nb, false)
	s.players[0].hp = 20
	s.players[0].board[0].keywords.append("lifesteal")
	var a: Dictionary = _hit(s, r[1].uid, {"kind": "minion", "uid": s.players[1].board[0].uid})
	t.ok(a.ok and a.state.players[0].hp == 23, "vol de vie : +3 PV à la capitale (%d)" % a.state.players[0].hp)
	var s2: Dictionary = s.duplicate(true)
	s2.players[0].hp = 29
	t.ok(_hit(s2, r[1].uid, {"kind": "minion", "uid": s2.players[1].board[0].uid}).state.players[0].hp == 30, "vol de vie plafonné à 30")
	t.ok(Cards.CARDS["vieux-paysan"].keywords.has("lifesteal"), "Vieux paysan : vol de vie")
	# râle d'agonie : la Louve laisse un Rejeton sur une case libre proche
	var w: Dictionary = _play_state()
	w.players[0].peopleId = "sylvains"
	var cap: int = w.players[0].capital
	for c in _free_neighbors(w, cap).slice(0, 4):
		_own(w, c, "terraformed", "p0")
	var spot: int = _free_owned(w, "p0")
	var wolf: Dictionary = Effects.summon_minion(w, w.players[0], "louve-des-bois", spot)
	wolf.health = -5   # même avec l'aura de palier ajoutée par remove_dead
	Effects.remove_dead(w)
	var board: Array = w.players[0].board
	t.ok(board.size() == 1 and board[0].cardId == "rejeton", "Louve des bois : meurt et laisse un Rejeton")
	t.ok(w.cells[spot].uid == 0 or w.cells[spot].uid == board[0].uid, "la case de la Louve est libérée (ou reprise par le Rejeton)")
	# râle d'agonie : la Grange soigne 4 à la capitale du propriétaire
	var g: Dictionary = _play_state()
	g.players[0].hp = 10
	var gcell: int = _free_neighbors(g, g.players[0].capital)[0]
	_own(g, gcell, "terraformed", "p0")
	var barn: Dictionary = Effects.summon_minion(g, g.players[0], "grange", gcell)
	barn.health = -5   # même avec l'aura de palier ajoutée par remove_dead
	Effects.remove_dead(g)
	t.ok(g.players[0].hp == 15 and g.players[0].board.is_empty(), "Grange : râle d'agonie, +5 PV (%d)" % g.players[0].hp)
	# un joueur éliminé ne déclenche pas de râle d'agonie
	var e: Dictionary = _play_state()
	e.players[0].hp = 0
	var ecell: int = _free_neighbors(e, e.players[0].capital)[0]
	_own(e, ecell, "terraformed", "p0")
	var barn2: Dictionary = Effects.summon_minion(e, e.players[0], "grange", ecell)
	barn2.health = -5   # même avec l'aura de palier ajoutée par remove_dead
	Effects.remove_dead(e)
	t.ok(not e.players[0].alive, "joueur éliminé : pas de râle d'agonie qui le ressuscite")


static func _far_from(s: Dictionary, pid: String) -> int:
	var best: int = 0
	var best_d: int = -1
	for i in s.cells.size():
		if s.cells[i].uid != 0:
			continue
		var d: int = 99
		for j in s.cells.size():
			if s.cells[j].owner == pid or s.cells[j].uid != 0:
				d = mini(d, Board.distance(i, j))
		if d > best_d:
			best_d = d
			best = i
	return best
