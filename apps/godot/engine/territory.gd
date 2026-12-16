## Territoire : cases du plateau, pose, conversion, isolement (mode territoire). Fonctions pures sur l'état (Dictionary).
## Case : {"kind": "neutral"|"terraforming"|"terraformed"|"capital", "owner": id du joueur ("" si neutre), "uid": serviteur posé (0 = libre)}.
extends RefCounted

const Board = preload("res://engine/board.gd")


static func new_cell() -> Dictionary:
	return {"kind": "neutral", "owner": "", "uid": 0}


## Plateau de départ : tout neutre, sauf la capitale de chaque joueur (renseignée dans `player.capital`).
static func new_cells(players: Array) -> Array:
	var cells: Array = []
	for i in Board.count():
		cells.append(new_cell())
	for i in players.size():
		var c: int = Board.capital_cell(i, players.size())
		players[i]["capital"] = c
		cells[c] = {"kind": "capital", "owner": players[i].id, "uid": 0}
	return cells


## Cases terraformées (capitale comprise) du joueur : son territoire.
static func count(state: Dictionary, player_id: String) -> int:
	var n: int = 0
	for c in state.cells:
		if c.owner == player_id and (c.kind == "terraformed" or c.kind == "capital"):
			n += 1
	return n


## Cases interdites au joueur : tout le territoire (cases terraformées, en terraformation, capitale) d'un adversaire qui a une
## créature à Provocation en jeu — un mur que les créatures ennemies ne franchissent pas. {case: true}
static func barrage(state: Dictionary, player_id: String) -> Dictionary:
	var protected: Dictionary = {}
	for p in state.players:
		if p.id != player_id and p.alive and not taunts(p).is_empty():
			protected[p.id] = true
	var out: Dictionary = {}
	if protected.is_empty():
		return out
	for i in state.cells.size():
		if protected.has(state.cells[i].owner):
			out[i] = true
	return out


## Créatures à Provocation du joueur.
static func taunts(player: Dictionary) -> Array:
	return player.board.filter(func(m): return m.keywords.has("taunt") and m.get("cell", -1) >= 0)


## Le serviteur en `cell` touche-t-il quelque chose de `owner` : une de ses cases, sa capitale ou une de ses créatures ?
static func touches(state: Dictionary, cell: int, owner: Dictionary) -> bool:
	for nb in Board.neighbors(cell):
		if state.cells[nb].owner == owner.id:
			return true
	for m in owner.board:
		if Board.adjacent(cell, m.get("cell", -1)):
			return true
	return false


## null si un serviteur en `cell` peut frapper `target` ({kind, uid | player}) de `owner`, sinon la raison du refus.
## Sans Provocation : au contact de la cible. Avec Provocation : seules ses Provocations sont des cibles (même éloignées), pour qui
## touche son territoire ou ses créatures ; l'attaquant choisit parmi elles.
static func can_hit(state: Dictionary, cell: int, owner: Dictionary, target_minion: Variant) -> Variant:
	var guards: Array = taunts(owner)
	if guards.is_empty():
		var at: int = owner.capital if target_minion == null else target_minion.cell
		return null if Board.adjacent(cell, at) else "Cette cible est trop loin : on attaque au contact."
	if not touches(state, cell, owner):
		return "Cette cible est trop loin : on attaque au contact."
	if target_minion == null or not target_minion.keywords.has("taunt"):
		return "Une Provocation protège ce joueur : il faut la viser."
	return null


static func _touches_territory(state: Dictionary, player_id: String, cell: int) -> bool:
	for nb in Board.neighbors(cell):
		var c: Dictionary = state.cells[nb]
		if c.owner == player_id and (c.kind == "terraformed" or c.kind == "capital"):
			return true
	return false


