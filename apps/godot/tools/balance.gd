## Équilibre des peuples par parties IA contre IA (headless) :
##   godot --headless --path apps/godot -s res://tools/balance.gd -- <sortie.json> [parties par duel et par ordre = 10] [parties à 4 joueurs = 60]
## Duels à 2 joueurs : chaque paire de peuples, dans les deux ordres de jeu, sur plusieurs graines. Parties à 4 joueurs : 4 peuples tirés
## parmi les six, sièges tournants. Résultats : victoires, durée, fin par élimination ou par limite de manches.
extends SceneTree

const Game = preload("res://engine/game.gd")
const Actions = preload("res://engine/actions.gd")
const Ai = preload("res://engine/ai.gd")
const View = preload("res://engine/view.gd")
const PEOPLES := ["orques", "fermiers", "nains", "nomades", "marchands", "sylvains"]


static func play(people: Array, seed_value: int) -> Dictionary:
	var players: Array = []
	for i in people.size():
		players.append({"id": "p%d" % i, "name": "IA%d" % i, "isAI": true, "peopleId": people[i]})
	var s: Dictionary = Game.new_game({"seed": seed_value, "players": players})
	var steps: int = 0
	while not s.finished and steps < 6000:
		var id: String = s.players[s.current].id
		var r: Dictionary = Actions.apply_action(s, Ai.choose_action(View.view_for(s, id)))
		if not r.ok:
			return {"error": r.error}
		s = r.state
		steps += 1
	var alive: int = 0
	for p in s.players:
		if p.alive:
			alive += 1
	var win: int = -1
	for i in s.players.size():
		if s.winner == s.players[i].id:
			win = i
	return {"winner": win, "rounds": s.round, "alive": alive, "finished": s.finished, "steps": steps}


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/balance.json"
	var per: int = int(args[1]) if args.size() > 1 else 10
	var free4: int = int(args[2]) if args.size() > 2 else 60
	var duels: Dictionary = {}   # "a|b" -> {a_wins, b_wins, draws, rounds, a_first_wins, games, limit}
	for i in PEOPLES.size():
		for j in range(i + 1, PEOPLES.size()):
			var key: String = "%s|%s" % [PEOPLES[i], PEOPLES[j]]
			var d: Dictionary = {"a": 0, "b": 0, "draw": 0, "rounds": 0, "first": 0, "games": 0, "limit": 0, "err": 0}
			for order in 2:
				var pair: Array = [PEOPLES[i], PEOPLES[j]] if order == 0 else [PEOPLES[j], PEOPLES[i]]
				for k in per:
					var r: Dictionary = play(pair, 1000 * (i * 6 + j) + k + 1)
					if r.has("error"):
						d.err += 1
						continue
					d.games += 1
					d.rounds += r.rounds
					if not r.finished or r.alive > 1:
						d.limit += 1
					if r.winner < 0:
						d.draw += 1
					else:
						if r.winner == 0:
							d.first += 1
						var won: String = pair[r.winner]
						if won == PEOPLES[i]:
							d.a += 1
						else:
							d.b += 1
			duels[key] = d
			print("duel ", key, " ", d)
	var four: Dictionary = {}
	for p in PEOPLES:
		four[p] = {"games": 0, "wins": 0}
	var seat_wins: Array = [0, 0, 0, 0]
	var rounds4: int = 0
	var games4: int = 0
	for g in free4:
		var pool: Array = PEOPLES.duplicate()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7000 + g
		for x in range(pool.size() - 1, 0, -1):
			var y: int = rng.randi_range(0, x)
			var tmp: String = pool[x]
			pool[x] = pool[y]
			pool[y] = tmp
		var four_people: Array = pool.slice(0, 4)
		var r: Dictionary = play(four_people, 9000 + g)
		if r.has("error"):
			continue
		games4 += 1
		rounds4 += r.rounds
		for p in four_people:
			four[p].games += 1
		if r.winner >= 0:
			four[four_people[r.winner]].wins += 1
			seat_wins[r.winner] += 1
	var report: Dictionary = {"duels": duels, "four": four, "seat_wins": seat_wins, "rounds4": rounds4, "games4": games4, "per": per}
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("FIN ", out)
	quit()
