import type { Bag, GameState, Hex, PeopleId, Phase, PlayerId, Resource } from './types';
import { currentPlayer } from './ctx';
import * as eco from './handlers-economy';
import { attack, expand } from './combat';
import { choosePeople, decline, endTurn, nextStep, timeout } from './turn';
import { drawTile, placeTile } from './terraform';

export type Action =
  | { type: 'moveResources'; player: PlayerId; resource: Resource; amount: number }
  | { type: 'recruit'; player: PlayerId; count: number }
  | { type: 'bankTrade'; player: PlayerId; give: Resource; get: Resource }
  | { type: 'proposeTrade'; player: PlayerId; to: PlayerId; give: Partial<Bag>; get: Partial<Bag> }
  | { type: 'respondTrade'; player: PlayerId; accept: boolean; bonusResource?: Resource }
  | { type: 'expand'; player: PlayerId; to: Hex; troops: number }
  | { type: 'attack'; player: PlayerId; target: Hex; troops: number; ironPairs: number }
  | { type: 'decline'; player: PlayerId; newPeople: PeopleId; startHex: Hex }
  | { type: 'choosePeople'; player: PlayerId; people: PeopleId }
  | { type: 'drawTile'; player: PlayerId; pile: number }
  | { type: 'placeTile'; player: PlayerId; to: Hex }
  | { type: 'nextStep'; player: PlayerId }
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
  nextStep,
  timeout,
  choosePeople,
  drawTile,
  placeTile,
};

/** Étape pendant laquelle une action est permise (les autres sont utilisables à tout moment du tour). */
const PHASE_OF: Partial<Record<Action['type'], Phase>> = {
  choosePeople: 'draft', drawTile: 'terraform', placeTile: 'terraform', recruit: 'recruit', expand: 'conquest', attack: 'conquest',
};
const PHASE_LABEL: Record<Phase, string> = { draft: 'le choix du peuple', terraform: 'la terraformation', recruit: 'le recrutement', conquest: 'la conquête' };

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
  if (s.phase === 'draft' && action.type !== 'choosePeople' && action.type !== 'timeout') return { ok: false, error: "Choisissez d'abord un peuple" };
  const need = PHASE_OF[action.type];
  if (need && s.phase !== need) return { ok: false, error: `Action possible seulement pendant ${PHASE_LABEL[need]}` };
  const handler = handlers[action.type];
  if (!handler) return { ok: false, error: 'Action inconnue' };
  const error = handler(s, action);
  if (error) return { ok: false, error };
  return { ok: true, state: s };
}