## null si le joueur peut poser une créature sur `cell`, sinon la raison du refus.
static func can_place(state: Dictionary, player: Dictionary, cell: Variant) -> Variant:
	if typeof(cell) != TYPE_INT or cell < 0 or cell >= state.cells.size():
		return "Choisissez une case du plateau."
	var c: Dictionary = state.cells[cell]
	if c.kind == "capital":
		return "Une capitale ne peut pas être couverte."
	if c.uid != 0:
		return "Cette case est déjà occupée."
	if barrage(state, player.id).has(cell):
		return "Un barrage de Provocation protège ce territoire."
	if c.owner == player.id:
		return null
	if c.owner != "":
		return "Cette case appartient à un adversaire."
	if not _touches_territory(state, player.id, cell):
		return "La case doit toucher votre territoire."
	if player.terraUsed:
		return "Une seule nouvelle terraformation par tour."
	return null


## Pose le serviteur `uid` sur la case (déjà validée par `can_place`) : une case neutre passe en terraformation.
static func occupy(state: Dictionary, player: Dictionary, cell: int, uid: int) -> void:
	var c: Dictionary = state.cells[cell]
	if c.kind == "neutral":
		c.kind = "terraforming"
		c.owner = player.id
		player.terraUsed = true
	c.uid = uid


## Case libre terraformée du joueur la plus proche de `near` (invocations : ni terraformation ni barrage) ; -1 s'il n'y en a pas.
static func summon_cell(state: Dictionary, player: Dictionary, near: int) -> int:
	var banned: Dictionary = barrage(state, player.id)
	var best: int = -1
	var best_d: int = 1 << 30
	for i in state.cells.size():
		var c: Dictionary = state.cells[i]
		if c.owner == player.id and c.kind == "terraformed" and c.uid == 0 and not banned.has(i):
			var d: int = Board.distance(near, i)
			if d < best_d:
				best_d = d
				best = i
	return best


static func _find_minion(player: Dictionary, uid: int) -> Variant:
	for m in player.board:
		if m.uid == uid:
			return m
	return null


## Début du tour du joueur : ses cases en terraformation deviennent siennes si leur créature est toujours là, sinon neutres.
static func start_of_turn(state: Dictionary, player: Dictionary) -> void:
	player.terraUsed = false
	for c in state.cells:
		if c.kind == "terraforming" and c.owner == player.id:
			var m: Variant = _find_minion(player, c.uid) if c.uid != 0 else null
			if m != null and m.health > 0:
				c.kind = "terraformed"
			else:
				c.kind = "neutral"
				c.owner = ""
	settle_isolated(state)


## Une case (hors capitale) dont toutes les voisines sont terraformées prend le peuple qui l'entoure s'il est unique,
## sinon devient neutre. On recommence jusqu'à stabilité (le bord du plateau compte comme un mur).
static func settle_isolated(state: Dictionary) -> void:
	for _pass in state.cells.size() * 2:
		var changed: bool = false
		for i in state.cells.size():
			var c: Dictionary = state.cells[i]
			if c.kind == "capital":
				continue
			var owners: Dictionary = {}
			var all_owned: bool = true
			for nb in Board.neighbors(i):
				var o: Dictionary = state.cells[nb]
				if o.kind == "terraformed" or o.kind == "capital":
					owners[o.owner] = true
				else:
					all_owned = false
					break
			if not all_owned or owners.is_empty():
				continue
			if owners.size() == 1:
				var x: String = owners.keys()[0]
				if c.kind == "terraforming" and c.owner == x:
					continue   # sa conversion est déjà en route
				if c.kind != "terraformed" or c.owner != x:
					c.kind = "terraformed"
					c.owner = x
					changed = true
			elif c.kind != "neutral":
				c.kind = "neutral"
				c.owner = ""
				changed = true
		if prune_disconnected(state):
			changed = true
		if not changed:
			return


