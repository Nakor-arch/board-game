## Animations de la lecture : élan et retour à l'attaque, secousse, nombres flottants, matérialisation, sort lancé.
## Pilotée par les signaux de la session ; ne change jamais un délai (tout tient dans la durée de la frame).
## `speed` accélère toutes les animations (1 = rythme normal) : les tests l'augmentent pour ne pas attendre.
extends Control

const Theme_ = preload("res://ui/theme.gd")
const Pace = preload("res://game/pace.gd")
const Diff = preload("res://visual/diff.gd")
const Settings = preload("res://visual/settings.gd")
const CardView = preload("res://ui/card_view.gd")
const Cards = preload("res://engine/cards.gd")
const Bolt = preload("res://ui/bolt.gd")

var screen
var session
var speed: float = 1.0
var temps: Array = []            # nœuds temporaires (flottants, carte lancée)
var _tweens: Array = []
var _lunge: Dictionary = {}      # uid -> {node, origin}
var _materialize: Array = []
var _paused: bool = false
var _shake_tween: Tween = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50


func bind(game_screen, s) -> void:
	screen = game_screen
	session = s
	s.frame_started.connect(_on_started)
	s.frame_shown.connect(_on_shown)
	s.changed.connect(_on_changed)


## Pause (arrière-plan, confirmation) : les animations en cours s'arrêtent et reprennent là où elles en étaient.
func set_paused(p: bool) -> void:
	_paused = p
	for tw in _tweens:
		if tw.is_valid():
			if p:
				tw.pause()
			else:
				tw.play()


func _tween() -> Tween:
	var tw: Tween = create_tween()
	if _paused:
		tw.pause()
	tw.set_speed_scale(speed)
	_tweens = _tweens.filter(func(x): return x.is_valid())
	_tweens.append(tw)
	return tw


func busy() -> bool:
	return not temps.is_empty() or not _lunge.is_empty() or _shake_tween != null and _shake_tween.is_valid()


func _target_node(t: Dictionary) -> Control:
	return screen.hero_node(t.player) if t.kind == "hero" else screen.minion_node(t.uid)


func _center(n: Control) -> Vector2:
	return n.global_position + n.size * n.scale / 2.0   # global_position est déjà celle du coin visible (le pivot est pris en compte)


# --- élan et retour ------------------------------------------------------------

func _on_started(frame: Dictionary, _view: Dictionary) -> void:
	if Settings.reduced_motion() or frame.action.type != "attack":
		return
	var att: Control = screen.minion_node(frame.action.attacker)
	var tgt: Control = _target_node(frame.action.target)
	if att == null or tgt == null:
		return
	var origin: Vector2 = att.global_position
	var delta: Vector2 = _center(tgt) - _center(att)
	att.pivot_offset = att.size / 2.0
	att.z_index = 10
	var tw: Tween = _tween().set_parallel(true)
	_lunge[frame.action.attacker] = {"node": att, "origin": origin, "tween": tw}
	tw.tween_property(att, "global_position", origin + delta, Pace.LUNGE).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(att, "scale", att.rest_scale * 1.25, Pace.LUNGE).set_ease(Tween.EASE_IN)


