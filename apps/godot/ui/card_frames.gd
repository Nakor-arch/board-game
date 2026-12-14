## Gabarits illustrés des cartes : une image par famille (neutre + 6 peuples) et par type (serviteur, sort), dans `assets/art/frames/`.
##   <famille>.webp       gabarit des serviteurs ;   <famille>_sort.webp   gabarit des sorts (sinon celui des serviteurs, sans force/vie).
## Chaque gabarit a sa disposition : zones en fractions de la carte (gauche, haut, largeur, hauteur), mesurées sur l'image.
extends RefCounted

const Art = preload("res://ui/art.gd")

const DARK := Color("#1d1710")
const LIGHT := Color("#f1e8d6")

## title / gem / art / type / text : zones ; stats : [] (aucun), [r] (un seul emplacement : « 3/4 »), [r1, r2] (attaque, vie) ;
## ink : couleur du titre et de la ligne de type ; stat_ink : couleur des chiffres.
const LAYOUTS := {
	"neutre": {
		"title": Rect2(0.095, 0.074, 0.67, 0.08), "gem": Rect2(0.79, 0.05, 0.13, 0.098), "art": Rect2(0.112, 0.152, 0.776, 0.392),
		"type": Rect2(0.105, 0.572, 0.79, 0.062), "text": Rect2(0.115, 0.648, 0.77, 0.255),
		"stats": [Rect2(0.715, 0.885, 0.1, 0.075), Rect2(0.83, 0.885, 0.1, 0.075)], "ink": DARK, "stat_ink": DARK,
	},
	"neutre_sort": {
		"title": Rect2(0.095, 0.074, 0.67, 0.08), "gem": Rect2(0.79, 0.05, 0.13, 0.098), "art": Rect2(0.112, 0.152, 0.776, 0.392),
		"type": Rect2(0.105, 0.572, 0.79, 0.062), "text": Rect2(0.115, 0.648, 0.77, 0.275),
		"stats": [], "ink": DARK, "stat_ink": DARK,
	},
	"sylvains": {
		"title": Rect2(0.11, 0.066, 0.57, 0.07), "gem": Rect2(0.78, 0.045, 0.10, 0.09), "art": Rect2(0.135, 0.155, 0.73, 0.375),
		"type": Rect2(0.15, 0.572, 0.68, 0.058), "text": Rect2(0.115, 0.668, 0.77, 0.255),
		"stats": [Rect2(0.77, 0.905, 0.15, 0.05)], "ink": LIGHT, "stat_ink": LIGHT,
	},
	"fermiers": {
		"title": Rect2(0.09, 0.068, 0.69, 0.07), "gem": Rect2(0.83, 0.05, 0.09, 0.07), "art": Rect2(0.15, 0.175, 0.70, 0.37),
		"type": Rect2(0.10, 0.57, 0.80, 0.055), "text": Rect2(0.125, 0.662, 0.75, 0.262),
		"stats": [Rect2(0.765, 0.905, 0.13, 0.05)], "ink": DARK, "stat_ink": DARK,
	},
	"nains": {
		"title": Rect2(0.09, 0.07, 0.70, 0.07), "gem": Rect2(0.825, 0.05, 0.095, 0.07), "art": Rect2(0.105, 0.145, 0.79, 0.395),
		"type": Rect2(0.10, 0.57, 0.80, 0.058), "text": Rect2(0.11, 0.648, 0.78, 0.272),
		"stats": [Rect2(0.77, 0.915, 0.14, 0.045)], "ink": LIGHT, "stat_ink": DARK,
	},
	"nomades": {
		"title": Rect2(0.20, 0.077, 0.52, 0.06), "gem": Rect2(0.78, 0.045, 0.12, 0.10), "art": Rect2(0.135, 0.20, 0.73, 0.34),
		"type": Rect2(0.17, 0.582, 0.64, 0.05), "text": Rect2(0.115, 0.658, 0.77, 0.262),
		"stats": [Rect2(0.69, 0.875, 0.10, 0.08), Rect2(0.815, 0.875, 0.10, 0.08)], "ink": LIGHT, "stat_ink": DARK,
	},
	"marchands": {
		"title": Rect2(0.09, 0.07, 0.66, 0.066), "gem": Rect2(0.80, 0.05, 0.09, 0.07), "art": Rect2(0.125, 0.16, 0.79, 0.38),
		"type": Rect2(0.11, 0.575, 0.80, 0.055), "text": Rect2(0.115, 0.668, 0.77, 0.262),
		"stats": [Rect2(0.66, 0.915, 0.115, 0.045), Rect2(0.80, 0.915, 0.115, 0.045)], "ink": LIGHT, "stat_ink": DARK,
	},
	"orques": {
		"title": Rect2(0.19, 0.074, 0.56, 0.062), "gem": Rect2(0.79, 0.05, 0.12, 0.09), "art": Rect2(0.105, 0.195, 0.79, 0.345),
		"type": Rect2(0.20, 0.58, 0.56, 0.05), "text": Rect2(0.125, 0.662, 0.75, 0.265),
		"stats": [Rect2(0.675, 0.89, 0.08, 0.065), Rect2(0.79, 0.905, 0.12, 0.05)], "ink": LIGHT, "stat_ink": LIGHT,
	},
}


## Gabarit à utiliser pour une carte : {texture, layout, spell_frame} ou {} s'il n'y en a pas (l'habillage de secours s'applique).
## `spell_frame` : le gabarit est celui des sorts ; sinon, pour un sort, c'est celui des serviteurs, dont on masque force/vie.
static func for_card(people_id: Variant, is_spell: bool) -> Dictionary:
	var fam: String = people_id if people_id != null else "neutre"
	if is_spell:
		var st: Texture2D = Art.texture("frames", fam + "_sort")
		if st != null and LAYOUTS.has(fam + "_sort"):
			return {"texture": st, "layout": LAYOUTS[fam + "_sort"], "spell_frame": true}
	var tex: Texture2D = Art.texture("frames", fam)
	if tex != null and LAYOUTS.has(fam):
		return {"texture": tex, "layout": LAYOUTS[fam], "spell_frame": false}
	return {}