## Un territoire coupé de sa capitale devient neutre : une case terraformée doit être reliée à la capitale de son propriétaire par des cases
## terraformées ; une case en terraformation doit toucher une case reliée. Renvoie vrai si une case a changé.
static func prune_disconnected(state: Dictionary) -> bool:
	var linked: Dictionary = {}   # cases reliées à une capitale
	var queue: Array = []
	for i in state.cells.size():
		if state.cells[i].kind == "capital":
			linked[i] = true
			queue.append(i)
	while not queue.is_empty():
		var cur: int = queue.pop_back()
		for nb in Board.neighbors(cur):
			var o: Dictionary = state.cells[nb]
			if not linked.has(nb) and o.kind == "terraformed" and o.owner == state.cells[cur].owner:
				linked[nb] = true
				queue.append(nb)
	var changed: bool = false
	for i in state.cells.size():
		var c: Dictionary = state.cells[i]
		if linked.has(i) or c.kind == "neutral" or c.kind == "capital":
			continue
		var ok: bool = false
		if c.kind == "terraforming":
			for nb in Board.neighbors(i):
				if linked.has(nb) and state.cells[nb].owner == c.owner:
					ok = true
					break
		if not ok:
			if c.kind == "terraforming":
				for pl in state.players:
					if pl.id == c.owner:
						pl.terraUsed = false
			c.kind = "neutral"
			c.owner = ""
			changed = true
	return changed


## Déplace le serviteur `m` du joueur d'une case vers une case adjacente libre. Renvoie le refus ou null.
## Entrer sur une case neutre ou ennemie vide lance une terraformation si aucune autre n'est en cours et que la case touche le territoire
## du joueur (une seule à la fois) ; sinon la case reste neutre. Abandonner une case en terraformation libère la terraformation du tour.
static func move(state: Dictionary, player: Dictionary, m: Dictionary, cell: Variant) -> Variant:
	if m.exhausted:
		return "Ce serviteur vient d’arriver et ne peut pas encore bouger."
	if m.moved:
		return "Ce serviteur a déjà bougé ce tour."
	if typeof(cell) != TYPE_INT or cell < 0 or cell >= state.cells.size():
		return "Choisissez une case du plateau."
	if not Board.adjacent(m.cell, cell):
		return "Un serviteur avance d’une case voisine à la fois."
	var dest: Dictionary = state.cells[cell]
	if dest.kind == "capital":
		return "Une capitale ne peut pas être occupée : attaquez-la."
	if dest.uid != 0:
		return "Cette case est occupée : attaquez son occupant."
	if barrage(state, player.id).has(cell):
		return "Un barrage de Provocation protège ce territoire."
	var src: Dictionary = state.cells[m.cell]
	src.uid = 0
	if src.kind == "terraforming":
		src.kind = "neutral"   # la créature part : la conversion est abandonnée et la terraformation du tour redevient disponible
		src.owner = ""
		player.terraUsed = false
	if dest.owner != player.id:
		dest.kind = "neutral"
		dest.owner = ""
		# aucune autre case en terraformation et case collée au territoire : la créature lance la terraformation de sa case
		if not player.terraUsed and _touches_territory(state, player.id, cell):
			dest.kind = "terraforming"
			dest.owner = player.id
			player.terraUsed = true
	dest.uid = m.uid
	m.cell = cell
	m.moved = true
	settle_isolated(state)
	return null


## Un serviteur quitte le plateau (mort, élimination) : sa case est libérée ; une case qu'il était en train de convertir redevient neutre.
static func release(state: Dictionary, m: Dictionary) -> void:
	var cell: int = m.get("cell", -1)
	if cell < 0 or cell >= state.cells.size():
		return
	var c: Dictionary = state.cells[cell]
	if c.uid == m.uid:
		c.uid = 0
		if c.kind == "terraforming":
			for pl in state.players:
				if pl.id == c.owner:
					pl.terraUsed = false   # la conversion abandonnée libère la terraformation du tour
			c.kind = "neutral"
			c.owner = ""


## Un joueur est éliminé : toutes ses cases (capitale comprise) deviennent neutres, puis les cases isolées sont revues.
static func abandon(state: Dictionary, player_id: String) -> void:
	for c in state.cells:
		if c.owner == player_id:
			c.kind = "neutral"
			c.owner = ""
	settle_isolated(state)
