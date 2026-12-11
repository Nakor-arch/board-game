## Propriété des secteurs de la table : chaque joueur tient d'abord le sien ; quand un joueur est éliminé,
## tous les secteurs qu'il tenait passent à celui qui a joué l'action fatale. Sans vainqueur connu : secteur vacant ("").
extends RefCounted


## Au départ : chacun tient son secteur ; un joueur déjà éliminé (partie reprise en cours) laisse un secteur vacant.
static func initial(players: Array) -> Dictionary:
	var owners: Dictionary = {}
	for p in players:
		owners[p.id] = p.id if p.alive else ""
	return owners


## `before`/`after` : joueurs avant et après l'action ; `killer` : id du joueur qui a joué l'action (ou null).
static func after_action(owners: Dictionary, before: Array, after: Array, killer: Variant) -> Dictionary:
	var out: Dictionary = owners.duplicate()
	var alive_after: Dictionary = {}
	for p in after:
		alive_after[p.id] = p.alive
	var fallen: Array = []
	for p in before:
		if p.alive and not alive_after.get(p.id, true):
			fallen.append(p.id)
	for victim in fallen:
		var new_owner: String = ""
		if killer != null and killer != victim and alive_after.get(killer, false):
			new_owner = killer
		for sector in out:
			if out[sector] == victim:
				out[sector] = new_owner
	return out
