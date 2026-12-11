## Assertions minimales pour le lanceur de tests.
extends RefCounted

const Util = preload("res://engine/util.gd")

var tree: SceneTree
var count: int = 0
var failures: Array[String] = []


func ok(cond: bool, label: String) -> void:
	count += 1
	if not cond:
		failures.append(label)


## Égalité par encodage canonique (insensible à l'ordre des clés et à int/float entier).
func eq(actual: Variant, expected: Variant, label: String) -> void:
	count += 1
	var a: String = Util.canonical(actual)
	var e: String = Util.canonical(expected)
	if a != e:
		failures.append("%s\n    obtenu  : %s\n    attendu : %s" % [label, a.left(300), e.left(300)])
