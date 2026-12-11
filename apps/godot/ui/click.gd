## Aide commune : détecte un clic gauche sur un contrôle.
## Souris : le clic part à l'appui. Tactile (appui émulé en clic par Godot) : le clic part au relâchement, au même endroit
## (à `MOVE_LIMIT` près) et sur le contrôle : un glissement qui commence sur une carte ne la joue pas.
extends RefCounted

const MOVE_LIMIT := 16.0


static func is_press(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


static func is_touch_event(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION


## Vrai quand `event` déclenche le clic du contrôle `control` (positions locales au contrôle).
static func tap(control: Control, event: InputEvent) -> bool:
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not is_touch_event(event):
		return event.pressed
	if event.pressed:
		control.set_meta("tap_start", event.position)
		return false
	if not control.has_meta("tap_start"):
		return false
	var start: Vector2 = control.get_meta("tap_start")
	control.remove_meta("tap_start")
	return start.distance_to(event.position) <= MOVE_LIMIT and Rect2(Vector2.ZERO, control.size).has_point(event.position)
