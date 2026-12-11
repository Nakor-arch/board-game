## Réglages visuels.
extends RefCounted

## 1 = normal, 0,5 = moitié moins de particules, 0 = ambiance coupée.
const AMBIENT_DENSITY := 1.0

## Mouvement réduit : coupe secousse, élan et particules (variable d'environnement HEXFIGHT_REDUCED_MOTION=1 ou réglage).
static var forced: bool = false


static func reduced_motion() -> bool:
	return forced or OS.get_environment("HEXFIGHT_REDUCED_MOTION") == "1"