func _settle(uid: int) -> void:
	var info: Dictionary = _lunge.get(uid, {})
	_lunge.erase(uid)
	if info.is_empty() or not is_instance_valid(info.node):
		return
	var n: Control = info.node
	if info.tween.is_valid():
		info.tween.kill()  # l'élan en cours ne doit pas concurrencer le retour
	var tw: Tween = _tween().set_parallel(true)
	tw.tween_property(n, "global_position", info.origin, Pace.BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", n.rest_scale, Pace.BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(_restore.bind(n))


func _restore(n) -> void:
	if not is_instance_valid(n):
		return
	n.scale = n.rest_scale
	n.z_index = 0
	n.self_modulate.a = 1.0
	if n.get_child_count() > 0 and n.get_child(0) is CanvasItem:
		n.get_child(0).modulate.a = 1.0
	var parent: Node = n.get_parent()
	if parent is Container:
		parent.queue_sort()


# --- frame affichée -------------------------------------------------------------

func _on_shown(frame: Dictionary, previous: Dictionary, view: Dictionary) -> void:
	# L'attaquant est encore posé sur sa cible : ses nombres flottants partent de son emplacement d'origine (comme le web).
	var home: Dictionary = {}
	if frame.action.type == "attack":
		var info: Dictionary = _lunge.get(frame.action.attacker, {})
		if not info.is_empty() and is_instance_valid(info.node):
			home[frame.action.attacker] = info.origin + info.node.size / 2.0
		_settle(frame.action.attacker)
	var d: Dictionary = Diff.diff_views(previous, view)
	_shake(Diff.shake_intensity(d.changes))
	for c in d.changes:
		var n: Control = _target_node(c.target)
		if n == null:
			continue
		var at: Vector2 = _center(n)
		if c.target.kind == "minion" and home.has(c.target.uid):
			at = home[c.target.uid]
		if c.dead:
			_float(at, "✖", Color("#fb923c"))
		else:
			_float(at, ("+%d" if c.delta > 0 else "%d") % c.delta, Theme_.GOOD if c.delta > 0 else Theme_.TARGET)
	_hero_reactions(frame, previous, d)
	_materialize = d.newMinions
	if frame.action.type == "playCard" and d.newMinions.is_empty() and frame.has("cardId"):
		_cast(frame.cardId)
		var card: Dictionary = Cards.CARDS.get(frame.cardId, {})
		if card.get("type") == "spell" and card.effect.kind == "damage" and frame.action.get("target") != null and frame.action.target.kind == "hero":
			_bolt(frame.action.target)


## Le héros qui pose une créature désigne sa case ; celui d'un joueur qui perd une créature tape du pied ; celui qui l'a tuée lève les bras (l'auteur de l'action, ou, quand l'attaquant
## meurt en face, le propriétaire de la cible).
func _hero_reactions(frame: Dictionary, previous: Dictionary, d: Dictionary) -> void:
	var scene = screen.table_view.scene if screen.table_view != null else null
	if scene == null:
		return
	var actor: String = str(frame.action.get("player", ""))
	if frame.action.type == "playCard" and not d.newMinions.is_empty() and frame.action.get("cell") != null:
		scene.hero_point(actor, int(frame.action.cell))   # la créature posée depuis la main : le héros désigne sa case
	for c in d.changes:
		if not c.dead or c.target.kind != "minion":
			continue
		var owner_id: String = ""
		for p in previous.players:
			for m in p.board:
				if m.uid == c.target.uid:
					owner_id = p.id
		if owner_id == "":
			continue
		scene.hero_event(owner_id, "stomp")
		var killer: String = actor if owner_id != actor else ""
		if killer == "" and frame.action.type == "attack" and frame.action.target.kind == "minion":
			for p in previous.players:
				for m in p.board:
					if m.uid == frame.action.target.uid and p.id != owner_id:
						killer = p.id
		if killer != "" and killer != owner_id:
			scene.hero_event(killer, "cheer")


func _on_changed() -> void:
	if _materialize.is_empty():
		return
	for uid in _materialize:
		var n: Control = screen.minion_node(uid)
		if n == null or Settings.reduced_motion():
			continue
		n.pivot_offset = n.size / 2.0
		# le fond (self_modulate) et le contenu (premier enfant) apparaissent ensemble ; `modulate` reste à la vue (épuisé)
		n.self_modulate.a = 0.0
		var body: CanvasItem = n.get_child(0) if n.get_child_count() > 0 else null
		if body != null:
			body.modulate.a = 0.0
		n.scale = n.rest_scale * 0.6
		var tw: Tween = _tween().set_parallel(true)
		tw.tween_property(n, "self_modulate:a", 1.0, 0.5)
		if body != null:
			tw.tween_property(body, "modulate:a", 1.0, 0.5)
		tw.tween_property(n, "scale", n.rest_scale, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(_restore.bind(n))
	_materialize = []


# --- secousse ---------------------------------------------------------------------

func _shake(intensity: float) -> void:
	if intensity <= 0.0 or Settings.reduced_motion():
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	screen.world.position = Vector2.ZERO
	var offsets: Array = Diff.shake_offsets(intensity)
	_shake_tween = _tween()
	_shake_tween.tween_method(func(t: float) -> void:
		var f: float = t * (offsets.size() - 1)
		var i: int = mini(int(f), offsets.size() - 2)
		screen.world.position = offsets[i].lerp(offsets[i + 1], f - i), 0.0, 1.0, Pace.SHAKE)
	_shake_tween.tween_callback(func() -> void: screen.world.position = Vector2.ZERO)


# --- flottants et sort lancé ------------------------------------------------------

func _float(at: Vector2, text: String, color: Color) -> void:
	var l := Theme_.label(text, 24, color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.position = at - global_position - Vector2(12, 14)
	temps.append(l)
	var tw: Tween = _tween().set_parallel(true)
	if not Settings.reduced_motion():
		tw.tween_property(l, "position:y", l.position.y - 44.0, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(_drop.bind(l))


func _cast(card_id: String) -> void:
	var c := CardView.new()
	c.update(card_id, 0, true, null, false)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.pivot_offset = c.custom_minimum_size / 2.0
	c.size = c.custom_minimum_size
	c.position = size / 2.0 - c.size / 2.0 - Vector2(0, 40)
	c.modulate.a = 0.0
	c.scale = Vector2(0.7, 0.7)
	temps.append(c)
	var tw: Tween = _tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(c, "scale", Vector2(1.3, 1.3), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 0.0, 0.3).set_delay(0.3)
	tw.tween_callback(_drop.bind(c))


## Éclair du sort de dégâts : tombe du haut de l'écran sur la cible, scintille, puis s'éteint ; flash blanc de l'écran.
func _bolt(target: Dictionary) -> void:
	var n: Control = _target_node(target)
	if n == null or Settings.reduced_motion():
		return
	var at: Vector2 = _center(n) - global_position
	var b := Bolt.new()
	add_child(b)
	b.strike(Vector2(at.x + 30.0, -20.0), at, int(at.x) * 31 + int(at.y))
	var flash := ColorRect.new()
	flash.color = Color(0.85, 0.92, 1.0, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	temps.append(b)
	temps.append(flash)
	var tw: Tween = _tween()
	tw.tween_property(b, "strength", 1.0, 0.06)
	tw.parallel().tween_property(flash, "color:a", 0.35, 0.06)
	tw.tween_property(b, "strength", 0.35, 0.06)
	tw.parallel().tween_property(flash, "color:a", 0.0, 0.18)
	tw.tween_property(b, "strength", 1.0, 0.05)
	tw.parallel().tween_property(b, "impact", 1.0, 0.45)
	tw.tween_property(b, "strength", 0.0, 0.25)
	tw.tween_callback(_drop.bind(b))
	tw.tween_callback(_drop.bind(flash))


func _drop(n: Node) -> void:
	temps.erase(n)
	if is_instance_valid(n):
		n.queue_free()


## Arrête tout : plus aucun Tween, nœud temporaire ni décalage (« Rejouer », fin d'écran).
func clear() -> void:
	for tw in _tweens:
		if tw.is_valid():
			tw.kill()
	_tweens = []
	for n in temps:
		if is_instance_valid(n):
			n.queue_free()
	temps = []
	for uid in _lunge.keys():
		if is_instance_valid(_lunge[uid].node):
			_restore(_lunge[uid].node)
	_lunge = {}
	_materialize = []
	_shake_tween = null
	if screen != null and is_instance_valid(screen.world):
		screen.world.position = Vector2.ZERO
