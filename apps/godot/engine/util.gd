## Utilitaires du moteur : encodage canonique, empreinte, tri stable, normalisation du JSON.
## Aucune dépendance au rendu : utilisable par un serveur.
extends RefCounted


## Encodage canonique (identique à scripts/canonical.ts) : clés triées, entiers sans « .0 », pas d'espace.
static func canonical(v: Variant) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "true" if v else "false"
		TYPE_INT:
			return str(v)
		TYPE_FLOAT:
			return _float(v)
		TYPE_STRING, TYPE_STRING_NAME:
			return _string(str(v))
		TYPE_ARRAY:
			var parts: PackedStringArray = []
			for x in v:
				parts.append(canonical(x))
			return "[" + ",".join(parts) + "]"
		TYPE_DICTIONARY:
			var keys: Array = v.keys()
			keys.sort_custom(func(a, b): return _cmp_codepoints(str(a), str(b)) < 0)
			var parts: PackedStringArray = []
			for k in keys:
				parts.append(_string(str(k)) + ":" + canonical(v[k]))
			return "{" + ",".join(parts) + "}"
	push_error("canonical : type non pris en charge " + str(typeof(v)))
	return "null"


static func _float(f: float) -> String:
	if is_equal_approx(f, floor(f)) and absf(f) < 9007199254740992.0:
		return str(int(f))
	return str(f)


static func _cmp_codepoints(a: String, b: String) -> int:
	var n: int = mini(a.length(), b.length())
	for i in n:
		var ca: int = a.unicode_at(i)
		var cb: int = b.unicode_at(i)
		if ca != cb:
			return -1 if ca < cb else 1
	return a.length() - b.length()


static func _string(s: String) -> String:
	var out := "\""
	for i in s.length():
		var c: int = s.unicode_at(i)
		match c:
			34: out += "\\\""
			92: out += "\\\\"
			8: out += "\\b"
			12: out += "\\f"
			10: out += "\\n"
			13: out += "\\r"
			9: out += "\\t"
			_:
				if c < 0x20:
					out += "\\u%04x" % c
				else:
					out += String.chr(c)
	return out + "\""


## FNV-1a 32 bits sur les octets UTF-8, en hexadécimal (8 caractères minuscules).
static func fnv1a(s: String) -> String:
	var h: int = 0x811c9dc5
	for b in s.to_utf8_buffer():
		h = h ^ b
		h = (h * 0x01000193) & 0xFFFFFFFF
	return "%08x" % h


static func hash(v: Variant) -> String:
	return fnv1a(canonical(v))


## Tri stable (copie triée). `cmp(a, b)` renvoie un entier négatif, nul ou positif comme un comparateur JS.
static func stable_sort(arr: Array, cmp: Callable) -> Array:
	var items: Array = []
	for i in arr.size():
		items.append([i, arr[i]])
	items.sort_custom(func(a, b):
		var c: int = cmp.call(a[1], b[1])
		if c != 0:
			return c < 0
		return a[0] < b[0])
	var out: Array = []
	for it in items:
		out.append(it[1])
	return out


## Le JSON de Godot lit tous les nombres en flottants : on remet en entier ceux qui le sont.
static func normalize(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			if is_equal_approx(v, floor(v)) and absf(v) < 9007199254740992.0:
				return int(v)
			return v
		TYPE_ARRAY:
			var a: Array = []
			for x in v:
				a.append(normalize(x))
			return a
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			for k in v:
				d[k] = normalize(v[k])
			return d
	return v


static func load_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("fichier introuvable : " + path)
		return null
	return normalize(JSON.parse_string(f.get_as_text()))


## Valeur d'un champ d'un dictionnaire, ou null si `obj` n'est pas un dictionnaire ou si la clé est absente
## (une action venue du réseau ou du JSON peut avoir n'importe quelle forme : jamais d'accès direct).
static func field(obj: Variant, key: String) -> Variant:
	if typeof(obj) == TYPE_DICTIONARY:
		return obj.get(key)
	return null


## Égalité stricte comme `===` du TS : même type et même valeur (jamais d'erreur sur des types différents).
static func same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


## Équivalent de la « véracité » JavaScript pour les valeurs que peut contenir une action JSON.
static func truthy(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL:
			return false
		TYPE_BOOL:
			return v
		TYPE_INT:
			return v != 0
		TYPE_FLOAT:
			return v != 0.0
		TYPE_STRING:
			return v != ""
	return true
