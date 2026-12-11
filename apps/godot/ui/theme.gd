## Couleurs et fabriques de styles communes (étape 2 : sobre ; le style complet est l'étape 3).
extends RefCounted

const Peoples = preload("res://engine/peoples.gd")

const BG := Color("#1b1712")
const PANEL := Color("#2b2419")
const PANEL_LIGHT := Color("#3a3023")
const TEXT := Color("#f1e8d6")
const MUTED := Color("#a89c85")
const GOOD := Color("#4ade80")     # jouable, prêt
const TARGET := Color("#ef4444")   # cible valide
const SELECT := Color("#facc15")   # sélection
const ERROR := Color("#f87171")


static func people_color(people_id: Variant) -> Color:
	if people_id != null and Peoples.IDENTITY.has(people_id):
		return Color(Peoples.IDENTITY[people_id].color)
	return MUTED


static func box(fill: Color, border: Color, border_width: int = 2, radius: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


static func label(text: String, size: int = 14, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
