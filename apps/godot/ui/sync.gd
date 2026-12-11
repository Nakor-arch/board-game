## Réconciliation d'une liste de nœuds enfants par clé : crée les manquants, met à jour les existants
## (le même nœud est conservé tant que la clé est stable), supprime les disparus, conserve l'ordre.
extends RefCounted

const KEY_META := "sync_key"


## key_fn(item) -> Variant (convertie en String) ; make_fn(item) -> Node ; update_fn(node, item) -> void.
static func sync(container: Node, items: Array, key_fn: Callable, make_fn: Callable, update_fn: Callable) -> void:
	var existing: Dictionary = {}
	for child in container.get_children():
		if child.has_meta(KEY_META):
			existing[child.get_meta(KEY_META)] = child
	var wanted: Dictionary = {}
	for item in items:
		wanted[str(key_fn.call(item))] = true
	for k in existing:
		if not wanted.has(k):
			var gone: Node = existing[k]
			container.remove_child(gone)
			gone.queue_free()
	for i in items.size():
		var key: String = str(key_fn.call(items[i]))
		var node: Node = existing[key] if existing.has(key) and wanted.has(key) else null
		if node == null:
			node = make_fn.call(items[i])
			node.set_meta(KEY_META, key)
			container.add_child(node)
		container.move_child(node, i)
		update_fn.call(node, items[i])
