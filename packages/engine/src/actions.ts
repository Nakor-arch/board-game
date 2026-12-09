import type { Bag, GameState, Hex, PeopleId, PlayerId, Resource } from './types';
import { currentPlayer } from './ctx';
import * as eco from './handlers-economy';
import { attack, expand } from './combat';
import { decline, endTurn } from './turn';
import { updateExplored } from './vision';

export type Action =
  | { type: 'moveResources'; player: PlayerId; resource: Resource; amount: number }
  | { type: 'recruit'; player: PlayerId; count: number }
  | { type: 'bankTrade'; player: PlayerId; give: Resource; get: Resource }
  | { type: 'proposeTrade'; player: PlayerId; to: PlayerId; give: Partial<Bag>; get: Partial<Bag> }
  | { type: 'respondTrade'; player: PlayerId; accept: boolean; bonusResource?: Resource }
  | { type: 'expand'; player: PlayerId; to: Hex; troops: number }
  | { type: 'attack'; player: PlayerId; target: Hex; troops: number; ironPairs: number }
  | { type: 'decline'; player: PlayerId; newPeople: PeopleId; startHex: Hex }
  | { type: 'endTurn'; player: PlayerId }
  | { type: 'timeout'; player: PlayerId };

export type Result = { ok: true; state: GameState } | { ok: false; error: string };

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const handlers: Record<string, (s: GameState, a: any) => string | null> = {
  moveResources: eco.moveResources,
  recruit: eco.recruit,
  bankTrade: eco.bankTrade,
  proposeTrade: eco.proposeTrade,
  respondTrade: eco.respondTrade,
  expand,
  attack,
  decline,
  endTurn,
  timeout: endTurn,
};

export function registerHandler(type: Action['type'], fn: (s: GameState, a: never) => string | null): void {
  handlers[type] = fn as never;
}

/** Applique une action sur une copie de l'état ; ne modifie jamais l'original. */
export function applyAction(state: GameState, action: Action): Result {
  if (state.finished) return { ok: false, error: 'La partie est terminée' };
  const s = structuredClone(state);
  if (action.type === 'respondTrade') {
    if (!s.pendingTrade || s.pendingTrade.to !== action.player) return { ok: false, error: 'Aucune offre pour vous' };
  } else if (currentPlayer(s).id !== action.player) {
    return { ok: false, error: "Ce n'est pas votre tour" };
  }
  const handler = handlers[action.type];
  if (!handler) return { ok: false, error: 'Action inconnue' };
  const error = handler(s, action);
  if (error) return { ok: false, error };
  updateExplored(s);
  return { ok: true, state: s };
}
