## Aide commune : détecte un clic gauche (ou un appui tactile, émulé en clic par Godot) sur un contrôle.
extends RefCounted


static func is_press(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
