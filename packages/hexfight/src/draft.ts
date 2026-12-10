import { drawOffers } from '@boardgame/shared';
import { beginPlay } from './game';
import type { Action, GameState, Result } from './types';

export function choosePeople(state: GameState, a: Extract<Action, { type: 'choosePeople' }>): Result {
  const d = state.draft;
  if (state.phase !== 'draft' || !d) return { ok: false, error: 'Le choix des peuples est terminé.' };
  const chooser = state.players[state.current];
  if (chooser.id !== a.player) return { ok: false, error: 'Ce n’est pas à vous de choisir.' };
  if (d.taken.includes(a.peopleId)) return { ok: false, error: 'Ce peuple est déjà pris.' };
  if (!d.offers.includes(a.peopleId)) return { ok: false, error: 'Ce peuple ne vous est pas proposé.' };
  chooser.peopleId = a.peopleId;
  d.taken.push(a.peopleId);
  state.log.push(`${chooser.name} choisit ${a.peopleId}.`);
  if (state.current + 1 < state.players.length) {
    state.current += 1;
    const next = drawOffers(state.rng, d.taken);
    d.offers = next.offers;
    state.rng = next.rng;
  } else {
    state.draft = null;
    beginPlay(state);
  }
  return { ok: true, state };
}

export function chooseFirstOffer(state: GameState, player: string): Result {
  const offer = state.draft?.offers[0];
  if (!offer) return { ok: false, error: 'Le choix des peuples est terminé.' };
  return choosePeople(state, { type: 'choosePeople', player, peopleId: offer });
}
