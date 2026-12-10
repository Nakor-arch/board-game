import { HERO_POWER_COST, MAX_BOARD } from './config';
import { HERO_POWERS } from './heroPowers';
import { applyEffect, drawCard, summonMinion } from './effects';
import type { Action, GameState, PlayerState } from './types';

/** Résout le pouvoir de héros. Renvoie une erreur ou null. N'appelle pas removeDead. */
export function useHeroPower(state: GameState, p: PlayerState, a: Extract<Action, { type: 'heroPower' }>): string | null {
  if (p.heroPowerUsed) return 'Le pouvoir de héros a déjà servi ce tour.';
  if (p.mana < HERO_POWER_COST) return 'Pas assez de mana pour le pouvoir de héros.';
  const needs = HERO_POWERS[p.peopleId].needs;
  const t = a.target;
  const minion = t?.kind === 'minion' ? p.board.find((m) => m.uid === t.uid) : undefined;
  if (needs === 'friendlyMinion' && !minion) return 'Choisissez un de vos serviteurs.';
  switch (p.peopleId) {
    case 'orques': minion!.bonusAttack += 1; break;
    case 'nomades':
      if (!minion!.exhausted) return 'Ce serviteur peut déjà attaquer.';
      minion!.exhausted = false;
      break;
    case 'fermiers': {
      const err = applyEffect(state, p, { kind: 'heal', amount: 2, target: 'friendlyAny' }, a.target);
      if (err) return err;
      break;
    }
    case 'nains': p.armor += 2; break;
    case 'marchands':
      if (!Number.isInteger(a.handIndex) || a.handIndex! < 0 || a.handIndex! >= p.hand.length) return 'Choisissez une carte à défausser.';
      p.hand.splice(a.handIndex!, 1);
      drawCard(state, p);
      break;
    case 'sylvains':
      if (p.board.length >= MAX_BOARD) return 'Votre plateau est plein.';
      summonMinion(state, p, 'rejeton');
      break;
  }
  p.mana -= HERO_POWER_COST;
  p.heroPowerUsed = true;
  return null;
}
