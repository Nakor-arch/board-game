## Rythme du rejeu des actions (secondes). Mêmes valeurs que PACE de apps/web/src/games/hexfight/anim.ts.
extends RefCounted

const LUNGE := 0.38        # la créature file vers sa cible : l'état n'est montré qu'après
const BACK := 0.26         # retour de la créature
const ATTACK := 1.1        # durée totale d'une attaque avant l'action suivante
const PLAY_MINION := 1.3
const PLAY_SPELL := 1.3
const POWER := 0.9
const STEP := 0.8
const DRAFT := 0.45
const SHAKE := 0.46        # secousse de l'écran à l'impact
const HUMAN_SCALE := 0.55  # les actions du joueur humain bloquent moins longtemps


## Délai avant d'afficher l'état d'une frame (seule l'attaque en a un : l'élan de la créature).
static func pre_delay(frame: Dictionary) -> float:
	return LUNGE if frame.action.type == "attack" else 0.0


## Durée pendant laquelle l'état d'une frame reste affiché avant la suivante.
## Pour une carte, `is_minion` distingue l'invocation d'un serviteur d'un sort.
static func delay_for(frame: Dictionary, human_id: String, is_minion: bool = false) -> float:
	var scale: float = HUMAN_SCALE if frame.player == human_id else 1.0
	match frame.action.type:
		"attack":
			return (ATTACK - LUNGE) * scale
		"playCard":
			return (PLAY_MINION if is_minion else PLAY_SPELL) * scale
		"heroPower":
			return POWER * scale
		"choosePeople":
			return DRAFT * scale
	return STEP * scale
