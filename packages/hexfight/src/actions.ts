import { MAX_BOARD } from './config';
import { CARDS } from './cards';
import { choosePeople } from './draft';
import { applyEffect, findMinion, findPlayer, hasValidTarget, needsTarget, removeDead, summonMinion } from './effects';
import { useHeroPower } from './heroPowerUse';
import { nextStep, settle, timeout } from './turn';
import type { Action, GameState, Minion, PlayerState, Result } from './types';

const fail = (error: string): Result => ({ ok: false, error });

function playCard(state: GameState, p: PlayerState, a: Extract<Action, { type: 'playCard' }>): string | null {
  if (!Number.isInteger(a.handIndex) || a.handIndex < 0 || a.handIndex >= p.hand.length) return 'Carte introuvable dans votre main.';
  const card = CARDS[p.hand[a.handIndex]];
  if (!card) return 'Carte inconnue.';
  if (p.mana < card.cost) return 'Pas assez de mana.';
  if (card.type === 'minion' && p.board.length >= MAX_BOARD) return 'Votre plateau est plein.';
  const effect = card.type === 'spell' ? card.effect! : card.battlecry;
  if (card.type === 'spell' && needsTarget(effect!) && !hasValidTarget(state, p, effect!)) return 'Aucune cible valide pour ce sort.';
  p.mana -= card.cost;
  p.hand.splice(a.handIndex, 1);
  if (card.type === 'minion') summonMinion(state, p, card.id);
  if (effect) {
    const skip = card.type === 'minion' && needsTarget(effect) && !hasValidTarget(state, p, effect);
    if (!skip) {
      const err = applyEffect(state, p, effect, a.target);
      if (err) return err;
    }
  }
  state.log.push(`${p.name} joue ${card.name}.`);
  return null;
}

function attack(state: GameState, p: PlayerState, a: Extract<Action, { type: 'attack' }>): string | null {
  const m = p.board.find((x) => x.uid === a.attacker);
  if (!m) return 'Serviteur introuvable.';
  if (m.exhausted) return 'Ce serviteur vient d’arriver et ne peut pas encore attaquer.';
  if (m.attacked) return 'Ce serviteur a déjà attaqué ce tour.';
  const power = m.attack + m.bonusAttack;
  if (power <= 0) return 'Ce serviteur n’a aucune attaque.';
  let defenderOwner: PlayerState | undefined;
  let defenderMinion: Minion | undefined;
  if (a.target.kind === 'hero') defenderOwner = findPlayer(state, a.target.player);
  else { const f = findMinion(state, a.target.uid); defenderOwner = f?.owner; defenderMinion = f?.minion; }
  if (!defenderOwner || !defenderOwner.alive) return 'Cible introuvable.';
  if (defenderOwner === p) return 'Vous ne pouvez pas attaquer vos propres unités.';
  const taunts = defenderOwner.board.filter((x) => x.keywords.includes('taunt'));
  if (taunts.length > 0 && !(defenderMinion && taunts.includes(defenderMinion))) return 'Une Provocation protège cet adversaire.';
  if (defenderMinion) {
    defenderMinion.health -= power;
    m.health -= defenderMinion.attack + defenderMinion.bonusAttack;
  } else {
    let left = power;
    const absorbed = Math.min(defenderOwner.armor, left);
    defenderOwner.armor -= absorbed;
    left -= absorbed;
    defenderOwner.hp -= left;
  }
  m.attacked = true;
  state.log.push(`${p.name} attaque ${defenderOwner.name}.`);
  return null;
}

export function applyAction(state: GameState, action: Action): Result {
  if (state.finished) return fail('La partie est terminée.');
  const s = structuredClone(state);
  const p = s.players[s.current];
  if (p.id !== action.player) return fail('Ce n’est pas votre tour.');
  let res: Result;
  switch (action.type) {
    case 'choosePeople':
      return choosePeople(s, action);
    case 'timeout':
      res = timeout(s, action);
      break;
    case 'nextStep':
      if (s.phase === 'draft') return fail('Choisissez d’abord votre peuple.');
      res = nextStep(s, action);
      break;
    case 'playCard': {
      if (s.phase !== 'play') return fail('Les cartes se jouent pendant l’étape de jeu.');
      const err = playCard(s, p, action);
      if (err) return fail(err);
      removeDead(s);
      res = { ok: true, state: s };
      break;
    }
    case 'heroPower': {
      if (s.phase !== 'play') return fail('Le pouvoir de héros s’utilise pendant l’étape de jeu.');
      const err = useHeroPower(s, p, action);
      if (err) return fail(err);
      removeDead(s);
      res = { ok: true, state: s };
      break;
    }
    case 'attack': {
      if (s.phase !== 'combat') return fail('On attaque pendant l’étape de combat.');
      const err = attack(s, p, action);
      if (err) return fail(err);
      removeDead(s);
      res = { ok: true, state: s };
      break;
    }
    default:
      return fail('Action inconnue.');
  }
  if (res.ok) settle(res.state);
  return res;
}
